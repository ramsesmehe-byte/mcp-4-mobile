import Foundation
import MCP

// MARK: - Tool Definitions
extension ReleaseNotesWorker {

    func getCommitsTool() -> Tool {
        return Tool(
            name: "release_notes_get_commits",
            description: "Read git commit history from a local repository. Returns structured commit data (hash, author, date, message) that Claude can use to draft polished TestFlight or App Store 'What's New' release notes.",
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([
                    "repo_path": .object([
                        "type": .string("string"),
                        "description": .string("Absolute path to the local git repository (e.g. /Users/you/my-app)")
                    ]),
                    "since_tag": .object([
                        "type": .string("string"),
                        "description": .string("Only return commits after this git tag (e.g. v1.2.0). Omit to use limit instead.")
                    ]),
                    "limit": .object([
                        "type": .string("integer"),
                        "description": .string("Maximum number of commits to return when since_tag is not set (default: 20, max: 100)")
                    ]),
                    "exclude_merges": .object([
                        "type": .string("boolean"),
                        "description": .string("Exclude merge commits from results (default: true)")
                    ])
                ]),
                "required": .array([.string("repo_path")])
            ])
        )
    }

    func applyReleaseNotesTool() -> Tool {
        return Tool(
            name: "release_notes_apply",
            description: "Push 'What's New' release notes text to a specific TestFlight build on App Store Connect. Creates the localization if it does not exist, or updates it if it does.",
            inputSchema: .object([
                "type": .string("object"),
                "properties": .object([
                    "build_id": .object([
                        "type": .string("string"),
                        "description": .string("App Store Connect build ID to apply release notes to")
                    ]),
                    "whats_new": .object([
                        "type": .string("string"),
                        "description": .string("The 'What's New' text to display to TestFlight testers (max 4000 characters, no emojis)")
                    ]),
                    "locale": .object([
                        "type": .string("string"),
                        "description": .string("Locale code for the release notes (default: en-US). Examples: en-US, es-ES, fr-FR, de-DE")
                    ])
                ]),
                "required": .array([.string("build_id"), .string("whats_new")])
            ])
        )
    }
}
