#!/bin/zsh
# filepath: tests/run_all.sh
# Safe full regression runner. Actual installation/USB tests are separate.
set -euo pipefail
ROOT="${0:A:h:h}"
KEEP_GOING=false
JOBS=1
LIST_ONLY=false
REPORT=""
FAILURES=0

usage() {
  cat <<'EOF'
用法: zsh tests/run_all.sh --report NEW_DIRECTORY [选项]

选项:
  --report DIR   报告目录（必须不存在），保存逐项日志、环境与退出码
  --keep-going   单项失败后继续执行剩余检查，末尾汇总并返回非零
  --jobs N       并行执行 guard 的并发数（默认 1）
  --list         仅列出将执行的检查
  -h, --help     显示帮助
EOF
}

while (( $# > 0 )); do
  case "$1" in
    --report) (( $# >= 2 )) || { usage >&2; exit 2 }; REPORT="$2"; shift 2 ;;
    --keep-going) KEEP_GOING=true; shift ;;
    --jobs) (( $# >= 2 )) || { usage >&2; exit 2 }; JOBS="$2"; shift 2 ;;
    --list) LIST_ONLY=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) print -u2 -- "未知参数: $1"; usage >&2; exit 2 ;;
  esac
done
[[ "$JOBS" == <-> ]] && (( 10#$JOBS >= 1 )) || { print -u2 -- '--jobs 必须是正整数'; exit 2 }

cd "$ROOT"
typeset -a guard_suites
for guard_file in tests/*_guard.sh(N); do
  guard_suites+=("${guard_file:t:r}")
done
# syntax_guard.sh 只是 lint/lint_shell.sh 的兼容别名；lint 步骤已覆盖，避免重复执行。
guard_suites=(${guard_suites:#syntax_guard})

if [[ "$LIST_ONLY" == true ]]; then
  print -l -- platform bootstrap-sync lint smoke "${guard_suites[@]}" e2e
  exit 0
fi
[[ -n "$REPORT" ]] || { usage >&2; exit 2 }
report="${REPORT:A}"
[[ ! -e "$report" && ! -L "$report" ]] || { print -u2 -- '报告目录已存在，拒绝覆盖'; exit 2 }
mkdir -p "${report:h}"
mkdir "$report"
{
  print -r -- "utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  print -r -- "commit=$(git rev-parse HEAD)"
  print -r -- "dirty=$(git status --porcelain | wc -l | tr -d ' ')"
  print -r -- "jobs=$JOBS"
  print -- 'scope=sandbox-regression; no real install/USB verification'
} > "$report/environment.txt"

finish() {
  local code=$?
  print -r -- "exit_code=$code" >> "$report/summary.txt"
  print -- "验证报告: $report"
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

record() { print -r -- "$1=$2" >> "$report/summary.txt" }

run_check() {
  local label="$1" code=0
  shift
  print -- "运行: $label"
  "$@" > "$report/$label.log" 2>&1 || code=$?
  record "$label" "$code"
  if (( code != 0 )); then
    tail -40 "$report/$label.log"
    FAILURES=$((FAILURES + 1))
    if [[ "$KEEP_GOING" != true ]]; then exit "$code"; fi
  fi
  return 0
}

# 并行批次：每个 guard 写独立日志与退出码文件，批次结束后按标签顺序汇总。
run_guard_batch() {
  local -a batch=("$@") pids=()
  local label pid code
  print -- "并行执行: ${batch[*]}"
  for label in "${batch[@]}"; do
    (
      set +e
      /bin/zsh "tests/$label.sh" > "$report/$label.log" 2>&1
      print -r -- "$?" > "$report/.rc-$label"
    ) &
    pids+=($!)
  done
  for pid in "${pids[@]}"; do wait "$pid" || true; done
  for label in "${batch[@]}"; do
    code=1
    [[ -f "$report/.rc-$label" ]] && code="$(<"$report/.rc-$label")"
    rm -f "$report/.rc-$label"
    record "$label" "$code"
    if (( code == 0 )); then
      print -- "通过: $label"
    else
      print -u2 -- "[FAIL] $label (exit $code)"
      tail -40 "$report/$label.log" >&2
      FAILURES=$((FAILURES + 1))
    fi
  done
  if (( FAILURES > 0 )) && [[ "$KEEP_GOING" != true ]]; then
    exit 1
  fi
  return 0
}

run_guards() {
  local label
  if (( 10#$JOBS <= 1 )); then
    for label in "${guard_suites[@]}"; do
      run_check "$label" /bin/zsh "tests/$label.sh"
    done
    return 0
  fi
  local -a batch=()
  for label in "${guard_suites[@]}"; do
    batch+=("$label")
    (( ${#batch} == JOBS )) || continue
    run_guard_batch "${batch[@]}"
    batch=()
  done
  (( ${#batch} == 0 )) || run_guard_batch "${batch[@]}"
}

run_check platform /bin/zsh tools/platform_identity.sh
cat "$report/platform.log" >> "$report/environment.txt"
run_check bootstrap-sync /bin/zsh lint/sync_bootstrap.sh --check
run_check lint ./lint/lint_shell.sh
run_check smoke ./tests/smoke_cli.sh
run_guards
run_check e2e /bin/zsh tests/e2e/run_all.sh

if (( FAILURES > 0 )); then
  print -u2 -- "回归失败: $FAILURES 项检查未通过（详见 $report）"
  exit 1
fi
print '全部沙箱回归通过'
