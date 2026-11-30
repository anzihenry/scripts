---
title: Shared component reliability hardening
status: current
owner: project-maintainers
updated: 2026-11-30
---

# Shared component reliability hardening

[中文](hardening.md)

Land independent commits in this order; continue only after each stage passes its validation:

1. Argument contracts: invalid arguments return 2; validate before any write or lock; executors preserve command exit codes.
2. Dispatch reliability: normalize real paths, exclude targets, re-check inside the lock, and recover from failures; a failed generation must not leave a pseudo-complete project.
3. Platform validation: one regression entry point plus environment evidence; minimum OS/architecture matrix; separate records for real installs.
4. Interface governance: public API list, private naming, output/loading contracts, and compatibility upgrade tests.
5. Release management: independent version, changelog, source manifest validation, and offline release acceptance.

Stage 1 adds `validation.sh` pure validators and `tests/arguments.sh`. Argument tests cover direct, conditional, and OR invocations; command/lock probes and empty-sandbox assertions verify that invalid input has no side effects. The frozen vendor keeps its original version for now and is upgraded explicitly through the sync tool later; modifying the snapshot directly is forbidden.

Validation commands still come only from the [development guide](../guides/development.en.md). Unavailable platform environments are recorded as unverified; CI configuration is not treated as a real-machine pass. This work does not run installers, sudo, or USB creation locally, and does not push or publish.

Stage 2: tools share trusted `tools/lib/artifact_runtime.sh`, take persistent fcntl locks on normalized targets, and keep a fixed transaction directory so the next sync can recover backups left by SIGKILL. The backup is retained when the target is abnormal. The generator finishes a candidate project on the same filesystem and publishes it with one rename; generated projects carry the tool helper modules. New fault-injection tests cover TERM, KILL, blocked recovery, path aliases, and concurrent waits.

Stage 3: a unified `tests/run_all.sh` produces non-overwritable environment/exit-code/log reports; CI and the release gate share it; a manual compatibility matrix can declare the expected OS and architecture. Only the local arm64 machine can be tested so far; macOS 14, Intel, and real installs remain explicitly unverified (see [platform validation](platform-validation.en.md)).

Stage 4: `API.txt` manages public functions; private implementations use `_sk_`; the application adapter only forwards public interfaces. A validated candidate-file commit interface is added; SSH takes the resource lock before reading configuration. Log retention keeps the merged compatibility mode by default, and the template explicitly enables separate to keep stdout/stderr apart. The frozen consumer runs against both the old snapshot and the new source, comparing actual configuration/exit codes; repeated loading, manifest drift, and separate channels are also verified.

Stage 5: static release checks and offline directory artifacts are added; clean, tracked component sources are required; API/changelog/version and the manifest header are validated; source changes, ignored untracked files, and existing artifacts are rejected. The real example is explicitly upgraded to 0.2.0 and the original 0.1.0 snapshot is kept as an immutable compatibility baseline. Nothing was pushed or published.

## Final acceptance

The full local regression passed: 126 Shell files syntax/lint, 13 smoke checks, 19 guards, and 5 E2E suites. The offline 0.2.0 directory artifact additionally passed independent contract and manifest checks. [Final environment and exit-code evidence](evidence/hardening-final.txt) records a working-tree snapshot that includes uncommitted changes from this stage and is not equivalent to a pure-HEAD test.

| Stage | Commit |
| --- | --- |
| Argument contracts | `415bb15` |
| Dispatch and recovery | `fac94e5` |
| Platform validation mechanism | `a5be77a` |
| API governance | `4656061` |
| Versions, artifacts, and example upgrade | The commit containing this document |

This round completed code, tooling, and locally executable validation. macOS 14, Intel, and real Homebrew/USB acceptance still require external environments; those items are explicitly unverified and are not replaced by sandbox results. Nothing was pushed, tagged, or publicly released.
