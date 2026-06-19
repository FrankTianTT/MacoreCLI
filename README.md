[English](README.md) | [简体中文](README.zh-CN.md)

# 🚀 MacoreCLI

> **macOS On-Device Native AI Acceleration Engine**
>
> Wraps macOS native AI/ML capabilities (Vision OCR, speech recognition & synthesis, on-device embedding, screen capture) into a zero-dependency Swift CLI toolchain — enabling cloud-based LLM agents to leverage local NPU compute at zero token cost.

[![Swift](https://img.shields.io/badge/swift-6.0-orange)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-15%2B-blue)](https://apple.com/macos)
[![License](https://img.shields.io/badge/license-MIT-green)](./LICENSE)

---

## AI Agent Integration

MacoreCLI provides standardized **Agent Skills** support, enabling AI coding assistants (Claude Code, Cursor, Codex, etc.) to automatically learn how to use this tool.

```bash
# One-click AI Agent skill installation
npx skills add frank/MacoreCLI
```

Once installed, AI agents automatically load the MacoreCLI skill when tasks involve screen perception, image analysis, speech transcription, or local search — no manual configuration required.

| Agent | Install Path | Invocation |
|-------|-------------|------------|
| **Claude Code** | `.claude/skills/macore/SKILL.md` | `/macore` or auto-trigger |
| **Cursor** | `.agents/skills/macore/SKILL.md` | Auto-trigger |
| **Codex** | `.codex/skills/macore/SKILL.md` | Auto-trigger |
| **60+ Other Agents** | `.agents/skills/macore/SKILL.md` | Auto-trigger |

> Skills use **progressive disclosure** — only ~50 tokens of metadata stay in context; the full command reference loads only when a matching task is detected, keeping the context window clean.

See [`skills/macore/SKILL.md`](./skills/macore/SKILL.md) for details.

---

## Core Value

| Pain Point | Status Quo (Cloud) | MacoreCLI Solution |
|------------|-------------------|-------------------|
| **Screen Perception** | Screenshot → upload to cloud VLM → massive token cost | Local OCR + semantic tree, returns structured JSON at zero tokens |
| **Voice Input** | Cloud STT API (latency + privacy risk) | System-native `SFSpeechRecognizer`, on-device offline recognition |
| **Text Understanding** | Dump massive logs into LLM, blow up context window | Local embedding clustering & dedup, only core info sent |
| **Batch Image Processing** | Upload each image to cloud Vision API | Local Vision framework concurrency, NPU-accelerated |
| **Environment Setup** | Python/Node.js/pip install hell | Pure Swift 6 static compilation, single binary, `brew install` |

**North Star**: Screenshot → structured UI semantic tree in <100ms, zero token cost, zero network dependency.

---

## Quick Start

### Prerequisites

- macOS 15 Sequoia+
- Apple Silicon (M1+)
- Xcode 26.0+ / Swift 6.0
- Screen Recording permission (for `grab` / `screen-tree`)

### Build

```bash
git clone https://github.com/frank/MacoreCLI.git
cd MacoreCLI
swift build --configuration release
```

Output at `.build/release/macore` — a single static binary, ~5-10MB, zero external dependencies.

### Permissions

Before using screen capture commands, grant **Screen Recording** permission in **System Settings > Privacy & Security** for your terminal application.

---

## Architecture at a Glance

```
┌──────────────────────────────────────────────────────────────┐
│            LLM Agents (Claude Code / Cursor)                   │
│            via CLI pipes or MCP stdio                          │
└───────────────────────┬──────────────────────────────────────┘
                        │
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 1: Interface】MacoreCLI                        │
│           ArgumentParser CLI + MCP JSON-RPC stdio              │
└───────────────────────┼──────────────────────────────────────┘
                        │
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 2: Domain】MacoreCore                          │
│           Handlers + Domain Logic + Models + Protocols         │
│           Pure business logic, zero framework dependencies     │
└───────────────────────┼──────────────────────────────────────┘
                        │ (dependency inversion)
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 3: Adapter】MacoreServices                     │
│           Vision / Speech / NLP Apple framework wrappers       │
└───────────────────────┼──────────────────────────────────────┘
                        │
┌───────────────────────┼──────────────────────────────────────┐
│          【Layer 4: Foundation】MacoreFoundation                 │
│           DI / Formatting / Logging / Concurrency / Config     │
└──────────────────────────────────────────────────────────────┘
```

**Strict unidirectional dependency**: Interface → Domain ← Adapter, all layers depend on Foundation.

> Full architecture: SOLID principles, design patterns, project structure tree → **[Architecture Docs](docs/ARCHITECTURE.md)**

---

## Command Overview

| Module | Command | Function | Hardware |
|--------|---------|----------|----------|
| **Vision** | `grab` | Screen capture (full/window) | GPU |
| | `ocr` | Image OCR text extraction | ✅ ANE |
| | `screen-tree` | Semantic UI tree from screen | ✅ ANE |
| | `detect-faces` | Face detection + landmarks | ✅ ANE |
| | `detect-qr` | QR/barcode recognition | ✅ ANE |
| | `segment` | Person segmentation | ✅ ANE |
| **Speech** | `stt` | On-device offline STT | CPU |
| | `tts` | Text-to-speech synthesis | CPU |
| **NLP** | `embed` | Text vectorization | CPU |
| | `tokenize` | Multi-granularity tokenization | CPU |
| | `lang` | Language detection | CPU |
| | `ner` | Named entity recognition | CPU |
| **RAG** | `rag index/search/cluster` | Local semantic retrieval | CPU |

All commands output a unified `CommandResult<T>` JSON envelope.

> Full command reference: usage, options, output formats, processing flows → **[Command Reference](docs/COMMANDS.md)**

---

## MCP Server

Starts a JSON-RPC 2.0 stdio protocol server with **15 MCP Tools** mapped to all CLI subcommands:

```bash
macore mcp
```

Claude Code config example (`~/.claude/claude_desktop_config.json`):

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

## Tests

```bash
swift test --parallel                    # Run all 69 tests
swift test --filter <Suite>              # Run a specific suite
swift test --parallel --enable-code-coverage
```

| Module | Tests | Coverage |
|--------|-------|----------|
| MacoreFoundation | 16 | CommandResult, DI, OutputFormatter, Scheduler, Metrics |
| MacoreCore (Domain) | 29 | CosineSimilarity, Retriever, Clusterer, ScreenTree, PatternMatch |
| MacoreCore (Handlers) | 9 | STT/TTS/Embedding/NLP |
| MacoreMCP | 13 | JSONRPC encoding/decoding |
| MacoreServices + CLI | 2 | Smoke tests |
| **Total** | **69** | **All passing** |

---

## Roadmap

### ✅ Completed

- [x] Swift 6 project scaffold + CI + 4-layer architecture
- [x] `grab` — ScreenCaptureKit screen capture
- [x] `ocr` — Vision OCR text extraction (NPU-accelerated)
- [x] `screen-tree` — UI semantic tree engine
- [x] `detect-faces` / `detect-qr` / `segment` — Full Vision capabilities
- [x] `stt` / `tts` — On-device speech pipeline
- [x] `embed` / `tokenize` / `lang` / `ner` — Full NLP capabilities
- [x] `rag index` / `rag search` / `rag cluster` — On-device RAG
- [x] MCP Server — JSON-RPC 2.0 stdio (15 tools)
- [x] Agent Skills — `npx skills add frank/MacoreCLI` one-click install
- [x] AGENTS.md — 60+ AI agent universal instruction file
- [x] Release CI/CD — GitHub Actions auto build + publish

### 🔲 Future Work

- [ ] Homebrew Tap (`brew install frank/macore/macore`)
- [ ] Code signing + notarization (avoid macOS Gatekeeper warnings)
- [ ] `grab --stream` — SCStream real-time screen streaming
- [ ] `screen-tree --watch` — continuous screen change monitoring
- [ ] RAG vector persistence (currently in-memory only)
- [ ] `NLContextualEmbedding` (macOS 14+) for precise RAG matching
- [ ] Smart document chunking (512 char chunks + overlap)
- [ ] Benchmark report (Cloud API vs MacoreCLI local NPU comparison)
- [ ] Integration tests + E2E tests + snapshot tests

---

## Tech Stack

| Component | Technology |
|-----------|-----------|
| Language | Swift 6 (Complete Concurrency Checking) |
| Build System | Swift Package Manager |
| CLI Framework | [swift-argument-parser](https://github.com/apple/swift-argument-parser) 1.5.0 |
| Test Framework | [swift-testing](https://github.com/apple/swift-testing) 0.99.0 |
| Target Platform | macOS 15 Sequoia+ (Apple Silicon M1+) |
| CI | GitHub Actions (macos-15 runner) |

**External dependencies**: Only 2 Apple official packages, zero third-party dependencies.

---

## Comparison

| Tool | Runtime | Local Perception | MCP | Local AI | Binary Size |
|------|---------|-----------------|-----|----------|-------------|
| **MacoreCLI** | Swift 6 native | ✅ OCR/STT/Embedding | ✅ 15 Tools | ✅ Full on-device NPU | ~5MB |
| OpenCLI | Node.js | ❌ (CDP bridge) | ❌ | ❌ | ~50MB+ |
| MiniMax CLI | Node.js | ❌ | ✅ SKILL.md | ❌ (Cloud API) | ~30MB+ |
| Goose CLI | Rust | ❌ (Filesystem) | ✅ Native | ❌ | ~15MB |

---

## Documentation

| Document | Content |
|----------|---------|
| [Architecture](docs/ARCHITECTURE.md) | 4-layer architecture, SOLID principles, design patterns, project structure, framework matrix |
| [Commands](docs/COMMANDS.md) | Full CLI command reference, options, output formats, MCP tool list |
| [Contributing](CONTRIBUTING.md) | Dev setup, packaging, release process, code signing |
| [AGENTS.md](AGENTS.md) | Universal AI agent instructions (60+ tools) |
| [CLAUDE.md](CLAUDE.md) | Claude Code development conventions |

---

## License

MIT — see [LICENSE](./LICENSE).
