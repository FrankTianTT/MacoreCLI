# CLAUDE.md — MacoreCLI Development

## Build & Test

```bash
swift build                    # Debug build
swift build -c release         # Release build (single binary)
swift test --parallel          # Run 73 tests
swift test --filter <Suite>    # Run specific suite
```

## Architecture (Strict 4-Layer)

```
CLI / MCP (Interface)
    ↓ depends on
Handlers + Domain Logic (MacoreCore)
    ↓ depends on protocols (dependency inversion)
Apple Framework Adapters (MacoreServices)
    ↓ shared foundation
Infrastructure (MacoreFoundation)
```

**Critical rule**: MacoreCore NEVER imports Apple system frameworks. It depends only on protocols and Foundation base types. All Vision/Speech/NLP framework calls are in MacoreServices.

## Adding a New Command

1. Define protocol in `MacoreCore/Protocols/` (if new service needed)
2. Define models in `MacoreCore/Models/`
3. Implement Service in `MacoreServices/`
4. Implement Handler in `MacoreCore/Handlers/`
5. Add CLI Command in `MacoreCLI/Commands/`
6. Register in `CLIEntry.swift`
7. Add MCP Tool in `ToolRegistry.swift`
8. Write tests

## Key Patterns

- **DI**: `ServiceContainer` with `RegistrationToken<T>`, thread-safe via NSLock
- **Protocol-driven**: Every Apple framework is behind a protocol for mock testing
- **CommandResult<T>**: Universal return wrapper (success + data + error + metadata)
- **Mock-first testing**: All Handler tests use Mock services, never real Apple frameworks

## Concurrency Rules

- `SWIFT_STRICT_CONCURRENCY=complete` enabled
- Services use `@unchecked Sendable` with internal locking where needed
- Actor isolation for shared mutable state (e.g., `VectorStore`, `MetricsTracker`)
- `@preconcurrency import AVFoundation` for non-Sendable system types

## Reference Docs

- [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) — Full architecture: layer details, SOLID principles, design patterns, project structure, framework matrix
- [docs/COMMANDS.md](./docs/COMMANDS.md) — Complete CLI command reference with output formats
- [CONTRIBUTING.md](./CONTRIBUTING.md) — Dev setup, packaging, release process, code signing
