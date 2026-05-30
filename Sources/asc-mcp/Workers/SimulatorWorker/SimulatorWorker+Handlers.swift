import Foundation
import MCP

// MARK: - Tool Handlers
extension SimulatorWorker {

    /// Lists all booted simulators on this machine using xcrun simctl.
    /// - Returns: JSON array of booted simulators with name, udid, state, and OS version
    func listSimulators(_ params: CallTool.Parameters) async throws -> CallTool.Result {
        let xcrun = "/usr/bin/xcrun"
        let (output, exitCode) = runProcess(xcrun, arguments: ["simctl", "list", "devices", "--json"])

        if exitCode != 0 {
            return CallTool.Result(
                content: [MCPContent.text("Error: xcrun simctl failed. Make sure Xcode is installed.\n\(output)")],
                isError: true
            )
        }

        guard let data = output.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let runtimes = json["devices"] as? [String: Any] else {
            return CallTool.Result(
                content: [MCPContent.text("Error: Could not parse simctl output")],
                isError: true
            )
        }

        var booted: [[String: String]] = []
        for (runtime, devicesRaw) in runtimes {
            guard let devices = devicesRaw as? [[String: Any]] else { continue }
            for device in devices {
                guard let state = device["state"] as? String, state == "Booted",
                      let name = device["name"] as? String,
                      let udid = device["udid"] as? String else { continue }
                let osVersion = runtime
                    .replacingOccurrences(of: "com.apple.CoreSimulator.SimRuntime.", with: "")
                    .replacingOccurrences(of: "-", with: " ")
                    .replacingOccurrences(of: "iOS ", with: "iOS ")
                booted.append([
                    "name": name,
                    "udid": udid,
                    "state": state,
                    "os_version": osVersion
                ])
            }
        }

        if booted.isEmpty {
            return CallTool.Result(
                content: [MCPContent.text("No booted simulators found. Launch a simulator in Xcode first.")],
                isError: false
            )
        }

        let result: [String: Any] = ["booted_count": booted.count, "simulators": booted]
        guard let resultData = try? JSONSerialization.data(withJSONObject: result, options: .prettyPrinted),
              let resultString = String(data: resultData, encoding: .utf8) else {
            return CallTool.Result(
                content: [MCPContent.text("Error: Failed to serialize simulator list")],
                isError: true
            )
        }

        return CallTool.Result(content: [MCPContent.text(resultString)])
    }

    /// Captures a screenshot from a running simulator using xcrun simctl.
    /// - Returns: JSON with the output file path, file size, and simulator ID used
    func captureScreenshot(_ params: CallTool.Parameters) async throws -> CallTool.Result {
        let arguments = params.arguments
        let simulatorId = arguments?["simulator_id"]?.stringValue ?? "booted"
        let outputPath = arguments?["output_path"]?.stringValue ?? "/tmp/simulator-screenshot.png"
        let imageType = arguments?["type"]?.stringValue ?? "png"

        let validTypes = ["png", "jpeg"]
        guard validTypes.contains(imageType) else {
            return CallTool.Result(
                content: [MCPContent.text("Error: Invalid type '\(imageType)'. Use 'png' or 'jpeg'.")],
                isError: true
            )
        }

        let xcrun = "/usr/bin/xcrun"
        let (output, exitCode) = runProcess(xcrun, arguments: [
            "simctl", "io", simulatorId, "screenshot", "--type=\(imageType)", outputPath
        ])

        if exitCode != 0 {
            return CallTool.Result(
                content: [MCPContent.text("Error: Screenshot capture failed. Is the simulator running?\n\(output)")],
                isError: true
            )
        }

        // Get file size
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: outputPath)[.size] as? Int) ?? 0
        let fileSizeKB = fileSize / 1024

        let result: [String: Any] = [
            "success": true,
            "output_path": outputPath,
            "simulator_id": simulatorId,
            "image_type": imageType,
            "file_size_kb": fileSizeKB
        ]

        guard let resultData = try? JSONSerialization.data(withJSONObject: result, options: .prettyPrinted),
              let resultString = String(data: resultData, encoding: .utf8) else {
            return CallTool.Result(
                content: [MCPContent.text("Screenshot saved to \(outputPath)")],
                isError: false
            )
        }

        return CallTool.Result(content: [MCPContent.text(resultString)])
    }

    /// Runs a process and returns (combined stdout+stderr output, exit code).
    private func runProcess(_ executable: String, arguments: [String]) -> (String, Int32) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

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
