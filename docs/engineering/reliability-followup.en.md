---
title: Boundary reliability and maintenance responsibility consolidation
status: current
owner: project-maintainers
updated: 2026-11-30
---

# Boundary reliability and maintenance responsibility consolidation

[中文](reliability-followup.md)

Goal: fix configuration-boundary behavior, move release capability out of the user CLI, and complete forced-interruption recovery and authentication verification.

Validate and commit independently by stage:

1. Configuration writes: pass INI and managed markers to awk as literal text; SSH candidate files live in the resolved target directory. Cover backslashes, Unicode, empty values, and cross-directory links.
2. Release: internal tools and workflows own version validation, install acceptance, and publication.
3. Homebrew: persistent transactions and safe recovery.
4. SSH: separate configuration from authentication results and state the host trust policy explicitly.
5. Acceptance: boundary coverage and real-platform evidence.
6. Modules: standardize import paths and failure contracts.

Risk: recovery must not overwrite later user edits; the release migration must update packaging, tests, and docs together. Real install and USB acceptance run only in recoverable, dedicated environments, and anything not executed is recorded explicitly.

Validation commands follow the [development guide](../guides/development.en.md). Results are appended here after each stage.

Stage 1 is complete; the full sandbox regression passed (report `/private/tmp/scripts-stage1b-20261029`). Component source fixes do not modify the frozen vendor directly; consumers receive new versions through explicit upgrades.

Stage 2 is complete; release capability moved to `tools/release/`, and the public CLI/package no longer contains release modules. Missing or inconsistent versions reject acceptance; the workflow states the tag, source identity, Formula URL, and actual installed version, and only then proceeds to the publish job. The full sandbox regression passed (`/private/tmp/scripts-stage2b-20261029`); no remote release or real install was triggered.

Stage 3: Homebrew backups gain active/rolled-back/committed states, scope, original digests, and per-step checkpoints. On the next start, all targets, backup integrity, and current content are verified before an interrupted transaction is restored; a successful commit deletes the backup, while a failed recovery keeps it. If a KILL lands between a write and a checkpoint, file ownership cannot be proven, so automatic overwrite is conservatively refused; the operator is asked to verify the backup and mark the state rolled-back after manual recovery. No durability guarantee is made for filesystem caches on power loss; process-signal tests are not treated as real power-loss acceptance.

The stage 3 full sandbox regression passed: `/private/tmp/scripts-stage3-20261029`, including the new SIGKILL recovery tests and the existing real temporary Git configuration rollback tests.

Stage 4: SSH reports local configuration completion and remote authentication separately; a normal session exit 0 and the standard GitHub/GitLab success responses with exit 1 count as confirmed. Other failures keep the original code, and 255 is never masked by success messaging. BatchMode and StrictHostKeyChecking=yes prevent implicit password prompts and automatic trust; the first connection requires the user to verify the fingerprint through a trusted channel and confirm manually. Failed key upload or authentication keeps the local configuration and can be retried.

The stage 4 full sandbox regression passed: `/private/tmp/scripts-stage4-20261029`. Authentication responses and arguments were verified through command stubs; no real Git service was contacted and no user known_hosts was modified.

Stage 5 is locally complete: new tests cover configuration path/permission/syntax failures and an install layout without release tooling; the full sandbox regression and YAML syntax checks for the three workflows passed. Report `/private/tmp/scripts-stage5-20261029`; persistent evidence is in [platform records](platform-validation.en.md). macOS 14, Intel, real Homebrew installation, and USB boot acceptance still need dedicated environments; they do not block further module consolidation, but those environments are not claimed as passing.

Stage 6: remove the pure forwarding layers in setup/config_writer and maintain/command_runtime, with applications loading the root lib adapters directly; three shared business modules now locate dependencies from their own paths. The public package gains failure-state, retry, and cleanup contracts, and the configuration-fidelity fix is recorded as 0.2.1 (unreleased). Business transactions and authentication policy are not moved into the public package. Component sources are committed first, then the example syncs from that clean commit and commits separately, preserving a traceable vendor manifest.

The stage 6 source full sandbox regression passed: `/private/tmp/scripts-stage6-20261029`.

The example is synced to zsh-kit 0.2.1 from source `3b3f0939478b0b6330a74eacbc8dd652154c1975`, `source_dirty=false`. Vendor digests, standalone example tests, and the compatibility upgrade drill passed. The frozen 0.1.0 test baseline is retained; no tag, push, or public release was created.

| Stage | Commit |
| --- | --- |
| 1 Configuration fidelity and SSH links | `1e3cf88` |
| 2 Release responsibility migration | `3d61e88` |
| 3 Homebrew recovery | `98a693f` |
| 4 SSH authentication and trust | `8a41d88` |
| 5 Local boundary acceptance | `1a06133` |
| 6 Module consolidation and component contracts | `3b3f093` |
| 6 Example pinned-snapshot upgrade | The commit containing this record |

The final local full regression covered 131 Shell files syntax/lint, 13 smoke checks, 22 guards, and 5 E2E suites. After the last example sync, vendor validation, example tests, and the compatibility upgrade drill were run separately. macOS 14, Intel, and real install/USB acceptance remain incomplete.
