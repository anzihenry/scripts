#!/bin/zsh
# filepath: tests/e2e/run_all.sh
# E2E 汇总运行器：顺序执行 tests/e2e/ 下所有用例，聚合结果。
# 任一个用例失败时整体返回非零，便于接入 CI 与发布门禁。
set -euo pipefail
zmodload zsh/datetime 2>/dev/null || true

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

CASES=(
  release_verify
  release_publish
  maintain_brew
  setup_brew_configure
  bootstrap_install
)

TOTAL_PASS=0
TOTAL_FAIL=0
typeset -a CASE_NAMES=() CASE_SECONDS=()

cd "$REPO_ROOT"

for case in "${CASES[@]}"; do
  case_start="${EPOCHREALTIME:-$SECONDS}"
  printf '\n===== E2E: %s =====\n' "$case"
  if zsh "$SCRIPT_DIR/$case.sh"; then
    TOTAL_PASS=$((TOTAL_PASS + 1))
  else
    TOTAL_FAIL=$((TOTAL_FAIL + 1))
  fi
  case_now="${EPOCHREALTIME:-$SECONDS}"
  case_elapsed=$(( case_now - case_start ))
  CASE_NAMES+=("$case")
  CASE_SECONDS+=("$case_elapsed")
  printf '===== E2E: %s 完成（%.2fs）=====\n' "$case" "$case_elapsed"
done

printf '\n===== E2E 耗时 =====\n'
for (( index = 1; index <= ${#CASE_NAMES[@]}; index++ )); do
  printf '%-24s %8.2fs\n' "${CASE_NAMES[index]}" "${CASE_SECONDS[index]}"
done

printf '\n===== E2E 汇总: 通过 %d, 失败 %d =====\n' "$TOTAL_PASS" "$TOTAL_FAIL"
[[ "$TOTAL_FAIL" -eq 0 ]]
