---
name: macore
description: >
  Use MacoreCLI to access macOS native AI capabilities — screen OCR, face detection,
  QR scanning, person segmentation, on-device speech recognition/synthesis, text
  embedding, and local RAG semantic search. All processing runs on Apple Neural Engine,
  zero network calls, zero token cost. Triggers on tasks involving screen perception,
  image analysis, audio transcription, text vectorization, or local document search.
allowed-tools: Bash(macore:*), Read
---

# MacoreCLI — macOS Native AI Acceleration Engine

MacoreCLI gives you zero-cost access to Apple's on-device AI frameworks through a CLI and MCP server. Use it whenever you need to perceive the macOS desktop, analyze images, transcribe audio, synthesize speech, or perform local semantic search — without burning cloud API tokens.

## Quick Reference

| Task | Command |
|------|---------|
| Capture screen | `macore grab [--window-id <id>] [--base64]` |
| OCR an image | `macore ocr <image-path> [--lang zh-Hans] [--fast]` |
| Screen UI tree | `macore screen-tree [--window-id <id>] [--lang zh-Hans]` |
| Detect faces | `macore detect-faces <image-path> [--min-confidence 0.5] [--landmarks]` |
| Scan QR/barcodes | `macore detect-qr <image-path>` |
| Segment person | `macore segment <image-path>` |
| Transcribe audio | `macore stt <file-path> [--locale zh-Hans]` |
| Mic transcription | `macore stt --mic [--locale zh-Hans] [--duration 30]` |
| Synthesize speech | `macore tts "<text>" [--voice <id>] [--rate 0.5] [--output-file <path>]` |
| Play speech | `macore tts "<text>" --speak` |
| Embed text | `macore embed "<text>" [--revision <n>]` |
| Tokenize text | `macore tokenize "<text>" [--unit word|sentence|paragraph|document]` |
| Detect language | `macore lang "<text>"` |
| Named entities | `macore ner "<text>"` |
| Index documents | `macore rag index <path> [--prefix <ns>]` |
| Semantic search | `macore rag search "<query>" [--top-k 5]` |
| Cluster text | `macore rag cluster <file-path> [--threshold 0.85]` |

## MCP Server (Preferred Mode)

Start the MCP server for persistent tool access:

```bash
macore mcp
```

### Agent Configuration

**Claude Code** — add to `~/.claude/claude_desktop_config.json`:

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

**Cursor** — add to `.cursor/mcp.json`:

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

Available MCP tools: `screen_grab`, `screen_ocr`, `screen_tree`, `detect_faces`, `detect_qr`, `segment_person`, `speech_stt`, `speech_tts`, `text_embed`, `text_tokenize`, `text_lang_detect`, `text_ner`, `rag_index`, `rag_search`, `rag_cluster`.

## Command Details

### Vision Commands

#### `macore grab` — Screen Capture

```bash
macore grab                             # Full screen → JSON with base64 PNG
macore grab --window-id 12345           # Specific window
macore grab --base64                    # Base64 PNG to stdout (pipe-friendly)
```

#### `macore ocr` — Optical Character Recognition (NPU)

```bash
macore ocr screenshot.png
macore ocr screenshot.png --lang zh-Hans
macore ocr screenshot.png --fast        # Lower accuracy, higher speed
```

Output: `CommandResult<[TextObservation]>` — `text`, `boundingBox`, `confidence` per observation.

#### `macore screen-tree` — Semantic UI Tree (Highest Leverage)

Captures the screen, OCR-extracts all text, spatially clusters text blocks into lines and regions, and classifies UI components. **Use this when an agent needs to "see" the screen and interact with UI elements.**

```bash
macore screen-tree
macore screen-tree --window-id 12345
macore screen-tree --lang zh-Hans
```

Output: `CommandResult<ScreenTree>` — hierarchical JSON with `type` (navigation_bar, list, button, tab_bar, tab_item, list_item, text_block), `label`, `bounds`, `action`, `center` (clickable coordinates).

#### `macore detect-faces` — Face Detection

```bash
macore detect-faces photo.jpg
macore detect-faces photo.jpg --landmarks        # Include eyes/nose/mouth
macore detect-faces photo.jpg --min-confidence 0.7
```

#### `macore detect-qr` — Barcode/QR Scanning

```bash
macore detect-qr qrcode.png
```

Output: `CommandResult<[BarcodeDetectResult]>` — `payload`, `type`, `boundingBox`.

#### `macore segment` — Person Segmentation

```bash
macore segment photo.jpg
```

Output: `CommandResult<SegmentationResult>` — `maskBase64` (PNG, white=person), `width`, `height`.

### Speech Commands

#### `macore stt` — Speech-to-Text (On-Device)

```bash
macore stt meeting.wav --locale en-US
macore stt recording.wav --locale zh-Hans
macore stt --mic --locale en-US --duration 15   # Live microphone
```

Requirements: PCM audio, 16kHz+, mono. On-device only — **zero network**.

#### `macore tts` — Text-to-Speech

```bash
macore tts "Hello world" --output-file /tmp/greeting.aac
macore tts "任务完成" --voice com.apple.voice.compact.zh-CN.Tingting --speak
macore tts "Slow speech" --rate 0.3
```

### NLP Commands

#### `macore embed` — Text Vectorization

```bash
macore embed "This is a test sentence."
```

Output: `CommandResult<EmbeddingResult>` — `vector` ([Float]), `dimension`, `revision`, `modelName`.

#### `macore tokenize` — Tokenization

```bash
macore tokenize "Hello world" --unit word
macore tokenize "Hello. World!" --unit sentence
```

#### `macore lang` — Language Detection

```bash
macore lang "这是一段中文"
```

Output: `languageCode`, `confidence`, `hypotheses`.

#### `macore ner` — Named Entity Recognition

```bash
macore ner "Tim Cook visited Shanghai last Tuesday"
```

Output: entities with `text`, `tag` (PersonalName, OrganizationName, PlaceName), character offsets.

### RAG Commands

```bash
# Index → Search workflow
macore rag index ./docs --prefix project-v1
macore rag search "error handling patterns" --top-k 5

# Log deduplication
macore rag cluster < error.log --threshold 0.85
```

Supported file types: `.txt`, `.md`, `.swift`, `.json`, `.xml`, `.csv`, `.log`, `.yaml`, `.yml`, `.html`, `.py`, `.js`, `.ts`, `.sh`.

**Note:** The index is in-memory per MCP session. Index and search within the same session.

## Output Format

All commands return `CommandResult<T>`:

```json
{
  "success": true,
  "data": { "..." : "..." },
  "error": null,
  "metadata": {
    "durationMs": 12.5,
    "frameworkVersion": "Vision",
    "hardwareAcceleration": "ane",
    "timestamp": "2026-06-18T10:30:00Z"
  }
}
```

On error:
```json
{
  "success": false,
  "data": null,
  "error": {
    "type": "invalidInput",
    "message": "Cannot load image from: /nonexistent.png"
  },
  "metadata": { "..." : "..." }
}
```

## Error Types

| Error | Meaning |
|-------|---------|
| `invalidInput` | Bad parameters (missing file, unsupported format) |
| `permissionDenied` | Missing Screen Recording or Microphone permission |
| `frameworkError` | Apple framework returned unexpected result |
| `unsupported` | Feature not available on this macOS version |
| `timeout` | Operation exceeded timeout |
| `internalError` | Logic error (should not happen) |

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `MACORE_LOG_LEVEL` | `info` | `debug`, `info`, `warning`, `error` |
| `MACORE_OUTPUT_FORMAT` | `json` | `json` or `markdown` |
| `MACORE_MAX_CONCURRENCY` | CPU cores | Max parallel operations |

## Best Practices for Agents

1. **Prefer `screen-tree` over `grab` + external OCR** — it returns structured UI data, not pixels.
2. **Use `rag cluster` before sending logs to the user** — deduplicates repetitive errors.
3. **Check `metadata.hardwareAcceleration`** — `ane` means NPU-accelerated.
4. **Permissions must be pre-granted** — screen recording and microphone access in System Settings.
5. **MCP mode is preferred for multi-step tasks** — single connection, multiple tool calls.
6. **Always handle `success: false`** — permission denials and unsupported locales are recoverable.
7. **Use `--mic` mode for real-time transcription** — no need to save files for quick voice input.
