import MacoreCore
import MacoreFoundation

// MARK: - MCP Server Implementation

/// Implements the Model Context Protocol (MCP) 2024-11-05 over stdio JSON-RPC 2.0.
///
/// The server runs a read-loop on stdin, dispatching JSON-RPC requests to the appropriate
/// handlers. Responses are written to stdout with Content-Length framing.
///
/// Supported methods:
/// - `initialize` — protocol handshake, returns server capabilities
/// - `tools/list` — enumerate all available tools with their JSON schemas
/// - `tools/call` — invoke a tool by name with parameters
/// - `notifications/initialized` — client ready signal (no response)
public final class MCPServer: Sendable {
    private let transport = StdioTransport()
    private let toolRegistry = ToolRegistry()

    /// Server info sent in the initialize response.
    private let serverInfo: [String: JSONValue] = [
        "name": .string("MacoreCLI"),
        "version": .string("0.1.0"),
    ]

    /// Server capabilities — we only support `tools`.
    private let capabilities: [String: JSONValue] = [
        "tools": .object([:]),
    ]

    public init() {}

    // MARK: - Main Loop

    /// Start the MCP server main loop. Reads requests from stdin and dispatches them.
    /// This method does not return until stdin is closed (EOF) or a fatal error occurs.
    public func run() async {
        transport.log("MCP Server starting (protocol 2024-11-05)...")

        while let request = transport.readRequest() {
            do {
                let response = try await handleRequest(request)
                if let response {
                    transport.write(response)
                }
            } catch {
                let errorResponse = JSONRPCResponse(
                    id: request.id,
                    result: nil,
                    error: JSONRPCError.serverError("\(error)")
                )
                transport.write(errorResponse)
            }
        }

        transport.log("MCP Server stopped (stdin closed).")
    }

    // MARK: - Request Dispatch

    private func handleRequest(_ request: JSONRPCRequest) async throws -> JSONRPCResponse? {
        switch request.method {
        case "initialize":
            return handleInitialize(request)
        case "notifications/initialized":
            // No response for notifications
            transport.log("Client initialized.")
            return nil
        case "tools/list":
            return handleToolsList(request)
        case "tools/call":
            return try await handleToolsCall(request)
        default:
            return JSONRPCResponse(
                id: request.id,
                result: nil,
                error: JSONRPCError.methodNotFound
            )
        }
    }

    // MARK: - Method Handlers

    private func handleInitialize(_ request: JSONRPCRequest) -> JSONRPCResponse {
        let result: [String: JSONValue] = [
            "protocolVersion": .string("2024-11-05"),
            "serverInfo": .object(serverInfo),
            "capabilities": .object(capabilities),
        ]
        return JSONRPCResponse(id: request.id, result: .object(result))
    }

    private func handleToolsList(_ request: JSONRPCRequest) -> JSONRPCResponse {
        let tools = toolRegistry.listTools()
        let toolsJSON: [JSONValue] = tools.compactMap { JSONValue.wrap($0) }
        let result: [String: JSONValue] = ["tools": .array(toolsJSON)]
        return JSONRPCResponse(id: request.id, result: .object(result))
    }

    private func handleToolsCall(_ request: JSONRPCRequest) async throws -> JSONRPCResponse {
        guard let params = request.params?.objectValue,
              let toolName = params["name"]?.stringValue
        else {
            return JSONRPCResponse(
                id: request.id,
                result: nil,
                error: JSONRPCError.invalidParams
            )
        }

        let arguments = params["arguments"]
        let result = try await toolRegistry.callTool(name: toolName, params: arguments)

        let content: [[String: JSONValue]] = [[
            "type": .string("text"),
            "text": .string(String(describing: result)),
        ]]

        // For tool results, wrap in MCP content format
        let wrappedResult: [String: JSONValue] = [
            "content": .array(content.map { .object($0) }),
        ]

        return JSONRPCResponse(id: request.id, result: .object(wrappedResult))
    }
}

