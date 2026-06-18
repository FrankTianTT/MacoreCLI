# AGENTS.md — MacoreCLI

> **AI Agent Instructions**: This file is loaded into the context of AI coding agents (Claude Code, Cursor, Codex, Gemini CLI, Windsurf, Aider, and 60+ others) when they interact with this repository.

## What is MacoreCLI?

MacoreCLI is a zero-dependency macOS CLI tool that wraps Apple's native AI/ML frameworks (Vision, Speech, NaturalLanguage, ScreenCaptureKit) into structured JSON output consumed by LLM agents. It runs entirely on-device via Apple Neural Engine — zero network calls, zero token cost for perception tasks.

## How Agents Use MacoreCLI

Agents invoke MacoreCLI through **two modes**:

### 1. CLI Mode (Unix pipes)

```bash
macore <command> [options]
```

All commands output deterministic structured JSON. Use this for one-shot operations in shell scripts.

### 2. MCP Mode (JSON-RPC stdio)

```bash
macore mcp
```

Starts a persistent MCP server. Register in your agent configuration to call any MacoreCLI capability as a native tool.

---

<skills_system priority="1">

## Available Skills

<available_skills>

<skill>
<name>macore</name>
<description>Use MacoreCLI to access macOS native AI capabilities — screen OCR, face detection, QR scanning, person segmentation, on-device speech recognition/synthesis, text embedding, and local RAG semantic search. All processing runs on Apple Neural Engine, zero network calls, zero token cost. Triggers on tasks involving screen perception, image analysis, audio transcription, text vectorization, or local document search.</description>
<location>project</location>
</skill>

</available_skills>

<usage>
When users ask you to perform tasks, check if any of the available skills above can help complete the task more effectively.

How to invoke skills:
- Claude Code: use the Skill tool with name "macore" or type /macore
- Other agents: read skills/macore/SKILL.md for detailed command reference

Installation: `npx skills add frank/MacoreCLI`
</usage>

</skills_system>

---

## Available Commands

| Command | Function | Framework | NPU |
|---------|----------|-----------|-----|
| `macore grab` | Screenshot (full screen / window / region) | ScreenCaptureKit | GPU |
| `macore ocr` | Extract text + bounding boxes from image | Vision | ✅ ANE |
| `macore screen-tree` | Build semantic UI tree from screen | Vision + clustering | ✅ ANE |
| `macore detect-faces` | Face detection + landmarks | Vision | ✅ ANE |
| `macore detect-qr` | QR / barcode recognition | Vision | ✅ ANE |
| `macore segment` | Person segmentation mask | Vision | ✅ ANE |
| `macore stt` | Speech-to-text (file or mic) | Speech | CPU |
| `macore tts` | Text-to-speech (file or speak) | AVFAudio | CPU |
| `macore embed` | Text → embedding vector | NaturalLanguage | CPU |
| `macore tokenize` | Word/sentence/paragraph tokenization | NaturalLanguage | CPU |
| `macore lang` | Language detection | NaturalLanguage | CPU |
| `macore ner` | Named entity recognition | NaturalLanguage | CPU |
| `macore rag index` | Index documents for semantic search | NLEmbedding | CPU |
| `macore rag search` | Semantic search over indexed docs | NLEmbedding | CPU |
| `macore rag cluster` | Cluster text by semantic similarity | NLEmbedding | CPU |

## Key Design Rules

1. **All output is JSON**. Every command returns structured `CommandResult<T>` with `success`, `data`, `error`, and `metadata` fields.
2. **No external dependencies**. The binary is a single statically-linked Swift executable.
3. **Permission required**. Screen capture commands (`grab`, `screen-tree`) need Screen Recording permission in System Settings.
4. **macOS 15+ only**. Requires Apple Silicon (M1+) for NPU acceleration.
5. **On-device only**. All processing happens locally. Zero data leaves the machine.

## Project Structure

```
Sources/
  MacoreFoundation/   — DI container, models, formatting, logging, concurrency
  MacoreCore/         — Protocols, handlers, domain logic (zero framework deps)
  MacoreServices/     — Apple framework adapters (Vision, Speech, NLP)
  MacoreMCP/          — MCP JSON-RPC server + transport + 15 tools
  MacoreCLI/          — CLI entry + ArgumentParser commands
```

## When to Use Each Command

- **"What's on the screen?"** → `macore screen-tree` (structured UI tree, not raw pixels)
- **"Read text from this image"** → `macore ocr <path>`
- **"Are there faces in this photo?"** → `macore detect-faces <path>`
- **"Transcribe this meeting"** → `macore stt <file> --locale zh-Hans`
- **"Index my docs and search them"** → `macore rag index ./docs && macore rag search "query"`
- **"Deduplicate these logs"** → `macore rag cluster < errors.log --threshold 0.85`
