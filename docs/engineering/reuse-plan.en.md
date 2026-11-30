---
title: Shared component and project template conventions
status: current
owner: project-maintainers
updated: 2026-11-30
---

# Shared component and project template conventions

[中文](reuse-plan.md)

Goal: make this project a real consumer of the shared library while providing an offline-copyable, standalone macOS Shell project template. Supports system `/bin/zsh` and BSD tools on macOS 14+; Bash/Linux compatibility is not promised.

Implement in this order, committing independently after each validated step:

| Stage | Delivery and acceptance |
| --- | --- |
| 1 Boundary | This document fixes interfaces, dependencies, compatibility, and migration rules |
| 2 Extraction | Standalone `packages/zsh-kit` component; existing `lib` adapters; full application regression |
| 3 Distribution | Standalone contract tests, version-pinned offline vendor, hash checks, explicit upgrades |
| 4 Template | Centralized metadata, generator, minimal CLI, tests, and CI; generation into a path with spaces |
| 5 Example | File-organizer example, repeated runs and failure recovery, compatibility upgrade drill |

Dependency direction: `bin/setup/maintain → lib (application adapters) → packages/zsh-kit/lib`. New projects use the same component through `vendor/zsh-kit`; the shared library must not reference business directories back.

| Original component | Shared mechanism | Retained in the application |
| --- | --- | --- |
| colors | Log levels, timing | Existing UI and compatibility functions |
| command_runtime/workflow | Command preview, execution, stage error propagation | DRY_RUN default, install recovery hints |
| resource_lock | Real-path locks, release, re-entry | Resource identity for the Homebrew prefix |
| config_writer | Atomic replace, managed blocks, INI batches | `.zshrc` location, manager identity |
| logging | Byte rotation, retention, capture and drain | Log location, environment variable naming |

Public functions use `sk_`, internal functions use `_sk_`, and state uses `SK_`. Legacy functions are forwarded in the application layer; private implementations are not part of the compatibility promise. Loading a module only defines functions and namespaced state; it does not access the network, create files, change caller options, or install traps. Repeated loading must not clear runtime state. Only explicitly executed functions may create resources and exit hooks.

Data goes to stdout and diagnostics to stderr. Arguments are positional and fully quoted; invalid arguments return 2, operation failures return non-zero, and executors and stage orchestration preserve the exit code of the invoked action. Actions must explicitly check critical commands even when run under `if`/`||`, not rely solely on errexit.

Log policy is configured through `SK_LOG_*`, and the directory is passed by the caller. Capture must start and end in pairs, and ending preserves the business exit code. Configuration writes build a candidate file in the same directory and replace it; identical content is not rewritten, and failures keep the original file. Multi-file business transactions remain the application layer's responsibility; extended attributes/ACLs and cross-file atomicity are not promised.

The lock protocol keeps `/tmp/macos-scripts-locks-$EUID` (a protocol-compatible name, not project directory configuration), hashes the normalized resource path with SHA-256, and never deletes the fcntl lock file; old and new projects share the same protocol. Synchronous call chains may re-enter, but parallel writer tasks must not be spawned inside a locked transaction. Acquisition order: business run lock, Homebrew instance, configuration file.

The vendor must carry the version, license, source revision, and per-file digests. Nothing is downloaded or updated at runtime; upgrades require explicit sync, diff review, and consumer tests. 0.x minor changes require interface review; patch upgrades keep the existing public contract.

Validation uses the [development guide](../guides/development.en.md) as the only command source. Core tests must run from a copied, standalone package; template tests must use a temporary HOME, a path with spaces, and the renamed project. Validation must not install software, modify real user configuration, or organize user files.

Risk control: keep the application adapters and the standalone Bootstrap generation check; one commit per stage so each can be reverted independently. The template does not include Homebrew, release, or remote Bootstrap by default; add them later per project needs.

Status: all five stages are complete; see the [acceptance record](reuse-validation.en.md) for commits, validation results, and uncovered platforms.
