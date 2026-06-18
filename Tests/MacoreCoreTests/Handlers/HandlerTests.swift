import Foundation
import Testing
@testable import MacoreCore
import MacoreFoundation

// MARK: - Mock STT Service

private final class MockSTTService: STTServiceProtocol, @unchecked Sendable {
    var mockResult: CommandResult<STTResult>?
    var shouldThrow: MacoreError?

    func warmUp() async throws {}
    func healthCheck() async -> Bool { true }
    func shutdown() async {}

    func transcribeFile(url: URL, locale: Locale) async throws -> CommandResult<STTResult> {
        if let error = shouldThrow { throw error }
        return mockResult ?? CommandResult.failure(
            .internalError("No mock set"),
            metadata: ExecutionMetadata(durationMs: 0, frameworkVersion: "Mock", hardwareAcceleration: .cpu)
        )
    }

}

// MARK: - Mock TTS Service

private final class MockTTSService: TTSServiceProtocol, @unchecked Sendable {
    var mockResult: CommandResult<TTSResult>?
    var shouldThrow: MacoreError?

    func warmUp() async throws {}
    func healthCheck() async -> Bool { true }
    func shutdown() async {}

    func synthesize(text: String, voice: String, rate: Float, output url: URL) async throws -> CommandResult<TTSResult> {
        if let error = shouldThrow { throw error }
        return mockResult ?? CommandResult.failure(
            .internalError("No mock set"),
            metadata: ExecutionMetadata(durationMs: 0, frameworkVersion: "Mock", hardwareAcceleration: .cpu)
        )
    }

    func speak(text: String, voice: String, rate: Float) async throws -> CommandResult<TTSResult> {
        if let error = shouldThrow { throw error }
        return mockResult ?? CommandResult.failure(
            .internalError("No mock set"),
            metadata: ExecutionMetadata(durationMs: 0, frameworkVersion: "Mock", hardwareAcceleration: .cpu)
        )
    }

}

// MARK: - Mock Embedding Service

private final class MockEmbeddingService: EmbeddingServiceProtocol, @unchecked Sendable {
    func warmUp() async throws {}
    func healthCheck() async -> Bool { true }
    func shutdown() async {}

    func embed(_ text: String, revision: Int?) async throws -> CommandResult<EmbeddingResult> {
        let metadata = ExecutionMetadata(durationMs: 1, frameworkVersion: "Mock", hardwareAcceleration: .cpu)
        return CommandResult.success(
            EmbeddingResult(vector: [1.0, 0.0, 0.0], dimension: 3),
            metadata: metadata
        )
    }

}

// MARK: - Mock NLP Utility

private final class MockNLPUtility: NLPUtilityProtocol, @unchecked Sendable {
    func tokenize(_ text: String, unit: TokenUnit) -> TokenizeResult {
        TokenizeResult(tokens: [], unit: unit)
    }

    func detectLanguage(_ text: String) -> LanguageDetectResult {
        LanguageDetectResult(languageCode: "en", confidence: 1.0)
    }

    func extractEntities(_ text: String) -> NERResult {
        NERResult(entities: [])
    }
}

// MARK: - STT Handler Tests

@Suite
struct STTHandlerTests {
    @Test func handlesSuccessfulTranscription() async throws {
        // Create a temporary test file.
        let tempFile = FileManager.default.temporaryDirectory.appendingPathComponent("macore_test_\(UUID().uuidString).wav")
        FileManager.default.createFile(atPath: tempFile.path, contents: Data([0x00]), attributes: nil)
        defer { try? FileManager.default.removeItem(at: tempFile) }

        let mock = MockSTTService()
        let expectedResult = STTResult(text: "Hello world", locale: "en-US", confidence: 0.95, durationSeconds: 2.0)
        mock.mockResult = CommandResult.success(
            expectedResult,
            metadata: ExecutionMetadata(durationMs: 100, frameworkVersion: "Speech", hardwareAcceleration: .cpu)
        )

        let handler = STTHandler(sttService: mock)
        let result = try await handler.handle(STTRequest(filePath: tempFile.path, locale: "en-US"))

        #expect(result.success == true)
        #expect(result.data?.text == "Hello world")
        #expect(result.data?.confidence == 0.95)
    }

    @Test func rejectsNonexistentFile() async throws {
        let mock = MockSTTService()
        let handler = STTHandler(sttService: mock)

        await #expect(throws: MacoreError.invalidInput("Audio file not found: /nonexistent/audio.wav")) {
            try await handler.handle(STTRequest(filePath: "/nonexistent/audio.wav"))
        }
    }

}

// MARK: - TTS Handler Tests

@Suite
struct TTSHandlerTests {
    @Test func handlesSuccessfulSynthesis() async throws {
        let mock = MockTTSService()
        let expectedResult = TTSResult(filePath: "/tmp/out.aac", durationSeconds: 3.0)
        mock.mockResult = CommandResult.success(
            expectedResult,
            metadata: ExecutionMetadata(durationMs: 50, frameworkVersion: "AVFAudio", hardwareAcceleration: .cpu)
        )

        let handler = TTSHandler(ttsService: mock)
        let result = try await handler.handle(TTSRequest(text: "Hello", outputPath: "/tmp/out.aac"))

        #expect(result.success == true)
        #expect(result.data?.filePath == "/tmp/out.aac")
    }
}

// MARK: - Embedding Handler Tests

@Suite
struct EmbeddingHandlerTests {
    @Test func handlesSuccessfulEmbedding() async throws {
        let mock = MockEmbeddingService()
        let handler = EmbeddingHandler(embeddingService: mock)
        let result = try await handler.handle(EmbeddingRequest(text: "Hello"))

        #expect(result.success == true)
        #expect(result.data?.vector == [1.0, 0.0, 0.0])
        #expect(result.data?.dimension == 3)
    }

    @Test func rejectsEmptyText() async throws {
        let mock = MockEmbeddingService()
        let handler = EmbeddingHandler(embeddingService: mock)

        await #expect(throws: MacoreError.invalidInput("Text to embed must not be empty.")) {
            try await handler.handle(EmbeddingRequest(text: ""))
        }
    }
}

// MARK: - NLP Handler Tests

@Suite
struct NLPHandlerTests {
    @Test func tokenizesText() async throws {
        let mock = MockNLPUtility()
        let handler = NLPHandler(tokenizerService: mock)
        let result = try handler.tokenize(TokenizeRequest(text: "Hello", unit: .word))

        #expect(result.unit == .word)
        #expect(result.tokens.isEmpty == true) // mock returns empty
    }

    @Test func detectsLanguage() async throws {
        let mock = MockNLPUtility()
        let handler = NLPHandler(tokenizerService: mock)
        let result = try handler.detectLanguage(LanguageDetectRequest(text: "Hello"))

        #expect(result.languageCode == "en")
    }

    @Test func rejectsEmptyTokenizeInput() throws {
        let mock = MockNLPUtility()
        let handler = NLPHandler(tokenizerService: mock)

        #expect(throws: MacoreError.invalidInput("Text to tokenize must not be empty.")) {
            try handler.tokenize(TokenizeRequest(text: ""))
        }
    }
}
