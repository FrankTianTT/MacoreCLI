import MacoreMCP

enum MCPEntry {
    static func start() async {
        let server = MCPServer()
        await server.run()
    }
}
