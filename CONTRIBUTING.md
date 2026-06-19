# Contributing to MacoreCLI

This document covers everything from local development to packaging and distribution. Whether you're fixing a bug or preparing a release, this is your guide.

## Table of Contents

- [Development Setup](#development-setup)
- [Build & Test](#build--test)
- [Architecture](#architecture)
- [Adding a Command](#adding-a-command)
- [Skills System (AI Agent Integration)](#skills-system-ai-agent-integration)
- [Packaging & Distribution](#packaging--distribution)
  - [Homebrew Distribution](#homebrew-distribution)
  - [Skills Distribution (npx skills)](#skills-distribution-npx-skills)
  - [Direct Binary Download](#direct-binary-download)
- [Release Process](#release-process)
- [Code Signing & Notarization](#code-signing--notarization)

---

## Development Setup

### Prerequisites

- macOS 15 Sequoia or later
- Apple Silicon Mac (M1/M2/M3/M4)
- Xcode 16.0+ (for Swift 6.0 toolchain)
- Screen Recording permission (for `grab` / `screen-tree` commands)

### Clone & Setup

```bash
git clone https://github.com/frank/MacoreCLI.git
cd MacoreCLI
swift build
```

All dependencies are fetched automatically by Swift Package Manager. The only external dependencies are Apple's own packages (`swift-argument-parser`, `swift-testing`).

---

## Build & Test

```bash
# Debug build
swift build

# Release build (single static binary at .build/release/macore)
swift build -c release

# Run all tests (parallel)
swift test --parallel

# Run specific test suite
swift test --filter CosineSimilarityTests

# With code coverage
swift test --parallel --enable-code-coverage
```

---

## Architecture

MacoreCLI follows a strict 4-layer architecture with unidirectional dependencies:

```
CLI / MCP (Interface) → Handlers + Domain (MacoreCore) → Apple Adapters (MacoreServices) → Infrastructure (MacoreFoundation)
```

**Critical rule**: `MacoreCore` NEVER imports Apple system frameworks.

See **[docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md)** for the full architecture reference — SOLID principles, design patterns, layer details, project structure tree, and framework matrix.

---

## Adding a Command

1. **Define protocol** in `Sources/MacoreCore/Protocols/` (if new service needed)
2. **Define models** in `Sources/MacoreCore/Models/`
3. **Implement Service** in `Sources/MacoreServices/`
4. **Implement Handler** in `Sources/MacoreCore/Handlers/`
5. **Add CLI Command** in `Sources/MacoreCLI/Commands/`
6. **Register** in `Sources/MacoreCLI/EntryPoints/CLIEntry.swift`
7. **Add MCP Tool** in `Sources/MacoreMCP/ToolRegistry.swift`
8. **Write tests** in `Tests/`
9. **Update** `skills/macore/SKILL.md` if the command changes the agent-facing API

---

## Skills System (AI Agent Integration)

### How Agents Discover MacoreCLI

MacoreCLI tells AI agents (Claude Code, Cursor, Codex, etc.) how to use it through **SKILL.md files** — an open standard for agent skills. The skill is loaded on-demand (progressive disclosure): only ~50 tokens of metadata stay in context permanently; the full command reference loads when the agent matches a task to the skill's description.

### File Layout

```
MacoreCLI/
├── skills/                    ← Source of truth. `npx skills add` reads from here.
│   └── macore/
│       └── SKILL.md           ← YAML frontmatter + agent instructions
├── AGENTS.md                  ← Universal agent instructions (60+ agents)
└── CLAUDE.md                  ← Claude Code development instructions
```

### Skill File Format

Every SKILL.md has YAML frontmatter with three key fields:

```yaml
---
name: macore                    # Invoked as /macore in Claude Code
description: >                  # THIS IS THE CRITICAL FIELD.
  Use MacoreCLI to access ...   # The agent matches tasks against this description
  Triggers on tasks involving   # to decide when to load the full skill.
  screen perception, image      # Max ~1024 chars. Write for semantic match, not
  analysis, audio ...           # keyword match.
allowed-tools: Bash(macore:*), Read   # Restrict tool access for safety
---
```

### Development Flow for Skills

When you add or change commands:

1. Edit `skills/macore/SKILL.md` to reflect new/changed commands
2. Update the quick reference table
3. If adding a new class of capability, expand the description to trigger on new task types
4. Test locally: the skill is in `.claude/skills/macore/SKILL.md` and loads automatically in Claude Code

---

## Packaging & Distribution

MacoreCLI is distributed through **three channels**:

| Channel | Purpose | User Command |
|---------|---------|-------------|
| **Homebrew** | Binary installation for macOS users | `brew install frank/macore/macore` |
| **npx skills** | AI agent skill installation | `npx skills add frank/MacoreCLI` |
| **GitHub Releases** | Direct binary download | Download from Releases page |

### Homebrew Distribution

Homebrew is the recommended way for macOS users to install the `macore` binary. The setup requires two components:

#### 1. The Formula

Create a Homebrew tap repository: `frank/homebrew-macore` (or `frank/homebrew-tap`).

The formula file `Formula/macore.rb`:

```ruby
class Macore < Formula
  desc "macOS native AI acceleration engine — CLI and MCP server"
  homepage "https://github.com/frank/MacoreCLI"
  url "https://github.com/frank/MacoreCLI/releases/download/v0.1.0/macore-arm64.tar.gz"
  sha256 "<SHA256_OF_TARBALL>"
  license "MIT"
  version "0.1.0"

  depends_on macos: :sequoia
  depends_on arch: :arm64

  def install
    bin.install "macore"
  end

  def post_install
    ohai "MacoreCLI installed successfully!"
    ohai ""
    ohai "To enable AI agent integration (Claude Code, Cursor, Codex):"
    ohai "  npx skills add frank/MacoreCLI"
    ohai ""
    ohai "For MCP mode, add to your agent config:"
    ohai '  {"mcpServers": {"macore": {"command": "/opt/homebrew/bin/macore", "args": ["mcp"]}}}'
    ohai ""
    ohai "IMPORTANT: Grant Screen Recording permission for screen commands."
  end

  test do
    system "#{bin}/macore", "--help"
  end
end
```

#### 2. Creating the Tap

```bash
# 1. Create the tap repository on GitHub
#    Go to https://github.com/new and create: frank/homebrew-macore

# 2. Clone and add the formula
git clone https://github.com/frank/homebrew-macore.git
cd homebrew-macore
mkdir -p Formula
# Create Formula/macore.rb with the content above
git add Formula/macore.rb
git commit -m "Add macore formula v0.1.0"
git push

# 3. Users can now install with:
#    brew tap frank/macore
#    brew install macore
```

#### 3. Updating the Formula for Each Release

After creating a GitHub Release (see [Release Process](#release-process)):

```bash
# Download the release tarball
curl -LO https://github.com/frank/MacoreCLI/releases/download/v<VERSION>/macore-arm64.tar.gz

# Calculate SHA256
shasum -a 256 macore-arm64.tar.gz

# Update Formula/macore.rb:
#   - Change url to new version
#   - Update sha256
#   - Update version

git add Formula/macore.rb
git commit -m "macore v<VERSION>"
git push
```

### Skills Distribution (npx skills)

The skills ecosystem uses the `skills` CLI (maintained by Vercel Labs) as the universal installer. Users install MacoreCLI's AI agent skills with:

```bash
npx skills add frank/MacoreCLI
```

#### How It Works

1. `npx skills` reads the `skills/` directory from your GitHub repo
2. It copies each `SKILL.md` file to the user's agent-specific directories:

| Agent | Project-Local Path | Global Path |
|-------|-------------------|-------------|
| Claude Code | `./.claude/skills/macore/SKILL.md` | `~/.claude/skills/macore/SKILL.md` |
| Codex | `./.codex/skills/macore/SKILL.md` | `~/.codex/skills/macore/SKILL.md` |
| Cursor / Universal | `./.agents/skills/macore/SKILL.md` | `~/.agents/skills/macore/SKILL.md` |

3. Agents discover the skill through the `<available_skills>` block in `AGENTS.md` or through their native skill discovery

#### Installation Options

```bash
# Install all skills from the repo
npx skills add frank/MacoreCLI

# Install a specific skill
npx skills add frank/MacoreCLI --skill macore

# Install globally (available in all projects)
npx skills add frank/MacoreCLI -g

# Target specific agents
npx skills add frank/MacoreCLI -a claude-code -a cursor

# Non-interactive (CI/CD)
npx skills add frank/MacoreCLI --skill macore -g -y
```

#### Repository Structure Requirements

The `npx skills` CLI auto-discovers skills from your repo. The only requirement:

```
MacoreCLI/
└── skills/
    └── <skill-name>/
        └── SKILL.md       ← Must have YAML frontmatter with name + description
```

Optional bundled files (scripts, reference docs, assets) are supported but not required for MacoreCLI since the binary is installed separately via Homebrew.

#### Testing Skill Installation

```bash
# Test that your skill is discoverable
npx skills add frank/MacoreCLI --list

# Test a local install (from your dev directory)
npx skills add ./ --skill macore

# Verify it appears in Claude Code
ls .claude/skills/macore/SKILL.md
```

### Direct Binary Download

Users can also download the binary directly from GitHub Releases:

```bash
curl -LO https://github.com/frank/MacoreCLI/releases/download/v0.1.0/macore-arm64.tar.gz
tar xzf macore-arm64.tar.gz
sudo cp macore /usr/local/bin/
```

---

## Release Process

### Step-by-Step Release Checklist

#### 1. Prepare the Release

```bash
# Ensure all tests pass
swift test --parallel

# Bump version in Package.swift if needed
# (MacoreCLI doesn't have a version constant — add one if desired)

# Update CHANGELOG if you maintain one

# Commit everything
git add -A
git commit -m "Prepare v<VERSION> release"
git push origin main
```

#### 2. Create a Git Tag

```bash
git tag -a v<VERSION> -m "Release v<VERSION>"
git push origin v<VERSION>
```

#### 3. Build the Release Binary

```bash
# Clean build
swift build -c release --arch arm64

# Create distribution tarball
cd .build/release
tar czf macore-arm64.tar.gz macore
shasum -a 256 macore-arm64.tar.gz  # Save this for the Homebrew formula
```

#### 4. Create GitHub Release

Go to https://github.com/frank/MacoreCLI/releases/new

- **Tag**: `v<VERSION>`
- **Title**: `MacoreCLI v<VERSION>`
- **Attach**: `.build/release/macore-arm64.tar.gz`
- **Release notes**: Summarize changes since last release

Or use the GitHub CLI:

```bash
gh release create v<VERSION> \
  --title "MacoreCLI v<VERSION>" \
  --notes "Release notes here" \
  .build/release/macore-arm64.tar.gz
```

#### 5. Update Homebrew Formula

Follow the [Updating the Formula](#3-updating-the-formula-for-each-release) steps to update the Homebrew tap with the new version and SHA256.

### Automated Release (GitHub Actions)

The repository includes `.github/workflows/release.yml` which triggers on tag pushes. It:

1. Builds the release binary (`swift build -c release --arch arm64`)
2. Creates a tarball
3. Generates a SHA256 checksum
4. Creates a GitHub Release with the tarball attached
5. Prints the SHA256 for easy Homebrew formula update

To use it:

```bash
git tag -a v0.1.0 -m "Release v0.1.0"
git push origin v0.1.0
```

The workflow handles the rest. After it completes, update the Homebrew formula with the published SHA256.

### Versioning

MacoreCLI follows [Semantic Versioning](https://semver.org/):

- **MAJOR**: Breaking changes to CLI interface or MCP tool schema
- **MINOR**: New commands, new MCP tools, new output fields (backwards-compatible)
- **PATCH**: Bug fixes, performance improvements, docs updates

---

## Code Signing & Notarization

### Why Sign?

Unsigned binaries trigger macOS Gatekeeper warnings. For a smooth user experience:

1. **Ad-hoc signing** (free): `codesign -s - macore` — removes "unidentified developer" but still shows Gatekeeper on first run
2. **Apple Developer signing** (requires $99/year): Full notarization, no Gatekeeper warning

### Ad-hoc Signing (Minimum)

```bash
# Ad-hoc sign the release binary
codesign --force --sign - .build/release/macore

# Verify
codesign -dvvv .build/release/macore
```

### Full Notarization (Recommended for Public Distribution)

Requires Apple Developer Program membership ($99/year).

```bash
# 1. Code sign with Developer ID
codesign --force --sign "Developer ID Application: Your Name (TEAMID)" \
  --options runtime --timestamp .build/release/macore

# 2. Create a signed tarball (preserves the signature)
tar czf macore-arm64.tar.gz macore

# 3. Submit for notarization
xcrun notarytool submit macore-arm64.tar.gz \
  --apple-id "your@email.com" \
  --team-id "TEAMID" \
  --password "@keychain:AC_PASSWORD" \
  --wait

# 4. Check notarization status
xcrun notarytool log <submission-id> \
  --apple-id "your@email.com" \
  --team-id "TEAMID" \
  --password "@keychain:AC_PASSWORD"
```

See Apple's [Notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) documentation for details.

---

## Supporting Files Reference

| File | Purpose | Audience |
|------|---------|----------|
| `README.md` | Project overview, command reference, architecture (English) | Humans |
| `README.zh-CN.md` | 项目概览、命令参考、架构说明（简体中文） | 中文用户 |
| `AGENTS.md` | Universal agent instructions with `<available_skills>` block | AI agents (60+ tools) |
| `CLAUDE.md` | Claude Code development conventions | Claude Code |
| `skills/macore/SKILL.md` | Agent skill: on-demand command reference | AI agents (loaded when task matches) |
| `CONTRIBUTING.md` | This file — packaging, release, development guide | Contributors |
| `docs/ARCHITECTURE.md` | Detailed 4-layer architecture, SOLID principles, design patterns | Contributors |
| `docs/COMMANDS.md` | Full CLI command reference with output formats | Contributors |
| `.github/workflows/test.yml` | CI: build + test on push/PR | CI/CD |
| `.github/workflows/release.yml` | CD: build binary + create GitHub Release | CI/CD |
| `LICENSE` | MIT license | Legal |

---

## Questions?

Open an issue at https://github.com/frank/MacoreCLI/issues
