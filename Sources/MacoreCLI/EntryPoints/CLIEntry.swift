import ArgumentParser

@main
struct CLIEntry: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "macore",
        abstract: "macOS Native AI Acceleration Engine — zero dependencies, NPU-powered.",
        subcommands: [
            // Vision
            GrabCommand.self,
            OCRCommand.self,
            ScreenTreeCommand.self,
            FaceDetectCommand.self,
            BarcodeCommand.self,
            SegmentCommand.self,
            // Speech
            STTCommand.self,
            TTSCommand.self,
            // NLP
            EmbedCommand.self,
            TokenizeCommand.self,
            LangCommand.self,
            NERCommand.self,
            RAGCommand.self,
            // MCP
            MCPCommand.self,
        ]
    )

    func run() async throws {
        print(CLIEntry.helpMessage())
    }
}
