import MacoreCore
import MacoreFoundation
import MacoreServices

// MARK: - Tool Definition

/// An MCP Tool definition as returned by `tools/list`.
public struct MCPTool: Codable, Sendable {
    public let name: String
    public let description: String
    public let inputSchema: MCPInputSchema

    public init(name: String, description: String, inputSchema: MCPInputSchema) {
        self.name = name
        self.description = description
        self.inputSchema = inputSchema
    }
}

public struct MCPInputSchema: Codable, Sendable {
    public let type: String
    public let properties: [String: MCPProperty]?
    public let required: [String]?

    public init(type: String = "object", properties: [String: MCPProperty]? = nil, required: [String]? = nil) {
        self.type = type
        self.properties = properties
        self.required = required
    }

}

public struct MCPProperty: Codable, Sendable {
    public let type: String
    public let description: String

    public init(type: String, description: String) {
        self.type = type
        self.description = description
    }
}

// MARK: - Tool Registry

/// Registry of all available MCP Tools with their handlers.
/// Maps MCP `tools/call` method invocations to the appropriate Handler.
public final class ToolRegistry: @unchecked Sendable {
    private typealias ToolHandler = @Sendable (JSONValue?) async throws -> JSONValue

    private var tools: [MCPTool] = []
    private var handlers: [String: ToolHandler] = [:]

    // Pre-initialized services
    private let captureService: ScreenCaptureKitService
    private let ocrService: VisionOCRService
    private let sttService: SFSpeechRecognizerService
    private let ttsService: AVSpeechSynthesizerService
    private let embeddingService: NLEmbeddingService
    private let tokenizerService: NLTokenizerService
    private let faceDetector: VisionFaceDetector
    private let barcodeDetector: VisionBarcodeDetector
    private let segmentService: VisionSegmentationService

    // Shared RAG retriever — both index and search must use the same instance
    // so that indexed documents are visible to subsequent searches.
    private let ragRetriever: LocalRetriever
    private let sharedRAGHandler: RAGHandler

    public init() {
        self.captureService = ScreenCaptureKitService()
        self.ocrService = VisionOCRService()
        self.sttService = SFSpeechRecognizerService()
        self.ttsService = AVSpeechSynthesizerService()
        self.embeddingService = NLEmbeddingService()
        self.tokenizerService = NLTokenizerService()
        self.faceDetector = VisionFaceDetector()
        self.barcodeDetector = VisionBarcodeDetector()
        self.segmentService = VisionSegmentationService()
        self.ragRetriever = LocalRetriever(embeddingService: self.embeddingService)
        self.sharedRAGHandler = RAGHandler(retriever: self.ragRetriever)
        registerAllTools()
    }

    // MARK: - Public API

    /// All registered tools (for `tools/list`).
    public func listTools() -> [MCPTool] { tools }

    /// Invoke a tool by name with parameters.
    public func callTool(name: String, params: JSONValue?) async throws -> JSONValue {
        guard let handler = handlers[name] else {
            throw MacoreError.invalidInput("Unknown tool: \(name)")
        }
        return try await handler(params)
    }

    // MARK: - Registration

    private func registerAllTools() {
        // Vision
        registerScreenGrab()
        registerScreenOCR()
        registerScreenTree()
        registerDetectFaces()
        registerDetectBarcode()
        registerSegmentPerson()
        // Speech
        registerSpeechSTT()
        registerSpeechTTS()
        // NLP
        registerTextEmbed()
        registerTextTokenize()
        registerTextLanguageDetect()
        registerTextNER()
        // RAG
        registerRAGIndex()
        registerRAGSearch()
        registerRAGCluster()
    }

    private func register(_ tool: MCPTool, handler: @escaping ToolHandler) {
        tools.append(tool)
        handlers[tool.name] = handler
    }

    // MARK: - Vision Tools

    private func registerScreenGrab() {
        register(MCPTool(
            name: "screen_grab",
            description: "Capture a screenshot of the screen or a specific window.",
            inputSchema: MCPInputSchema(properties: [
                "window_id": MCPProperty(type: "integer", description: "Optional window ID to capture.")
            ])
        )) { params in
            let windowID = self.extractWindowID(from: params)
            let handler = GrabHandler(captureService: self.captureService)
            let result = try await handler.handle(GrabRequest(windowID: windowID))
            return self.encodeResult(result)
        }
    }

    private func registerScreenOCR() {
        register(MCPTool(
            name: "screen_ocr",
            description: "Extract text from an image using on-device Vision OCR (NPU accelerated).",
            inputSchema: MCPInputSchema(
                properties: [
                    "image_path": MCPProperty(type: "string", description: "Path to the image file."),
                    "language": MCPProperty(type: "string", description: "Language code (e.g. en-US, zh-Hans)."),
                ],
                required: ["image_path"]
            )
        )) { params in
            let path = try self.requiredString("image_path", from: params)
            let lang = self.optionalString("language", from: params, default: "en-US")
            let handler = OCRHandler(ocrService: self.ocrService)
            let result = try await handler.handle(OCRRequest(imagePath: path, language: lang))
            return self.encodeResult(result)
        }
    }

    private func registerScreenTree() {
        register(MCPTool(
            name: "screen_tree",
            description: "Build a semantic UI tree from the current screen (OCR → spatial clustering → pattern recognition).",
            inputSchema: MCPInputSchema(properties: [
                "window_id": MCPProperty(type: "integer", description: "Optional window ID."),
                "language": MCPProperty(type: "string", description: "Language code for OCR."),
            ])
        )) { params in
            let windowID = self.extractWindowID(from: params)
            let lang = self.optionalString("language", from: params, default: "en-US")

            let treeBuilder = ScreenTreeBuilder(
                clusterer: DefaultSpatialClusterer(),
                patternMatcher: HeuristicPatternMatcher()
            )
            let handler = ScreenTreeHandler(
                captureService: self.captureService,
                ocrService: self.ocrService,
                treeBuilder: treeBuilder
            )
            let result = try await handler.handle(ScreenTreeRequest(windowID: windowID, language: lang))
            return self.encodeResult(result)
        }
    }

    private func registerDetectFaces() {
        register(MCPTool(
            name: "detect_faces",
            description: "Detect faces in an image with bounding boxes and optional landmarks.",
            inputSchema: MCPInputSchema(
                properties: [
                    "image_path": MCPProperty(type: "string", description: "Path to image file."),
                    "min_confidence": MCPProperty(type: "number", description: "Minimum confidence (0.0–1.0)."),
                    "landmarks": MCPProperty(type: "boolean", description: "Include face landmarks."),
                ],
                required: ["image_path"]
            )
        )) { params in
            let path = try self.requiredString("image_path", from: params)
            let minConf = self.optionalFloat("min_confidence", from: params, default: 0.5)
            let withLandmarks = self.optionalBool("landmarks", from: params)

            let image = try MacoreFoundation.loadCGImage(from: path)
            let result = try await withLandmarks
                ? self.faceDetector.detectFacesWithLandmarks(image, minConfidence: minConf)
                : self.faceDetector.detectFaces(image, minConfidence: minConf)
            return self.encodeResult(result)
        }
    }

    private func registerDetectBarcode() {
        register(MCPTool(
            name: "detect_barcode",
            description: "Detect QR codes and barcodes in an image.",
            inputSchema: MCPInputSchema(
                properties: ["image_path": MCPProperty(type: "string", description: "Path to image file.")],
                required: ["image_path"]
            )
        )) { params in
            let path = try self.requiredString("image_path", from: params)
            let image = try MacoreFoundation.loadCGImage(from: path)
            let result = try await self.barcodeDetector.detectBarcodes(image)
            return self.encodeResult(result)
        }
    }

    private func registerSegmentPerson() {
        register(MCPTool(
            name: "segment_person",
            description: "Generate a person segmentation mask for an image.",
            inputSchema: MCPInputSchema(
                properties: ["image_path": MCPProperty(type: "string", description: "Path to image file.")],
                required: ["image_path"]
            )
        )) { params in
            let path = try self.requiredString("image_path", from: params)
            let image = try MacoreFoundation.loadCGImage(from: path)
            let result = try await self.segmentService.generatePersonMask(image)
            return self.encodeResult(result)
        }
    }

    // MARK: - Speech Tools

    private func registerSpeechSTT() {
        register(MCPTool(
            name: "speech_stt",
            description: "Transcribe an audio file to text using on-device speech recognition.",
            inputSchema: MCPInputSchema(
                properties: [
                    "file_path": MCPProperty(type: "string", description: "Path to audio file."),
                    "locale": MCPProperty(type: "string", description: "Language locale (e.g. zh-Hans, en-US)."),
                ],
                required: ["file_path"]
            )
        )) { params in
            let path = try self.requiredString("file_path", from: params)
            let locale = self.optionalString("locale", from: params, default: "en-US")
            let handler = STTHandler(sttService: self.sttService)
            let result = try await handler.handle(STTRequest(filePath: path, locale: locale))
            return self.encodeResult(result)
        }
    }

    private func registerSpeechTTS() {
        register(MCPTool(
            name: "speech_tts",
            description: "Synthesize text to an audio file using on-device speech synthesis.",
            inputSchema: MCPInputSchema(
                properties: [
                    "text": MCPProperty(type: "string", description: "Text to synthesize."),
                    "voice": MCPProperty(type: "string", description: "Voice identifier."),
                    "rate": MCPProperty(type: "number", description: "Speech rate (0.0–1.0)."),
                ],
                required: ["text"]
            )
        )) { params in
            let text = try self.requiredString("text", from: params)
            let voice = self.optionalString("voice", from: params, default: "com.apple.voice.compact.en-US.Samantha")
            let rate = self.optionalFloat("rate", from: params, default: 0.5)
            let handler = TTSHandler(ttsService: self.ttsService)
            let result = try await handler.handle(TTSRequest(text: text, voice: voice, rate: rate))
            return self.encodeResult(result)
        }
    }

    // MARK: - NLP Tools

    private func registerTextEmbed() {
        register(MCPTool(
            name: "text_embed",
            description: "Generate a sentence embedding vector using on-device NLEmbedding.",
            inputSchema: MCPInputSchema(
                properties: ["text": MCPProperty(type: "string", description: "Text to embed.")],
                required: ["text"]
            )
        )) { params in
            let text = try self.requiredString("text", from: params)
            let handler = EmbeddingHandler(embeddingService: self.embeddingService)
            let result = try await handler.handle(EmbeddingRequest(text: text))
            return self.encodeResult(result)
        }
    }

    private func registerTextTokenize() {
        register(MCPTool(
            name: "text_tokenize",
            description: "Tokenize text into words/sentences/paragraphs using NLTokenizer.",
            inputSchema: MCPInputSchema(
                properties: [
                    "text": MCPProperty(type: "string", description: "Text to tokenize."),
                    "unit": MCPProperty(type: "string", description: "Token unit: word, sentence, paragraph, document."),
                ],
                required: ["text"]
            )
        )) { params in
            let text = try self.requiredString("text", from: params)
            let unitStr = self.optionalString("unit", from: params, default: "word")
            let unit: TokenUnit = switch unitStr {
            case "sentence": .sentence; case "paragraph": .paragraph
            case "document": .document; default: .word
            }
            let handler = NLPHandler(tokenizerService: self.tokenizerService)
            let result = try handler.tokenize(TokenizeRequest(text: text, unit: unit))
            return self.encodeResult(CommandResult.success(result))
        }
    }

    private func registerTextLanguageDetect() {
        register(MCPTool(
            name: "text_lang_detect",
            description: "Detect the language of input text using NLLanguageRecognizer.",
            inputSchema: MCPInputSchema(
                properties: ["text": MCPProperty(type: "string", description: "Text to analyze.")],
                required: ["text"]
            )
        )) { params in
            let text = try self.requiredString("text", from: params)
            let handler = NLPHandler(tokenizerService: self.tokenizerService)
            let result = try handler.detectLanguage(LanguageDetectRequest(text: text))
            return self.encodeResult(CommandResult.success(result))
        }
    }

    private func registerTextNER() {
        register(MCPTool(
            name: "text_ner",
            description: "Extract named entities (people, places, organizations) from text using NLTagger.",
            inputSchema: MCPInputSchema(
                properties: ["text": MCPProperty(type: "string", description: "Text to analyze.")],
                required: ["text"]
            )
        )) { params in
            let text = try self.requiredString("text", from: params)
            let handler = NLPHandler(tokenizerService: self.tokenizerService)
            let result = try handler.extractEntities(NERRequest(text: text))
            return self.encodeResult(CommandResult.success(result))
        }
    }

    // MARK: - RAG Tools

    private func registerRAGIndex() {
        register(MCPTool(
            name: "rag_index",
            description: "Index documents from a directory for local semantic search.",
            inputSchema: MCPInputSchema(
                properties: [
                    "path": MCPProperty(type: "string", description: "Path to directory or file."),
                    "prefix": MCPProperty(type: "string", description: "Optional ID prefix."),
                ],
                required: ["path"]
            )
        )) { params in
            let path = try self.requiredString("path", from: params)
            let prefix = params?["prefix"]?.stringValue
            let result = try await self.sharedRAGHandler.index(RAGIndexRequest(path: path, idPrefix: prefix))
            return self.encodeResult(result)
        }
    }

    private func registerRAGSearch() {
        register(MCPTool(
            name: "rag_search",
            description: "Search indexed documents using semantic similarity.",
            inputSchema: MCPInputSchema(
                properties: [
                    "query": MCPProperty(type: "string", description: "Search query."),
                    "top_k": MCPProperty(type: "integer", description: "Number of results (default: 5)."),
                ],
                required: ["query"]
            )
        )) { params in
            let query = try self.requiredString("query", from: params)
            let topK = self.optionalInt("top_k", from: params, default: 5)
            let result = try await self.sharedRAGHandler.search(RAGSearchRequest(query: query, topK: topK))
            return self.encodeResult(result)
        }
    }

    private func registerRAGCluster() {
        register(MCPTool(
            name: "rag_cluster",
            description: "Cluster text lines by semantic similarity for deduplication.",
            inputSchema: MCPInputSchema(
                properties: [
                    "texts": MCPProperty(type: "array", description: "Array of text strings to cluster."),
                    "threshold": MCPProperty(type: "number", description: "Similarity threshold (0.0–1.0, default: 0.85)."),
                ],
                required: ["texts"]
            )
        )) { params in
            guard case .array(let arr) = params?["texts"] else {
                throw MacoreError.invalidInput("texts array is required.")
            }
            let threshold = self.optionalFloat("threshold", from: params, default: 0.85)
            let texts = arr.compactMap { $0.stringValue }
            let clusterer = ContextClusterer(embeddingService: self.embeddingService)
            let result = try await clusterer.cluster(texts, threshold: threshold)
            return self.encodeResult(CommandResult.success(result))
        }
    }

    // MARK: - Helpers

    /// Extract a required string parameter, throwing if missing.
    private func requiredString(_ key: String, from params: JSONValue?) throws -> String {
        guard let value = params?[key]?.stringValue else {
            throw MacoreError.invalidInput("\(key) is required.")
        }
        return value
    }

    /// Extract an optional string parameter with a default.
    private func optionalString(_ key: String, from params: JSONValue?, default defaultValue: String) -> String {
        params?[key]?.stringValue ?? defaultValue
    }

    /// Extract an optional float parameter with a default.
    private func optionalFloat(_ key: String, from params: JSONValue?, default defaultValue: Float) -> Float {
        if case .number(let n) = params?[key] { return Float(n) }
        return defaultValue
    }

    /// Extract an optional integer parameter with a default.
    private func optionalInt(_ key: String, from params: JSONValue?, default defaultValue: Int) -> Int {
        if case .integer(let n) = params?[key] { return n }
        return defaultValue
    }

    /// Extract an optional boolean parameter with a default.
    private func optionalBool(_ key: String, from params: JSONValue?, default defaultValue: Bool = false) -> Bool {
        params?[key]?.boolValue ?? defaultValue
    }

    /// Extract a window ID, supporting both string and integer representations.
    private func extractWindowID(from params: JSONValue?) -> UInt32? {
        if let id = params?["window_id"]?.stringValue.flatMap(UInt32.init) { return id }
        if case .integer(let id) = params?["window_id"] { return UInt32(id) }
        return nil
    }

    /// Encode a CommandResult as JSONValue for MCP response.
    private func encodeResult<T: Codable & Sendable>(_ result: CommandResult<T>) -> JSONValue {
        JSONValue.wrap(result) ?? .null
    }

}
