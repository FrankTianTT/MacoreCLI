import Foundation

public struct STTResult: Codable, Sendable {
    public let text: String
    public let locale: String
    public let confidence: Float?
    public let durationSeconds: Double
    public let segments: [STTSegment]?

    public init(
        text: String,
        locale: String,
        confidence: Float? = nil,
        durationSeconds: Double,
        segments: [STTSegment]? = nil
    ) {
        self.text = text
        self.locale = locale
        self.confidence = confidence
        self.durationSeconds = durationSeconds
        self.segments = segments
    }
}

public struct STTSegment: Codable, Sendable {
    public let text: String
    public let startSeconds: Double
    public let endSeconds: Double
    public let confidence: Float

    public init(text: String, startSeconds: Double, endSeconds: Double, confidence: Float) {
        self.text = text
        self.startSeconds = startSeconds
        self.endSeconds = endSeconds
        self.confidence = confidence
    }
}

public struct TTSConfig: Codable, Sendable {
    public let voice: String
    public let rate: Float
    public let language: String

    public init(voice: String = "Samantha", rate: Float = 0.5, language: String = "en-US") {
        self.voice = voice
        self.rate = rate
        self.language = language
    }
}

public struct TTSResult: Codable, Sendable {
    public let filePath: String
    public let durationSeconds: Double
    public let format: String

    public init(filePath: String, durationSeconds: Double, format: String = "aac") {
        self.filePath = filePath
        self.durationSeconds = durationSeconds
        self.format = format
    }
}
