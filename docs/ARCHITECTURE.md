# Architecture — MacoreCLI

> Detailed architecture reference for contributors. For a high-level overview, see [README.md](../README.md).

## Table of Contents

- [System Architecture](#system-architecture)
- [Design Principles](#design-principles)
- [Layer 1: MacoreCLI (Interface)](#layer-1-macorecli-interface)
- [Layer 2: MacoreCore (Domain)](#layer-2-macorecore-domain)
- [Layer 3: MacoreServices (Adapter)](#layer-3-macoreservices-adapter)
- [Layer 4: MacoreFoundation (Infrastructure)](#layer-4-macorefoundation-infrastructure)
- [Design Patterns](#design-patterns)
- [Hardware Acceleration](#hardware-acceleration)
- [Apple Framework Matrix](#apple-framework-matrix)
- [Project Structure](#project-structure)

---

## System Architecture

```
┌──────────────────────────────────────────────────────────────┐
│            大模型 Agent（Claude Code / Cursor）                 │
│            通过 CLI 管道 或 MCP Stdio 调用                      │
└───────────────────────┬──────────────────────────────────────┘
                        │
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 1: Interface 接口层】MacoreCLI                 │
│           ArgumentParser CLI + MCP JSON-RPC stdio                │
└───────────────────────┼──────────────────────────────────────┘
                        │
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 2: Domain 领域层】MacoreCore                   │
│           Handlers + Domain Logic + Models + Protocols         │
│           纯业务逻辑，零系统框架依赖                                │
└───────────────────────┼──────────────────────────────────────┘
                        │ (依赖反转)
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 3: Adapter 适配层】MacoreServices              │
│           Vision / Speech / NLP Apple 框架封装                   │
└───────────────────────┼──────────────────────────────────────┘
                        │
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 4: Foundation 基础设施层】MacoreFoundation      │
│           DI / Formatting / Logging / Concurrency / Config      │
└──────────────────────────────────────────────────────────────┘

依赖方向（严格单向）:
  Interface → Domain ← Adapter
       ↓         ↓         ↓
        Foundation (被所有层依赖)
```

### Module Dependencies

```
MacoreCLI (可执行文件)
  ├── MacoreCore     (领域逻辑 + 协议 + Models)
  ├── MacoreServices (Apple 框架适配器)
  ├── MacoreMCP      (MCP 协议层)
  └── MacoreFoundation (基础设施)
```

**Critical rule**: `MacoreCore` NEVER imports Apple system frameworks. It depends only on protocols and Foundation base types. All Vision/Speech/NLP framework calls are isolated in `MacoreServices`.

---

## Design Principles

The codebase follows **SOLID** principles, enforced at compile time by Swift's type system:

| Principle | Application |
|-----------|-------------|
| **S** Single Responsibility | Each Service wraps a single Apple framework (e.g., `VisionOCRService` only handles `VNRecognizeTextRequest`) |
| **O** Open/Closed | `ScreenTreeBuilder` depends on protocols — swap clustering algorithm by creating a new conforming type |
| **L** Liskov Substitution | `MockOCRService` replaces `VisionOCRService` — behavioral contract enforced by the compiler |
| **I** Interface Segregation | Small granular protocols (`OCRServiceProtocol`, `ServiceLifecycle`, `CommandHandler`), composed as needed |
| **D** Dependency Inversion | CLI/Handler layers hold `any OCRServiceProtocol`, never importing concrete implementations |

---

## Layer 1: MacoreCLI (Interface)

The thinnest layer — no business logic, no direct Service imports.

- **CLI mode**: Swift `ArgumentParser`, parses arguments → calls Handler → formats output
- **MCP mode**: JSON-RPC stdio protocol, shares the same Handlers

### Key Files

| File | Purpose |
|------|---------|
| `Sources/MacoreCLI/EntryPoints/CLIEntry.swift` | Program entry point + CLI command registration |
| `Sources/MacoreCLI/EntryPoints/MCPEntry.swift` | MCP server startup |
| `Sources/MacoreCLI/Commands/VisionCommands.swift` | grab / ocr / screen-tree / detect-faces / detect-qr / segment |
| `Sources/MacoreCLI/Commands/SpeechCommands.swift` | stt / tts |
| `Sources/MacoreCLI/Commands/NLPCommands.swift` | embed / tokenize / lang / ner / rag |

---

## Layer 2: MacoreCore (Domain)

Pure business logic. Zero Apple system framework dependencies — only Foundation base types + MacoreFoundation infrastructure. All external dependencies injected through protocols.

### Protocol Stack (`Sources/MacoreCore/Protocols/`)

| File | Protocol | Purpose |
|------|----------|---------|
| `VisionProtocols.swift` | `ServiceLifecycle` | Generic service lifecycle |
| | `OCRServiceProtocol` | OCR service contract |
| | `ScreenCaptureProtocol` | Screen capture contract |
| `SpeechNLPProtocols.swift` | `STTServiceProtocol` | Speech recognition contract |
| | `TTSServiceProtocol` | Speech synthesis contract |
| | `EmbeddingServiceProtocol` | Vector embedding contract |
| | `NLPUtilityProtocol` | Tokenization / language detection / NER contract |
| `EngineProtocols.swift` | `SpatialClustering` | Spatial clustering strategy |
| | `UIPatternMatching` | UI pattern recognition strategy |
| | `ScreenTreeBuilding` | Semantic tree construction contract |
| | `Retriever` | Document retrieval contract |
| | `CommandHandler` | Command handling common contract |

### Handler Layer (`Sources/MacoreCore/Handlers/`)

Handlers are the shared business layer for CLI and MCP — every external interface calls the same Handler, zero code duplication.

| Handler | Dependencies | Function |
|---------|-------------|----------|
| `GrabHandler` | `ScreenCaptureProtocol` | Screenshot request → capture result |
| `OCRHandler` | `OCRServiceProtocol` | Image path → CGImage load → OCR → text blocks |
| `ScreenTreeHandler` | `ScreenCaptureProtocol` + `OCRServiceProtocol` + `ScreenTreeBuilding` | Screenshot → OCR → cluster → UI tree |
| `STTHandler` | `STTServiceProtocol` | File path validation → speech recognition |
| `TTSHandler` | `TTSServiceProtocol` | Text → audio file (auto-generates temp path) |
| `EmbeddingHandler` | `EmbeddingServiceProtocol` | Text validation → vectorization |
| `NLPHandler` | `NLPUtilityProtocol` | Tokenization / language detection / NER dispatch |
| `RAGHandler` | `RetrieverProtocol` | Document loading → index / search |

### Domain Engines (`Sources/MacoreCore/Domain/`)

| Component | Function | Extension Point |
|-----------|----------|-----------------|
| `ScreenTreeBuilder` | OCR blocks → lines → regions → UI tree orchestrator | Inject `SpatialClustering` and `UIPatternMatching` strategies via constructor |
| `DefaultSpatialClusterer` | Heuristic spatial clustering: y-axis sort → line merge → vertical gap region split | Replaceable with ML clusterer |
| `HeuristicPatternMatcher` | `VerticalPosition`-based UI pattern recognition + uniform-spacing list detection | Replaceable with CNN pattern recognizer |
| `ContextClusterer` | Text semantic clustering (embed → cosine similarity → greedy grouping) | Replace embedding model via `EmbeddingServiceProtocol` |
| `LocalRetriever` | Actor-isolated in-memory vector store + linear scan top-K retrieval | Replaceable with persistent vector DB |

---

## Layer 3: MacoreServices (Adapter)

Each Service wraps a single Apple system framework, implementing a Core-layer protocol. This is the **only** module with system framework dependencies.

| Service | Protocol | System Framework |
|---------|----------|-----------------|
| `VisionOCRService` | `OCRServiceProtocol` | `Vision.framework` — `VNRecognizeTextRequest` |
| `ScreenCaptureKitService` | `ScreenCaptureProtocol` | `ScreenCaptureKit.framework` — `SCScreenshotManager` |
| `SFSpeechRecognizerService` | `STTServiceProtocol` | `Speech.framework` — `SFSpeechRecognizer` |
| `AVSpeechSynthesizerService` | `TTSServiceProtocol` | `AVFAudio.framework` — `AVSpeechSynthesizer` |
| `NLEmbeddingService` | `EmbeddingServiceProtocol` | `NaturalLanguage.framework` — `NLEmbedding` |
| `NLTokenizerService` | `NLPUtilityProtocol` | `NaturalLanguage.framework` — `NLTokenizer` / `NLTagger` / `NLLanguageRecognizer` |

---

## Layer 4: MacoreFoundation (Infrastructure)

Pure utility layer — zero business semantics, depended on by all upper layers, zero external dependencies.

| Component | Function |
|-----------|----------|
| `ServiceContainer` | Lightweight DI container (NSLock thread-safe, type-safe Token) |
| `CommandResult<T>` | Unified command return wrapper (`success` + `data` + `error` + `ExecutionMetadata`) |
| `ExecutionMetadata` | Operation metadata (duration + framework version + hardware accelerator type) |
| `MacoreError` | Unified error type (6 variants, Codable) |
| `JSONOutputFormatter` | JSON formatting (primary agent consumption format) |
| `Logger` | Structured JSON logging (outputs to stderr, protects stdout data pipeline) |
| `MetricsTracker` | Actor-isolated operation metrics tracking (Phase 4 Benchmark reserved) |
| `TaskScheduler` | Backpressure-controlled concurrent task scheduler (Phase 4 reserved) |
| `CodableRect` / `CodablePoint` | CG type JSON serialization bridges |

---

## Design Patterns

| Pattern | Where Applied | Problem Solved |
|---------|--------------|----------------|
| **Protocol-Oriented** | All Services, Domain Engines | Apple system frameworks can't be mocked — protocols isolate them for testability |
| **Dependency Injection** | Handler ↔ Service ↔ Engine | CLI layer never directly instantiates Services — DI registry manages it centrally |
| **Strategy** | `SpatialClustering`, `UIPatternMatching`, `OutputFormatter` | Future upgrade to CoreML clusterer without changing any call site |
| **Command Handler** | `CommandHandler` protocol | CLI and MCP share the same Handler — zero code duplication |
| **Builder** | `ScreenTreeBuilder` | Stepwise construction (blocks→lines→regions→tree), dependencies injected per step |
| **Adapter** | Every `*ServiceImpl` | Isolates macOS version differences — API changes affect only one file |
| **Facade** | `macore` CLI entry point | External agents don't need to know about 4 layers and 20+ types |

---

## Hardware Acceleration

| Processing Type | Accelerator | Frameworks |
|----------------|-------------|------------|
| Image OCR / Face Detection / QR / Segmentation | Apple Neural Engine (ANE) | `Vision.framework` |
| Screenshot Capture & Encoding | GPU | `ScreenCaptureKit.framework` |
| Speech Recognition & Synthesis | CPU (SIMD) | `Speech.framework`, `AVFAudio.framework` |
| Text Embedding & NLP | CPU | `NaturalLanguage.framework` |

---

## Apple Framework Matrix

| Framework | Min Version | Purpose | NPU Accelerated |
|-----------|-------------|---------|-----------------|
| `Vision` | 10.15+ | OCR, face detection, barcode, person segmentation | ✅ ANE |
| `ScreenCaptureKit` | 13.0+ | Screen/window capture, streaming | ❌ GPU |
| `Speech` | 10.15+ | On-device offline speech recognition | ❌ CPU |
| `AVFAudio` | 10.15+ | Speech synthesis | ❌ CPU |
| `NaturalLanguage` | 10.15+ | Embeddings, tokenization, language detection, NER | ❌ CPU |
| `CoreGraphics` | — | Image encode/decode, coordinate math | ❌ CPU |

## External Dependencies

**Only 2 Apple official packages**, zero third-party dependencies:

```swift
dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.5.0"),
    .package(url: "https://github.com/apple/swift-testing.git", exact: "0.99.0"),
]
```

---

## Project Structure

```
MacoreCLI/
├── Package.swift                              # Swift PM manifest (5 targets)
├── Sources/
│   ├── MacoreCLI/                             # Layer 1: Interface
│   │   ├── EntryPoints/
│   │   │   ├── CLIEntry.swift                 #   ArgumentParser command registration
│   │   │   └── MCPEntry.swift                 #   MCP startup entry point (stub)
│   │   └── Commands/
│   │       ├── VisionCommands.swift           #   grab / ocr / screen-tree
│   │       ├── SpeechCommands.swift           #   stt / tts
│   │       ├── NLPCommands.swift              #   embed / tokenize / lang / rag
│   │       └── MCPCommand.swift               #   mcp (stub)
│   │
│   ├── MacoreCore/                            # Layer 2: Domain
│   │   ├── Protocols/
│   │   │   ├── VisionProtocols.swift          #   ServiceLifecycle, OCR, ScreenCapture
│   │   │   ├── SpeechNLPProtocols.swift       #   STT, TTS, Embedding, NLPUtility
│   │   │   └── EngineProtocols.swift          #   Clustering, PatternMatch, Tree, Retriever, CommandHandler
│   │   ├── Handlers/
│   │   │   ├── GrabHandler.swift
│   │   │   ├── OCRHandler.swift
│   │   │   ├── ScreenTreeHandler.swift
│   │   │   ├── STTHandler.swift
│   │   │   ├── TTSHandler.swift
│   │   │   ├── EmbeddingHandler.swift
│   │   │   ├── NLPHandler.swift
│   │   │   └── RAGHandler.swift
│   │   ├── Domain/
│   │   │   ├── Vision/
│   │   │   │   ├── ScreenTreeBuilder.swift
│   │   │   │   ├── DefaultSpatialClusterer.swift
│   │   │   │   └── HeuristicPatternMatcher.swift
│   │   │   └── NLP/
│   │   │       ├── LocalRetriever.swift
│   │   │       └── ContextClusterer.swift
│   │   └── Models/
│   │       ├── Vision/
│   │       │   └── ScreenTree.swift
│   │       ├── Speech/
│   │       │   └── SpeechModels.swift
│   │       └── NLP/
│   │           └── NLPModels.swift
│   │
│   ├── MacoreServices/                        # Layer 3: Adapter
│   │   ├── Vision/
│   │   │   ├── VisionOCRService.swift
│   │   │   └── ScreenCaptureKitService.swift
│   │   ├── Speech/
│   │   │   ├── SFSpeechRecognizerService.swift
│   │   │   └── AVSpeechSynthesizerService.swift
│   │   └── NLP/
│   │       ├── NLEmbeddingService.swift
│   │       └── NLTokenizerService.swift
│   │
│   ├── MacoreMCP/                             # MCP Protocol Layer
│   │   ├── MCPServer.swift
│   │   ├── JSONRPC.swift
│   │   ├── ToolRegistry.swift
│   │   └── Transport.swift
│   │
│   └── MacoreFoundation/                      # Layer 4: Foundation
│       ├── CoreTypes.swift                    #   CommandResult, MacoreError, ExecutionMetadata
│       ├── CGImage+Utilities.swift
│       ├── CodableCGTypes.swift               #   CodableRect, CodablePoint
│       ├── ExecutionMetadata+Factory.swift
│       ├── DI/
│       │   └── ServiceContainer.swift
│       ├── Formatting/
│       │   └── OutputFormatter.swift
│       ├── Logging/
│       │   ├── Logger.swift
│       │   └── MetricsTracker.swift
│       └── Concurrency/
│           └── TaskScheduler.swift
│
└── Tests/
    ├── MacoreFoundationTests/
    │   ├── FoundationTests.swift              #   CommandResult, ExecutionMetadata, MacoreError
    │   ├── ServiceContainerTests.swift        #   DI container + OutputFormatter
    │   └── TaskSchedulerTests.swift           #   Concurrency scheduler + MetricsTracker
    ├── MacoreCoreTests/
    │   ├── Domain/
    │   │   ├── NLPDomainTests.swift           #   CosineSimilarity, LocalRetriever, ContextClusterer
    │   │   └── VisionDomainTests.swift        #   ScreenTreeBuilder, SpatialClusterer, PatternMatcher
    │   └── Handlers/
    │       └── HandlerTests.swift             #   STT/TTS/Embedding/NLP Handler tests
    ├── MacoreServicesTests/                   #   Adapter integration tests (TODO)
    ├── MacoreMCPTests/                        #   MCP protocol tests (TODO)
    └── MacoreCLITests/                        #   CLI E2E tests (TODO)
```

---

## Concurrency Rules

- `SWIFT_STRICT_CONCURRENCY=complete` enabled
- Services use `@unchecked Sendable` with internal locking where needed
- Actor isolation for shared mutable state (e.g., `VectorStore`, `MetricsTracker`)
- `@preconcurrency import AVFoundation` for non-Sendable system types

## DI Container

`ServiceContainer` with `RegistrationToken<T>`, thread-safe via NSLock. All Handler tests use Mock services registered through the container — never real Apple frameworks.
