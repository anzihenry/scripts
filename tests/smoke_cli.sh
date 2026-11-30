#!/bin/zsh
# filepath: tests/smoke_cli.sh

set -euo pipefail
source "${0:A:h}/lib/guard.sh"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

TMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/macos-scripts-smoke.XXXXXX")"
trap 'rm -rf "$TMP_ROOT"' EXIT

export MACOS_SCRIPTS_LOG_DIR="$TMP_ROOT/logs"
export MACOS_SCRIPTS_CONFIG_DIR="$TMP_ROOT/config"

run_expect_success_contains() {
  local name="$1"
  local pattern="$2"
  shift 2
  local output

  if ! output="$("$@" 2>&1)"; then
    printf '%s\n' "$output" >&2
    fail "$name"
  fi

  if [[ "$output" != *"$pattern"* ]]; then
    printf '%s\n' "$output" >&2
    fail "$name"
  fi

  pass "$name"
}

run_expect_failure_contains() {
  local name="$1"
  local pattern="$2"
  shift 2
  local output

  set +e
  output="$("$@" 2>&1)"
  local command_status=$?
  set -e

  if [[ $command_status -eq 0 ]]; then
    printf '%s\n' "$output" >&2
    fail "$name"
  fi

  if [[ "$output" != *"$pattern"* ]]; then
    printf '%s\n' "$output" >&2
    fail "$name"
  fi

  pass "$name"
}

# --dry-run 仍会调用 brew outdated/list/info 校验 Cask；离线、缓存不可写
# 或元数据异常时会失败并让维护流程返回非零。检测到这种情况就跳过该用例，
# Cask 逻辑本身由 maintain_runtime_guard 的命令桩覆盖。
maintain_brew_dry_run_ready() {
  local output cask prefix
  prefix="$(brew --prefix 2>/dev/null)" || return 1
  [[ -n "$prefix" && -d "$prefix" ]] || return 1
  output="$(brew outdated --cask --greedy 2>/dev/null)" || return 1
  [[ -z "$output" ]] && return 0
  for cask in "${(@f)output}"; do
    cask="${cask%%[[:space:]]*}"
    cask="${(L)cask}"
    [[ -n "$cask" ]] || continue
    brew list --cask "$cask" >/dev/null 2>&1 || continue
    brew info --cask "$cask" >/dev/null 2>&1 || return 1
  done
  return 0
}

main() {
  cd "$REPO_ROOT"

  run_expect_success_contains \
    "CLI help" \
    "一级命令:" \
    zsh bin/macos-scripts --help

  run_expect_success_contains \
    "Lint help" \
    "用法:" \
    zsh bin/macos-scripts lint help

  run_expect_success_contains \
    "Help setup topic" \
    "macos-scripts setup github [参数]" \
    zsh bin/macos-scripts help setup

  run_expect_success_contains \
    "Help maintain installer topic" \
    "macos-scripts maintain installer download" \
    zsh bin/macos-scripts help maintain installer

  # maintain brew --dry-run 会真实执行脚本并校验 brew 存在；
  # 未安装 brew 或元数据不可用时跳过，避免最小回归依赖外部状态。
  if ! command -v brew > /dev/null 2>&1; then
    printf '[SKIP] Maintain brew dry-run（本机未安装 brew）\n'
  elif ! maintain_brew_dry_run_ready; then
    printf '[SKIP] Maintain brew dry-run（Homebrew 元数据或缓存不可用；Cask 逻辑由 maintain_runtime_guard 覆盖）\n'
  else
    run_expect_success_contains \
      "Maintain brew dry-run" \
      "Homebrew 维护完成" \
      zsh bin/macos-scripts maintain brew --dry-run
  fi

  run_expect_failure_contains \
    "Release verify missing tag" \
    "未知命令: release" \
    zsh bin/macos-scripts release verify

  run_expect_failure_contains \
    "Setup github rejects custom domain" \
    "setup github 固定使用 github.com" \
    zsh bin/macos-scripts setup github --domain example.com

  run_expect_failure_contains \
    "Setup shell rejects extra args" \
    "未知参数: unexpected" \
    zsh bin/macos-scripts setup shell unexpected

  run_expect_failure_contains \
    "Maintain brew rejects unsupported arg" \
    "maintain brew 不支持参数: --bogus" \
    zsh bin/macos-scripts maintain brew --bogus

  run_expect_failure_contains \
    "Release verify rejects unsupported arg" \
    "未知命令: release" \
    zsh bin/macos-scripts release verify v0.3.0 --bogus

  run_expect_failure_contains \
    "Removed job command is rejected" \
    "未知命令: job" \
    zsh bin/macos-scripts job list

  run_expect_failure_contains \
    "Removed job help topic is rejected" \
    "未知的帮助主题: job" \
    zsh bin/macos-scripts help job

  local help_output
  help_output="$(zsh bin/macos-scripts --help)"
  [[ "$help_output" != *launchd* && "$help_output" != *'macos-scripts job'* ]] || fail "CLI help advertises removed jobs"
  pass "CLI help omits removed scheduling feature"

  printf '\nSmoke tests passed: %d\n' "$PASS_COUNT"
}

main "$@"
