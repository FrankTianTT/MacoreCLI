[English](README.md) | [简体中文](README.zh-CN.md)

# 🚀 MacoreCLI

> **macOS 端侧原生智能加速引擎**
>
> 将 macOS 系统原生的 AI/ML 能力（Vision OCR、语音识别合成、端侧 Embedding、屏幕捕获）封装为零依赖的 Swift CLI 工具链，让云端大模型 Agent 零成本调用本地 NPU 算力。

[![Swift](https://img.shields.io/badge/swift-6.0-orange)](https://swift.org)
[![macOS](https://img.shields.io/badge/macOS-15%2B-blue)](https://apple.com/macos)
[![License](https://img.shields.io/badge/license-MIT-green)](./LICENSE)

---

## AI Agent 集成

MacoreCLI 提供标准化的 **Agent Skills** 支持，让 AI 编程助手（Claude Code、Cursor、Codex 等）自动学会如何使用本工具。

```bash
# 一键安装 AI Agent 技能
npx skills add frank/MacoreCLI
```

安装后，AI Agent 会在需要屏幕感知、图像分析、语音转录或本地搜索时自动加载 MacoreCLI 技能，无需手工配置。

| Agent | 安装路径 | 调用方式 |
|-------|---------|---------|
| **Claude Code** | `.claude/skills/macore/SKILL.md` | `/macore` 或自动匹配触发 |
| **Cursor** | `.agents/skills/macore/SKILL.md` | 自动匹配触发 |
| **Codex** | `.codex/skills/macore/SKILL.md` | 自动匹配触发 |
| **其他 60+ Agent** | `.agents/skills/macore/SKILL.md` | 自动匹配触发 |

> 技能采用**渐进式披露**机制 —— 仅 ~50 tokens 的元数据常驻上下文，完整命令参考在匹配到相关任务时才加载，不污染上下文窗口。

详见 [`skills/macore/SKILL.md`](./skills/macore/SKILL.md)。

---

## 核心价值

| 痛点 | 现状（云端方案） | MacoreCLI 方案 |
|------|-----------------|---------------|
| **屏幕感知** | 截图→上传云端 VLM→消耗大量 Token | 本地 OCR + 语义树，零 Token 返回结构化 JSON |
| **语音输入** | 云端 STT API 调用（延迟 + 隐私风险） | 系统原生 `SFSpeechRecognizer`，端侧离线识别 |
| **文本理解** | 海量日志丢给大模型，撑爆上下文窗口 | 本地 Embedding 聚类去重，只传核心信息 |
| **图片批处理** | 逐张上传云端 Vision API | 本地 Vision 框架并发处理，NPU 加速 |
| **环境依赖** | Python/Node.js/pip install 地狱 | 纯 Swift 6 静态编译，单一二进制，`brew install` 即用 |

**北极星指标**: 从截图到结构化 UI 语义树，延迟 <100ms，零 Token 消耗，零网络依赖。

---

## 快速开始

### 前置条件

- macOS 15 Sequoia+
- Apple Silicon (M1+)
- Xcode 26.0+ / Swift 6.0
- 屏幕录制权限（用于 `grab` / `screen-tree` 命令）

### 编译

```bash
git clone https://github.com/frank/MacoreCLI.git
cd MacoreCLI
swift build --configuration release
```

编译产物位于 `.build/release/macore`，单一静态二进制文件，大小约 5-10MB，零外部依赖。

### 权限配置

在使用截图相关命令前，需要在 **系统设置 > 隐私与安全性 > 屏幕录制** 中授权终端应用。

---

## 架构概览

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
```

**严格单向依赖**: Interface → Domain ← Adapter，所有层依赖 Foundation。

> 完整架构设计、SOLID 原则应用、设计模式详解、项目结构树 → **[架构文档](docs/ARCHITECTURE.md)**

---

## 命令概览

| 模块 | 命令 | 功能 | 硬件加速 |
|------|------|------|---------|
| **Vision** | `grab` | 屏幕截图（全屏/窗口） | GPU |
| | `ocr` | 图片 OCR 文本提取 | ✅ ANE |
| | `screen-tree` | 屏幕语义 UI 树 | ✅ ANE |
| | `detect-faces` | 人脸检测 + 特征点 | ✅ ANE |
| | `detect-qr` | 二维码/条码识别 | ✅ ANE |
| | `segment` | 人像分割 | ✅ ANE |
| **Speech** | `stt` | 端侧离线语音识别 | CPU |
| | `tts` | 文字转语音 | CPU |
| **NLP** | `embed` | 文本向量化 | CPU |
| | `tokenize` | 多粒度分词 | CPU |
| | `lang` | 语言检测 | CPU |
| | `ner` | 命名实体识别 | CPU |
| **RAG** | `rag index/search/cluster` | 本地语义检索 | CPU |

所有命令输出统一的 `CommandResult<T>` JSON 格式。

> 完整命令用法、参数说明、输出格式示例 → **[命令参考](docs/COMMANDS.md)**

---

## MCP Server

启动 JSON-RPC 2.0 stdio 协议服务器，注册 **15 个 MCP Tool**，对应所有 CLI 子命令：

```bash
macore mcp
```

Claude Code 配置示例（`~/.claude/claude_desktop_config.json`）：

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

## 测试

```bash
swift test --parallel                    # 运行全部 69 个测试
swift test --filter <Suite>              # 运行指定 Suite
swift test --parallel --enable-code-coverage
```

| 模块 | 测试数 | 覆盖范围 |
|------|--------|---------|
| MacoreFoundation | 16 | CommandResult, DI, OutputFormatter, Scheduler, Metrics |
| MacoreCore (Domain) | 29 | CosineSimilarity, Retriever, Clusterer, ScreenTree, PatternMatch |
| MacoreCore (Handlers) | 9 | STT/TTS/Embedding/NLP |
| MacoreMCP | 13 | JSONRPC 编解码 |
| MacoreServices + CLI | 2 | 桩测试 |
| **合计** | **69** | **全部通过** |

---

## Roadmap

### ✅ 已完成

- [x] Swift 6 项目脚手架 + CI + 四层架构
- [x] `grab` — ScreenCaptureKit 截图
- [x] `ocr` — Vision OCR 文本提取（NPU 加速）
- [x] `screen-tree` — UI 语义树引擎
- [x] `detect-faces` / `detect-qr` / `segment` — Vision 全能力
- [x] `stt` / `tts` — 端侧语音链路
- [x] `embed` / `tokenize` / `lang` / `ner` — NLP 全能力
- [x] `rag index` / `rag search` / `rag cluster` — 端侧 RAG
- [x] MCP Server — JSON-RPC 2.0 stdio（15 个 Tool）
- [x] Agent Skills — `npx skills add frank/MacoreCLI` 一键安装
- [x] AGENTS.md — 60+ AI Agent 通用指令文件
- [x] Release CI/CD — GitHub Actions 自动构建 + 发布

### 🔲 未来规划

- [ ] Homebrew Tap (`brew install frank/macore/macore`)
- [ ] 代码签名 + 公证（避免 macOS Gatekeeper 拦截）
- [ ] `grab --stream` — SCStream 实时屏幕流
- [ ] `screen-tree --watch` — 持续屏幕变化监听
- [ ] RAG 向量持久化（当前进程内纯内存存储）
- [ ] `NLContextualEmbedding`（macOS 14+）精确 RAG 匹配
- [ ] 文档智能切片（512 char chunks + overlap）
- [ ] Benchmark 报告（云端 API vs MacoreCLI 本地 NPU 对比）
- [ ] 集成测试 + E2E 测试 + 快照测试补充

---

## 技术栈

| 组件 | 技术 |
|------|------|
| 语言 | Swift 6（Complete Concurrency Checking） |
| 构建系统 | Swift Package Manager |
| CLI 框架 | [swift-argument-parser](https://github.com/apple/swift-argument-parser) 1.5.0 |
| 测试框架 | [swift-testing](https://github.com/apple/swift-testing) 0.99.0 |
| 目标平台 | macOS 15 Sequoia+（Apple Silicon M1+） |
| CI | GitHub Actions (macos-15 runner) |

**外部依赖**: 仅 2 个 Apple 官方包，零第三方依赖。

---

## 竞品对比

| 工具 | 语言/运行时 | 本地感知 | MCP | 本地 AI | 包体积 |
|------|------------|---------|-----|---------|--------|
| **MacoreCLI** | Swift 6 原生 | ✅ OCR/STT/Embedding | ✅ 15 Tools | ✅ 全端侧 NPU | ~5MB |
| OpenCLI | Node.js | ❌ (CDP 桥接) | ❌ | ❌ | ~50MB+ |
| MiniMax CLI | Node.js | ❌ | ✅ SKILL.md | ❌ (云端 API) | ~30MB+ |
| Goose CLI | Rust | ❌ (文件系统) | ✅ 原生 | ❌ | ~15MB |

---

## 文档索引

| 文档 | 内容 |
|------|------|
| [架构文档](docs/ARCHITECTURE.md) | 四层架构详解、SOLID 原则、设计模式、项目结构、框架矩阵 |
| [命令参考](docs/COMMANDS.md) | 完整 CLI 命令用法、参数说明、输出格式、MCP Tool 列表 |
| [贡献指南](CONTRIBUTING.md) | 开发环境、打包发布、Release 流程、代码签名 |
| [AGENTS.md](AGENTS.md) | AI Agent 通用指令（60+ 工具） |
| [CLAUDE.md](CLAUDE.md) | Claude Code 开发约定 |

---

## License

MIT — 详见 [LICENSE](./LICENSE).
