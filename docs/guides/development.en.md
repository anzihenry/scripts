---
title: Development and validation
status: current
owner: project-maintainers
updated: 2026-11-30
---

# Development and validation

[中文](development.md)

Translation of the Chinese primary version. Commands and historical log excerpts retain their original language where applicable.

Requires macOS 14+ and its system Zsh; no ShellCheck/shfmt installation is needed. Run all commands from the repository root.

Repository scripts, tests, and stubs use `#!/bin/zsh`. ShellCheck/shfmt do not support Zsh, so lint checks interpreter policy and syntax; guards and E2E cover runtime semantics. `lint --fix` remains a compatibility alias that reports it does not format Zsh. Downloaded upstream Homebrew installers still run with `/bin/bash`.

## Run validation

This guide is the single maintained source for test commands; other documents link here. The Chinese version is authoritative and this English version mirrors it.

Full validation runs through one entry point (CI and the release gate call the same script):

```bash
zsh tests/run_all.sh --report "/tmp/macos-scripts-validation-$(date +%Y%m%d-%H%M%S)"
```

The report directory must not exist. The runner executes environment checks, Bootstrap sync, lint, smoke, every auto-discovered guard, and E2E, keeping per-suite logs, environment identity, and exit codes. It stops at the first failure by default; `--keep-going` continues and summarises all results, and `--jobs 4` runs isolated guards in parallel (CI and the release gate use `--keep-going`). `--list` prints the checks without running them. `TEST_EXPECT_OS_MAJOR=14` and `TEST_EXPECT_ARCH=arm64` verify a specific machine identity; see [platform validation](../engineering/platform-validation.en.md) for the version/architecture matrix and real-install acceptance.

For targeted debugging, run single checks in this order:

```bash
zsh lint/sync_bootstrap.sh --check # Bootstrap embedded code consistency
./lint/lint_shell.sh             # ① Check: Zsh shebang and syntax (syntax_guard.sh is a compatibility alias)
zsh tests/docs_guard.sh          # ② Docs: relative links, metadata, bilingual pairing, index reachability
./tests/smoke_cli.sh             # ③ CLI: key success/failure paths
zsh tests/e2e/run_all.sh         # ④ Process-level: sandbox + stub E2E (5 cases)
```

Smoke and E2E tests override `MACOS_SCRIPTS_LOG_DIR` and `MACOS_SCRIPTS_CONFIG_DIR` with temporary directories to isolate user files.

Function guards, matching the CI guard step:

```bash
zsh tests/docs_guard.sh              # Relative links, front matter, bilingual pairing, index reachability
zsh tests/bootstrap_guard.sh          # Bootstrap entry points: root guard, architecture, run lock/concurrency/interrupt, PTY confirmation, CLT, Homebrew mirror/dry-run
zsh tests/cli_dispatch_guard.sh       # CLI dispatch routing
zsh tests/cli_validators_guard.sh     # CLI argument validation
zsh tests/version_consistency_guard.sh # VERSION consistency across fallbacks and Formula references
zsh tests/regression_guard.sh         # Fixed-defect regressions: logs, stale locks, release state
zsh tests/zsh_migration_guard.sh      # Zsh migration: interaction, arrays, install helpers, process isolation
zsh tests/macos_installer_flow_guard.sh # macOS installer flow
zsh tests/release_publish_guard.sh    # Release publish flow
zsh tests/setup_runtime_guard.sh      # Setup orchestration
zsh tests/maintain_runtime_guard.sh   # Homebrew maintenance flow
zsh tests/idempotence_guard.sh        # Repeat runs, failure recovery, resource reuse, installer state
zsh tests/reuse_acceptance_guard.sh   # Standalone file-organizer example, recovery, compatibility upgrade
zsh tests/package_release_guard.sh    # Clean source, offline artifact, manifest header, overwrite refusal
zsh tests/api_surface_guard.sh        # Public API list, private-call boundaries, old/new consumer behavior
zsh tests/platform_guard.sh           # Runner identity checks (simulated identity, not real coverage)
zsh tests/artifact_tools_guard.sh     # Distribution/generation concurrency, real paths, interruption and recovery
zsh tests/template_guard.sh           # Renamed generation, paths with spaces, offline run, overwrite refusal
zsh tests/zsh_kit_guard.sh            # Standalone package contract, offline distribution, digests, tamper protection
zsh tests/reliability_guard.sh        # Multi-process config, rollback exclusion, signals, error propagation, preview consistency
zsh tests/homebrew_recovery_guard.sh  # SIGKILL recovery, later edits, corrupt backups, unrecorded writes
zsh tests/ssh_runtime_guard.sh        # Forge responses, raw exit codes, strict host trust policy
zsh tests/config_boundary_guard.sh    # Content/permission/link boundaries; install layout independent of release tooling
```

Guards are auto-discovered by `tests/run_all.sh` (`tests/*_guard.sh`), so adding one does not require editing the entry point; `syntax_guard.sh` is a lint alias and is not run twice.

Query regressions cover CLI and standalone help, CLI versions, piped bootstrap help, fresh directories, unusable paths, and existing logs and locks. Command stubs verify that queries do not check the system or network, create directories, rotate logs, or modify locks.

Bootstrap root tests fix the effective-UID condition only in a temporary script copy; they do not run sudo or change the real UID. They verify early rejection without writes and help access for root.

Invoke the listed guards with `zsh tests/<name>.sh`, as documented. Zsh-specific guards fail when invoked with Bash.

### Process-level E2E with sandboxes and command stubs

`tests/e2e/` redirects HOME, configuration, and logs into temporary sandboxes. Stubs in `tests/e2e/shims/` intercept brew, gh, git, curl, and other external commands. The actual scripts run end to end; assertions inspect produced files, call sequences, and exit codes.

```bash
zsh tests/e2e/run_all.sh
```

Coverage:

- `release verify/publish`: version consistency and gh create/update/verify-only branches and arguments.
- `maintain brew`: brew call order and Cask failure logs.
- `setup brew configure`: dry-run, real temporary Git configuration, repeated execution, staged failure/interruption rollback, backups, and locking.
- `bootstrap/install.sh`: tap/install calls and log writes.

E2E scripts use Zsh. The `.github/workflows/release.yml` gate runs for `v*` tags and includes actual Formula installation on macOS.

## Contributing

Report issues or suggest improvements through Issues or Pull Requests. Before committing, follow the [code of conduct](../../.github/CODE_OF_CONDUCT.md) (Chinese) and run the [validation suite](#run-validation). For long operations, include `log_time_start/_end` logs or screenshots where useful.

## Shared code and compatibility validation

After changing logging, resource locks, macOS requirements, or `first_line`, regenerate standalone bootstrap code with `zsh lint/sync_bootstrap.sh`, then run the checklist above. CI and release gates enforce `--check`.

CI records OS, architecture, and system Zsh versions. Repository variable `MACOS_TEST_RUNNERS` accepts a JSON array of available runner labels, defaulting to `["macos-latest"]`. Configure available Intel/Apple Silicon runners to run the same suite on each; use labels supported by your actual GitHub or self-hosted infrastructure.

Before release, record the commit and results for macOS 14 arm64, macOS 14 x86_64, and a newer supported macOS. Run this full checklist on each and mark unavailable combinations unverified. Stubbed tests do not prove real Homebrew installation, image mounting, or USB creation; validate those separately on recoverable test machines/media.

Reusable package contracts and offline vendoring are covered by `zsh tests/zsh_kit_guard.sh`. This copies the package outside the repository before testing, including repeated loading, errors, atomic writes, cross-project locks, log capture and tamper detection.

Run `zsh tests/template_guard.sh` to generate a renamed project in a path containing spaces and verify standalone operation, metadata escaping and overwrite protection.

Run `zsh tests/reuse_acceptance_guard.sh` for the independent file organizer example and synthetic compatible patch upgrade. It checks dry-run, repeated execution, conflicts, failure recovery, symlink protection and unchanged business code; all writes remain in temporary directories.

Run `zsh tests/artifact_tools_guard.sh` for canonical-path overlap, concurrent sync, TERM/KILL recovery, backup retention and generator retry.

Full regression: `zsh tests/run_all.sh --report NEW_DIRECTORY`. CI and release gates use this same ordered runner. Reports retain environment identity, source revision/dirty state, exit codes and per-suite logs. Optional `TEST_EXPECT_OS_MAJOR`/`TEST_EXPECT_ARCH` enforce runner expectations. `platform-validation.yml` accepts configured runners through `MACOS_COMPAT_MATRIX`; unavailable platforms remain unverified. See [platform evidence policy](../engineering/platform-validation.md).

Additional boundary guards are `homebrew_recovery_guard.sh` (SIGKILL recovery and conflicts), `ssh_runtime_guard.sh` (authentication responses and host trust), and `config_boundary_guard.sh` (links, permissions, failed validation and an installation layout without release tooling). Release E2E invokes the repository-only `tools/release/release.sh`; the public CLI no longer exposes release commands.

`zsh tests/api_surface_guard.sh` checks private API boundaries and compares unchanged consumer behavior against old and new components. Independent package contracts verify API.txt and opt-in separated stdout/stderr capture.

`zsh tests/package_release_guard.sh` covers clean tracked sources, reproducible manifests, metadata tampering, ignored payload files and overwrite rejection. Validate exported directories with `zsh /path/to/artifact/tests/contract.sh` and `zsh tools/vendor_zsh_kit.sh --check /path/to/artifact`. See [component delivery](releasing-zsh-kit.md).
