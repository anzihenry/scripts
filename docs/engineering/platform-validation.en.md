---
title: Platform validation and install acceptance
status: current
owner: project-maintainers
updated: 2026-11-30
---

# Platform validation and install acceptance

[中文](platform-validation.md)

Platform target: macOS 14+, arm64 and x86_64, system `/bin/zsh`. Targets and verification results are recorded separately.

2026-10-29 boundary reliability validation: [environment and per-suite results](evidence/reliability-followup-platform.txt). The local macOS 27.0.1 / arm64 machine passed the full sandbox regression; the record includes uncommitted test changes from stage 5 and represents that working-tree snapshot. New tests cover configuration boundaries, Homebrew SIGKILL recovery, SSH authentication, and install layout. No real install, remote authentication, USB operation, or other OS/architecture test was executed.

| Environment | Sandbox regression | Real install/system operation |
| --- | --- | --- |
| Current local macOS 27.0.1 / arm64 / Zsh 5.9 | Passed, [environment and per-suite exit codes](evidence/hardening-platform.txt) | Not executed |
| macOS 14 / arm64 | Pending available test machine or runner | Unverified |
| macOS 14 / x86_64 | Pending available test machine or runner | Unverified |
| Newer macOS / x86_64 | Pending available test machine or runner | Unverified |

The unified entry point and commands are in the [development guide](../guides/development.en.md). The report contains UTC time, Git HEAD, the number of uncommitted entries, actual OS/build/architecture/Zsh, per-suite exit codes, and logs. The report directory must be new; failures and interruptions still write the summary. A record with uncommitted changes only represents that working-tree snapshot and cannot claim a clean validation of the corresponding HEAD.

CI keeps the existing `MACOS_TEST_RUNNERS` configuration. The new manual workflow `platform-validation.yml` uses `MACOS_COMPAT_MATRIX` (an array of objects); each item has a unique `name`, an actually available `runner`, the expected `os_major`, and `arch`. A runner may be an array of configured self-hosted labels. When expectations are set, the actual system is checked; a label/system mismatch fails, so a newer runner cannot be passed off as macOS 14. Without configuration, only the default current runner is tested and its real identity is recorded, not counted as minimum-version coverage.

Example matrix entry (replace with actually configured labels):

```json
[{"name":"minimum-arm64","runner":["self-hosted","YOUR_MACOS14_ARM64_LABEL"],"os_major":"14","arch":"arm64"}]
```

The workflow stores successful and failed reports as artifacts. This round does not trigger remote workflows or add/purchase runners; an existing configuration does not mean a passing run.

## Real-environment acceptance checklist

Real installs must run on recoverable test machines, and USB tests use dedicated test media. After the sandbox regression passes, create a separate acceptance record that contains at least:

- UTC time, operator, hardware architecture, OS version, Git commit or release tag, and whether the working tree is clean.
- How the test machine is recovered; initial Homebrew/CLI state; install source and version.
- Actual results and log locations for a fresh install, a repeated run on an existing install, fallback to a mirror after an official failure, and configuration-failure recovery.
- Version, help, and dry-run after Formula installation; uninstall/recovery results.
- For installer or USB tests: media identity, records of authorized erasure, creation and boot results; write "unverified" for anything not done.

This checklist does not automatically run sudo, installs, or disk operations. The real Formula step in the existing release workflow remains independent of sandbox reports, and command stubs cannot replace its results.
