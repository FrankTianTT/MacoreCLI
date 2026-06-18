import ArgumentParser

struct MCPCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "mcp",
        abstract: "Start MCP (Model Context Protocol) server via stdio."
    )

    func run() async throws {
        await MCPEntry.start()
    }
}
