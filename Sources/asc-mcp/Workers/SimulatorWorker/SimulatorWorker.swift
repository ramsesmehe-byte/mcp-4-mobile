import Foundation
import MCP

/// SimulatorWorker provides tools for interacting with the iOS/macOS Simulator.
/// Captures screenshots from running simulators for use in App Store Connect submissions.
public final class SimulatorWorker: Sendable {

    public init() {}

    /// Returns the list of tools provided by this worker.
    public func getTools() async -> [Tool] {
        return [
            listSimulatorsTool(),
            captureScreenshotTool()
        ]
    }

    /// Routes incoming tool calls to the appropriate handler.
    /// - Throws: MCPError.methodNotFound for unknown tool names
    public func handleTool(_ params: CallTool.Parameters) async throws -> CallTool.Result {
        switch params.name {
        case "simulator_list":
            return try await listSimulators(params)
        case "simulator_screenshot":
            return try await captureScreenshot(params)
        default:
            throw MCPError.methodNotFound("Unknown tool: \(params.name)")
        }
    }
}
