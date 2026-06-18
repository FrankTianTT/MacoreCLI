import Foundation
import Testing
@testable import MacoreFoundation

// MARK: - CommandResult Tests

@Suite struct CommandResultTests {
    @Test func successCreatesResultWithData() {
        let metadata = ExecutionMetadata(
            durationMs: 10.5,
            frameworkVersion: "Test 1.0",
            hardwareAcceleration: .ane
        )
        let result = CommandResult<String>.success("hello", metadata: metadata)
        #expect(result.success)
        #expect(result.data == "hello")
        #expect(result.error == nil)
        #expect(result.metadata.durationMs == 10.5)
        #expect(result.metadata.hardwareAcceleration == .ane)
    }

    @Test func failureCreatesResultWithError() {
        let metadata = ExecutionMetadata(
            durationMs: 1.0,
            frameworkVersion: "Test 1.0",
            hardwareAcceleration: .cpu
        )
        let result = CommandResult<String>.failure(.invalidInput("bad"), metadata: metadata)
        #expect(!result.success)
        #expect(result.data == nil)
        #expect(result.error == .invalidInput("bad"))
    }

    @Test func commandResultIsCodable() throws {
        let metadata = ExecutionMetadata(
            durationMs: 5.0,
            frameworkVersion: "Vision 6.0",
            hardwareAcceleration: .ane
        )
        let original = CommandResult<String>.success("test", metadata: metadata)
        let json = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(CommandResult<String>.self, from: json)
        #expect(decoded.data == "test")
        #expect(decoded.metadata.frameworkVersion == "Vision 6.0")
    }
}

// MARK: - ExecutionMetadata Tests

@Suite struct ExecutionMetadataTests {
    @Test func recordComputesDurationCorrectly() async {
        let start = ContinuousClock.Instant.now
        // Small delay to get a non-zero measurement
        try? await Task.sleep(for: .milliseconds(10))
        let metadata = ExecutionMetadata.record(
            start: start,
            frameworkVersion: "Vision 6.0",
            hardwareAcceleration: .ane
        )
        #expect(metadata.durationMs > 0)
        #expect(metadata.hardwareAcceleration == .ane)
        #expect(metadata.frameworkVersion == "Vision 6.0")
    }
}

// MARK: - MacoreError Tests

@Suite struct MacoreErrorTests {
    @Test func errorDescriptionsAreHumanReadable() {
        #expect(MacoreError.invalidInput("empty image").localizedDescription.contains("empty image"))
        #expect(MacoreError.permissionDenied("screen recording").localizedDescription.contains("screen recording"))
        #expect(MacoreError.unsupported("macOS 13").localizedDescription.contains("macOS 13"))
    }

    @Test func errorIsCodable() throws {
        let error = MacoreError.invalidInput("test")
        let json = try JSONEncoder().encode(error)
        let decoded = try JSONDecoder().decode(MacoreError.self, from: json)
        #expect(decoded == .invalidInput("test"))
    }
}
