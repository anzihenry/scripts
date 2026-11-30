#!/bin/zsh
# filepath: tests/lib/guard.sh
# guard 共享断言与计数。
#
# 用法：在 `set -euo pipefail`（及可选 setopt）之后 source 本文件：
#   source "${0:A:h}/lib/guard.sh"
#
# 约定：
#   - 失败立即 exit 1，与既有 guard 的失败语义一致；
#   - PASS_COUNT 由本文件维护，guard 末尾可直接汇总；
#   - 本文件不创建临时目录、不假设仓库根路径，避免与用例的沙箱冲突。

PASS_COUNT=0

pass() {
  printf '[PASS] %s\n' "$1"
  PASS_COUNT=$((PASS_COUNT + 1))
}

fail() {
  printf '[FAIL] %s\n' "$1" >&2
  exit 1
}

skip() {
  printf '[SKIP] %s\n' "$1"
}

assert_eq() {
  local actual="$1" expected="$2" name="$3"
  [[ "$actual" == "$expected" ]] || {
    printf 'expected: %s\nactual:   %s\n' "$expected" "$actual" >&2
    fail "$name"
  }
  pass "$name"
}

assert_contains() {
  local haystack="$1" needle="$2" name="$3"
  [[ "$haystack" == *"$needle"* ]] || {
    printf 'missing substring: %s\noutput: %s\n' "$needle" "$haystack" >&2
    fail "$name"
  }
  pass "$name"
}

assert_not_contains() {
  local haystack="$1" needle="$2" name="$3"
  [[ "$haystack" != *"$needle"* ]] || {
    printf 'unexpected substring: %s\noutput: %s\n' "$needle" "$haystack" >&2
    fail "$name"
  }
  pass "$name"
}
