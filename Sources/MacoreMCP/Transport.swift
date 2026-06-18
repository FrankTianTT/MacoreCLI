import Foundation

// MARK: - Stdio Transport

/// Handles reading and writing JSON-RPC messages over stdio
/// with MCP-standard Content-Length framing.
///
/// Protocol: Each message is prefixed with `Content-Length: <N>\r\n\r\n`,
/// followed by exactly N bytes of UTF-8 JSON.
public final class StdioTransport: Sendable {
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init() {}

    // MARK: - Write

    /// Write a JSON-RPC response to stdout with Content-Length framing.
    public func write(_ response: JSONRPCResponse) {
        guard let data = try? encoder.encode(response),
              let json = String(data: data, encoding: .utf8)
        else { return }

        let message = "Content-Length: \(data.count)\r\n\r\n\(json)"
        FileHandle.standardOutput.write(Data(message.utf8))
    }

    /// Write a raw string to stderr for logging (never goes to stdout).
    public func log(_ message: String) {
        FileHandle.standardError.write(Data("[macore-mcp] \(message)\n".utf8))
    }

    // MARK: - Read

    /// Read the next JSON-RPC request from stdin.
    /// Returns nil if stdin is closed (EOF).
    public func readRequest() -> JSONRPCRequest? {
        // Read Content-Length header
        guard let header = readHeader() else { return nil }
        guard let contentLength = parseContentLength(header) else {
            log("Failed to parse Content-Length header")
            return nil
        }
        guard contentLength > 0, contentLength < 10_000_000 else {
            log("Invalid Content-Length: \(contentLength)")
            return nil
        }

        // Read the JSON body
        let jsonData = FileHandle.standardInput.readData(ofLength: contentLength)
        guard jsonData.count == contentLength else {
            log("Truncated message: expected \(contentLength) bytes, got \(jsonData.count)")
            return nil
        }

        do {
            return try decoder.decode(JSONRPCRequest.self, from: jsonData)
        } catch {
            log("JSON parse error: \(error)")
            return nil
        }
    }

    // MARK: - Private

    /// Read until "\r\n\r\n" to get the header line.
    private func readHeader() -> String? {
        var headerData = Data()

        while headerData.count < 4096 {
            let byte = FileHandle.standardInput.readData(ofLength: 1)
            if byte.isEmpty { return nil }  // EOF
            headerData.append(byte)
            // Check for "\r\n\r\n" suffix
            if headerData.count >= 4,
               headerData[headerData.count - 4] == 0x0D,
               headerData[headerData.count - 3] == 0x0A,
               headerData[headerData.count - 2] == 0x0D,
               headerData[headerData.count - 1] == 0x0A
            { break }
        }

        return String(data: headerData.dropLast(4), encoding: .utf8)
    }

    /// Extract the content length from "Content-Length: N".
    private func parseContentLength(_ header: String) -> Int? {
        let lines = header.components(separatedBy: "\r\n")
        for line in lines {
            let parts = line.components(separatedBy: ":")
            guard parts.count == 2,
                  parts[0].trimmingCharacters(in: .whitespaces).lowercased() == "content-length",
                  let length = Int(parts[1].trimmingCharacters(in: .whitespaces))
            else { continue }
            return length
        }
        return nil
    }
}
