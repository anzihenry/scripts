---
title: Shared library and template acceptance record
status: current
owner: project-maintainers
updated: 2026-11-30
---

# Shared library and template acceptance record

[中文](reuse-validation.md)

Date: 2026-10-23. Local machine: macOS 27.0.1 (26A434), arm64, system Zsh 5.9.

All five stages were implemented:

| Stage | Result |
| --- | --- |
| Interface boundary | `6b142c2`: shared mechanisms, business policy, lifecycle, and lock protocol conventions |
| Component extraction | `d6c6e43`: standalone zsh-kit 0.1.0, application adapters, automatic Bootstrap generation, Formula installs it with the package |
| Distribution and contracts | `abcf74c`: standalone directory contract tests, offline vendor, source and per-file digests, refusal to overwrite local modifications |
| Project template | `3bb2b75`: centralized metadata, generator, CLI, tests, and CI; verified renaming and paths with spaces |
| Standalone acceptance | File-organizer example, failure recovery, and temporary compatibility patch upgrade drill; see the commit containing this document |

Full validation per the [development guide](../guides/development.en.md): Bootstrap generation consistency, syntax/lint of 113 Shell files, 13 CLI smoke checks, all 15 guards, and 5 sandbox E2E suites passed. New guards are wired into CI and the release gate.

The standalone acceptance copies the whole example outside the repository and runs it with only the system PATH. The example accesses only its own metadata, business modules, and vendored package. It covers preview without writes, repeated organization of the same directory, name conflicts preserving both files, re-running after a partial move failure, refusing symlink targets, and bounded run logs.

The upgrade drill creates a **temporary simulated 0.1.1 patch** from the official 0.1.0 source package, adding only one public function for testing. The consumer's own diff/sync tool upgrades it, metadata is updated, and the component contract and business tests run in a new process; business source digests stay identical; it still passes after the simulated patch source is deleted. 0.1.1 is not released; the real package version remains 0.1.0.

The release compatibility check found that the old `v0.5.0` tag has no `packages/`, so the Formula installs that directory only when the source package contains it, supporting both old stable archives and new HEAD. Ruby syntax, version consistency, and release flow guards were re-checked; no real Homebrew install was run this round.

Boundaries: macOS 14 and Intel were not verified on hardware; no component was released, no commit was pushed, and no external repository was split out. Real Homebrew installation, USB, and system configuration operations still require recoverable test environments and cannot be replaced by command-stub acceptance. Template generation and all new business tests operate only in temporary directories.
