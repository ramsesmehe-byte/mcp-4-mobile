import Foundation
import MCP

/// ReleaseNotesWorker provides tools for generating and applying TestFlight release notes.
/// It reads git commit history from a local repo and pushes "What's New" text to App Store Connect.
public final class ReleaseNotesWorker: Sendable {
    let httpClient: HTTPClient

    public init(httpClient: HTTPClient) {
        self.httpClient = httpClient
    }

    /// Returns the list of tools provided by this worker.
    public func getTools() async -> [Tool] {
        return [
            getCommitsTool(),
            applyReleaseNotesTool()
        ]
    }

    /// Routes incoming tool calls to the appropriate handler.
    /// - Throws: MCPError.methodNotFound for unknown tool names
    public func handleTool(_ params: CallTool.Parameters) async throws -> CallTool.Result {
        switch params.name {
        case "release_notes_get_commits":
            return try await getCommits(params)
        case "release_notes_apply":
            return try await applyReleaseNotes(params)
        default:
            throw MCPError.methodNotFound("Unknown tool: \(params.name)")
        }
    }
}
