import Foundation
import MCP

// MARK: - Tool Definitions
extension SimulatorWorker {

    func listSimulatorsTool() -> Tool {
        return Tool(
            name: "simulator_list",
            description: "List all currently booted iOS/macOS simulators on this machine. Returns device name, UDID, OS version, and state. Use the UDID with simulator_screenshot to target a specific simulator.",
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([:]),
                "required": .array([])
            ])
        )
    }

    func captureScreenshotTool() -> Tool {
        return Tool(
            name: "simulator_screenshot",
            description: "Capture a screenshot from a running iOS simulator using xcrun simctl. Saves the image to disk and returns the file path. Use this to generate screenshots for App Store Connect submissions.",
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([
                    "simulator_id": .object([
                        "type": .string("string"),
                        "description": .string("Simulator UDID or 'booted' to target the currently booted simulator (default: 'booted')")
                    ]),
                    "output_path": .object([
                        "type": .string("string"),
                        "description": .string("Absolute path where the screenshot will be saved (default: /tmp/simulator-screenshot.png)")
                    ]),
                    "type": .object([
                        "type": .string("string"),
                        "description": .string("Image format: 'png' or 'jpeg' (default: 'png')")
                    ])
                ]),
                "required": .array([])
            ])
        )
    }
}
