import Foundation
import MCP

// MARK: - Tool Handlers
extension ReleaseNotesWorker {

    /// Reads git commit history from a local repo path.
    /// - Returns: JSON array of commits with hash, author, date, and message fields
    /// - Throws: CallTool.Result with error if repo_path is missing or git is unavailable
    func getCommits(_ params: CallTool.Parameters) async throws -> CallTool.Result {
        guard let arguments = params.arguments,
              let repoPathValue = arguments["repo_path"],
              let repoPath = repoPathValue.stringValue else {
            return CallTool.Result(
                content: [MCPContent.text("Error: Required parameter 'repo_path' is missing")],
                isError: true
            )
        }

        let excludeMerges = arguments["exclude_merges"]?.boolValue ?? true
        let limit = min(arguments["limit"]?.intValue ?? 20, 100)
        let sinceTag = arguments["since_tag"]?.stringValue

        // Build git log command
        var gitArgs = ["log", "--pretty=format:%H|%an|%ai|%s"]
        if excludeMerges { gitArgs.append("--no-merges") }
        if let tag = sinceTag {
            gitArgs.append("\(tag)..HEAD")
        } else {
            gitArgs.append("-\(limit)")
        }

        let (output, exitCode) = runProcess("/usr/bin/git", arguments: gitArgs, workingDirectory: repoPath)

        if exitCode != 0 {
            return CallTool.Result(
                content: [MCPContent.text("Error: git command failed in '\(repoPath)'. Is this a valid git repository?\n\(output)")],
                isError: true
            )
        }

        let lines = output.split(separator: "\n", omittingEmptySubsequences: true)
        var commits: [[String: String]] = []
        for line in lines {
            let parts = line.split(separator: "|", maxSplits: 3, omittingEmptySubsequences: false)
            guard parts.count == 4 else { continue }
            commits.append([
                "hash": String(parts[0].prefix(8)),
                "author": String(parts[1]),
                "date": String(parts[2].prefix(10)),
                "message": String(parts[3])
            ])
        }

        let result: [String: Any] = [
            "repo_path": repoPath,
            "commit_count": commits.count,
            "since_tag": sinceTag ?? "",
            "commits": commits
        ]

        guard let jsonData = try? JSONSerialization.data(withJSONObject: result, options: .prettyPrinted),
              let jsonString = String(data: jsonData, encoding: .utf8) else {
            return CallTool.Result(
                content: [MCPContent.text("Error: Failed to serialize commit data")],
                isError: true
            )
        }

        return CallTool.Result(content: [MCPContent.text(jsonString)])
    }

    /// Applies 'What's New' text to a TestFlight build on App Store Connect.
    /// - Returns: JSON with the updated or created localization details
    /// - Throws: CallTool.Result with error if required params missing or API call fails
    func applyReleaseNotes(_ params: CallTool.Parameters) async throws -> CallTool.Result {
        guard let arguments = params.arguments,
              let buildIdValue = arguments["build_id"],
              let buildId = buildIdValue.stringValue,
              let whatsNewValue = arguments["whats_new"],
              let whatsNew = whatsNewValue.stringValue else {
            return CallTool.Result(
                content: [MCPContent.text("Error: Required parameters 'build_id' and 'whats_new' are missing")],
                isError: true
            )
        }

        let locale = arguments["locale"]?.stringValue ?? "en-US"

        do {
            // Fetch existing localizations for this build
            let existing: ASCBetaBuildLocalizationsResponse = try await httpClient.get(
                "/v1/builds/\(buildId)/betaBuildLocalizations",
                parameters: ["filter[locale]": locale],
                as: ASCBetaBuildLocalizationsResponse.self
            )

            let encoder = JSONEncoder()
            encoder.outputFormatting = .prettyPrinted

            if let localization = existing.data.first {
                // Update existing localization
                let updateRequest = UpdateBetaBuildLocalizationRequest(
                    data: .init(
                        id: localization.id,
                        attributes: .init(
                            whatsNew: whatsNew,
                            feedbackEmail: nil,
                            marketingUrl: nil,
                            privacyPolicyUrl: nil,
                            tvOsPrivacyPolicy: nil
                        )
                    )
                )
                let updated: ASCBetaBuildLocalizationResponse = try await httpClient.patch(
                    "/v1/betaBuildLocalizations/\(localization.id)",
                    body: updateRequest,
                    as: ASCBetaBuildLocalizationResponse.self
                )
                let jsonData = try encoder.encode(updated)
                let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"
                return MCPResult.text("Release notes updated for locale '\(locale)' on build \(buildId):\n\(jsonString)")
            } else {
                // Create new localization
                let createRequest = CreateBetaBuildLocalizationRequest(
                    data: .init(
                        attributes: .init(
                            locale: locale,
                            whatsNew: whatsNew,
                            feedbackEmail: nil,
                            marketingUrl: nil,
                            privacyPolicyUrl: nil,
                            tvOsPrivacyPolicy: nil
                        ),
                        relationships: .init(build: .init(data: .init(type: "builds", id: buildId)))
                    )
                )
                let created: ASCBetaBuildLocalizationResponse = try await httpClient.post(
                    "/v1/betaBuildLocalizations",
                    body: createRequest,
                    as: ASCBetaBuildLocalizationResponse.self
                )
                let jsonData = try encoder.encode(created)
                let jsonString = String(data: jsonData, encoding: .utf8) ?? "{}"
                return MCPResult.text("Release notes created for locale '\(locale)' on build \(buildId):\n\(jsonString)")
            }
        } catch {
            return CallTool.Result(
                content: [MCPContent.text("Error applying release notes: \(error.localizedDescription)")],
                isError: true
            )
        }
    }

    /// Runs a process and returns (combined output, exit code).
    private func runProcess(_ executable: String, arguments: [String], workingDirectory: String) -> (String, Int32) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
        } catch {
            return ("Failed to launch \(executable): \(error.localizedDescription)", 1)
        }

        process.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        let output = String(data: data, encoding: .utf8) ?? ""
        return (output, process.terminationStatus)
    }
}
