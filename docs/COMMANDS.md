# Command Reference — MacoreCLI

> Full CLI command reference. For a quick overview, see [README.md](../README.md).

## Table of Contents

- [Module A: Vision & Screen](#module-a-vision--screen)
  - [`macore grab`](#macore-grab)
  - [`macore ocr`](#macore-ocr)
  - [`macore screen-tree`](#macore-screen-tree)
- [Module B: Speech](#module-b-speech)
  - [`macore stt`](#macore-stt)
  - [`macore tts`](#macore-tts)
- [Module C: NLP & Local RAG](#module-c-nlp--local-rag)
  - [`macore embed`](#macore-embed)
  - [`macore tokenize`](#macore-tokenize)
  - [`macore lang`](#macore-lang)
  - [`macore rag`](#macore-rag)
- [Module D: MCP Server](#module-d-mcp-server)
- [Output Format](#output-format)

---

## Module A: Vision & Screen

Vision module provides screen capture, OCR text extraction, and semantic UI tree construction. All OCR processing is hardware-accelerated via Apple Neural Engine (ANE/NPU).

### `macore grab`

Capture full-screen or window-specific screenshots, with optional base64 encoding for pipe transport.

```bash
# Full screen → stdout JSON
macore grab

# Full screen → base64 PNG pipe output
macore grab --base64

# Specific window capture (by window ID)
macore grab --window-id 12345
```

| Attribute | Value |
|-----------|-------|
| Framework | `ScreenCaptureKit` (macOS 13+) |
| Acceleration | GPU |
| Output | JSON + optional base64 PNG |

---

### `macore ocr`

End-side optical character recognition on images. Returns text blocks with coordinates and confidence scores.

```bash
# Basic OCR
macore ocr screenshot.png

# Specify language
macore ocr screenshot.png --lang zh-Hans

# Fast mode (trades accuracy for speed)
macore ocr screenshot.png --fast

# English OCR
macore ocr screenshot.png --lang en-US
```

**Output format** (JSON):

```json
{
  "success": true,
  "data": [
    {
      "text": "Settings",
      "boundingBox": { "x": 100, "y": 20, "width": 80, "height": 22 },
      "confidence": 0.98
    }
  ],
  "metadata": {
    "durationMs": 12.5,
    "frameworkVersion": "Vision",
    "hardwareAcceleration": "ane"
  }
}
```

| Attribute | Value |
|-----------|-------|
| Framework | `Vision.framework` (`VNRecognizeTextRequest`) |
| Acceleration | Apple Neural Engine (ANE) |
| Languages | en-US, zh-Hans, zh-Hant, ja-JP, ko-KR, fr-FR, de-DE, and more |

---

### `macore screen-tree`

Capture current screen → OCR extraction → spatial clustering → UI pattern recognition → hierarchical JSON tree. This is MacoreCLI's core differentiating capability.

```bash
# Full screen analysis
macore screen-tree

# Specific window analysis
macore screen-tree --window-id 12345

# Specify OCR language
macore screen-tree --lang zh-Hans
```

**Processing flow:**

```
Screen Capture → OCR Extraction → TextObservation List
    ↓
Spatial Clustering (DefaultSpatialClusterer)
    → mergeIntoLines: merge adjacent text blocks into lines
    → splitRegions: split into UI regions based on spacing
    ↓
Pattern Recognition (HeuristicPatternMatcher)
    → Top region → NavigationBar
    → Bottom region → TabBar
    → Middle region → List / TextBlock
    ↓
Output: ScreenTree (hierarchical JSON UI Tree)
```

**Output format:**

```json
{
  "success": true,
  "data": {
    "appName": null,
    "bounds": { "x": 0, "y": 0, "width": 1512, "height": 982 },
    "orientation": "portrait",
    "children": [
      {
        "type": "navigation_bar",
        "bounds": { "x": 0, "y": 0, "width": 1512, "height": 44 },
        "children": [
          {
            "type": "button",
            "label": "← Back",
            "action": "click",
            "center": { "x": 30, "y": 22 },
            "bounds": {...}
          }
        ]
      },
      {
        "type": "list",
        "bounds": { "x": 0, "y": 44, "width": 1512, "height": 938 },
        "children": [...]
      }
    ]
  }
}
```

**Key parameters:**

| Parameter | Value |
|-----------|-------|
| OCR vertical/horizontal alignment tolerance | ±5px |
| Text line merge spacing threshold | 1.5× line height |
| List pattern detection | Uniform spacing + variance < 30% mean |

---

## Module B: Speech

Speech module uses Apple's system-level on-device speech recognition and synthesis engines. Zero cloud API dependencies.

### `macore stt`

On-device offline speech-to-text for audio files or microphone input.

```bash
# English audio transcription
macore stt meeting.wav --locale en-US

# Chinese Mandarin
macore stt recording.wav --locale zh-Hans

# Real-time microphone input (10 seconds)
macore stt --mic --duration 10 --locale en-US
```

| Attribute | Value |
|-----------|-------|
| Framework | `Speech.framework` (`SFSpeechRecognizer`) |
| Acceleration | CPU |
| Mode | Forced on-device (`requiresOnDeviceRecognition = true`) |
| Input | Audio file + real-time mic (`--mic` + `--duration`) |
| Audio requirements | PCM, 16kHz+ sample rate, mono |
| Features | Word-level timestamps, confidence scores, async/await bridge |

---

### `macore tts`

Text-to-speech synthesis — output to file or direct playback.

```bash
# English synthesis
macore tts "Hello, world" --voice com.apple.voice.compact.en-US.Samantha

# Chinese synthesis + slow rate
macore tts "你好世界" --voice com.apple.voice.compact.zh-CN.Tingting --rate 0.3

# Specify output path
macore tts "Task completed" --output-file /tmp/result.aac

# Direct speaker playback (no file written)
macore tts "Done" --speak
```

| Attribute | Value |
|-----------|-------|
| Framework | `AVFAudio.framework` (`AVSpeechSynthesizer`) |
| Acceleration | CPU |
| Output | AAC file (`--output-file`) + direct playback (`--speak`) |

---

## Module C: NLP & Local RAG

NLP module provides text vectorization, tokenization, language detection, named entity recognition, and local semantic search.

### `macore embed`

Convert text to high-dimensional semantic vectors (Sentence Embedding).

```bash
# Sentence vectorization
macore embed "This is a test sentence."

# Specify model revision
macore embed "你好世界" --revision 3
```

**Output format:**

```json
{
  "success": true,
  "data": {
    "vector": [0.123, -0.456, 0.789, ...],
    "dimension": 768,
    "revision": 3,
    "modelName": "NLEmbedding.sentenceEmbedding"
  }
}
```

| Attribute | Value |
|-----------|-------|
| Framework | `NaturalLanguage.framework` (`NLEmbedding.sentenceEmbedding`) |
| Acceleration | CPU |
| Details | Auto-detects input language, `Double` → `Float` precision conversion, dimension determined at runtime |

---

### `macore tokenize`

Multi-granularity tokenization: word, sentence, paragraph, or document level.

```bash
# Word tokenization (default)
macore tokenize "The quick brown fox"

# Sentence tokenization
macore tokenize "Hello. World!" --unit sentence

# Paragraph tokenization
macore tokenize "Paragraph one.\n\nParagraph two." --unit paragraph
```

---

### `macore lang`

Detect primary language and alternative hypotheses.

```bash
macore lang "这是一段中文文本"
macore lang "This is English text"
```

**Output:**

```json
{
  "languageCode": "zh-Hans",
  "confidence": 0.99,
  "hypotheses": [
    { "languageCode": "zh-Hans", "confidence": 0.99 },
    { "languageCode": "zh-Hant", "confidence": 0.15 }
  ]
}
```

---

### `macore rag`

Index local documents and perform semantic search — entirely on-device, zero data leaves the machine.

```bash
# Index a document directory
macore rag index ./docs

# Index specific files with namespace prefix
macore rag index ./project --prefix project-v1

# Semantic search (top-5 results)
macore rag search "数据库连接失败的原因" --top-k 5

# Search with more results
macore rag search "error handling" -k 10
```

**Retrieval engine characteristics:**

| Feature | Implementation |
|---------|---------------|
| Vector storage | Actor-isolated in-memory store (`[String: [Float]]`) |
| Similarity | Pure Swift cosine similarity (`CosineSimilarity.compute`) |
| Document loading | Recursive directory traversal, text-file filtering |
| Thread safety | Swift Actor guaranteed concurrency safety |
| Supported formats | `.txt`, `.md`, `.swift`, `.json`, `.xml`, `.csv`, `.log`, `.yaml`, `.yml`, `.html`, `.py`, `.js`, `.ts`, `.sh` |

> **Current limitation**: Pure in-memory storage — index is lost on process exit (persistence planned).

---

## Module D: MCP Server

MCP Server provides JSON-RPC 2.0 over stdio protocol support, registering **15 MCP Tools** mapping to all CLI subcommands. LLM agents (Claude Code, Cursor, etc.) can call local AI capabilities via MCP protocol.

```bash
# Start MCP Server mode
macore mcp
```

### Registered MCP Tools

| Category | Tool Name | CLI Equivalent |
|----------|-----------|----------------|
| Vision | `screen_grab` | `macore grab` |
| Vision | `screen_ocr` | `macore ocr` |
| Vision | `screen_tree` | `macore screen-tree` |
| Vision | `detect_faces` | `macore detect-faces` |
| Vision | `detect_qr` | `macore detect-qr` |
| Vision | `segment_person` | `macore segment` |
| Speech | `speech_stt` | `macore stt` |
| Speech | `speech_tts` | `macore tts` |
| NLP | `text_embed` | `macore embed` |
| NLP | `text_tokenize` | `macore tokenize` |
| NLP | `text_lang_detect` | `macore lang` |
| NLP | `text_ner` | `macore ner` |
| RAG | `rag_index` | `macore rag index` |
| RAG | `rag_search` | `macore rag search` |
| RAG | `rag_cluster` | `macore rag cluster` |

### Claude Code Configuration

`~/.claude/claude_desktop_config.json`:

```json
{
  "mcpServers": {
    "macore": {
      "command": "/opt/homebrew/bin/macore",
      "args": ["mcp"]
    }
  }
}
```

---

## Output Format

All commands return structured JSON in the `CommandResult<T>` envelope:

```json
{
  "success": true,
  "data": { ... },
  "error": null,
  "metadata": {
    "durationMs": 12.5,
    "frameworkVersion": "Vision",
    "hardwareAcceleration": "ane"
  }
}
```

- **stdout**: JSON data (machine-readable, agent consumption format)
- **stderr**: Structured JSON logs (never pollutes the data pipeline)
