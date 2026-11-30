#!/bin/zsh
# filepath: tests/setup_runtime_guard.sh

set -euo pipefail
source "${0:A:h}/lib/guard.sh"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

info() { printf 'INFO:%s\n' "$*"; }
warning() { printf 'WARN:%s\n' "$*"; }
success() { printf 'SUCCESS:%s\n' "$*"; }
print_header() { printf 'HEADER:%s\n' "$1"; }
log_time_start() { printf 'TIME_START:%s|%s\n' "$1" "$2"; }
log_time_end() { printf 'TIME_END:%s|%s|%s\n' "$1" "$2" "${3:-ok}"; }
prepare_log_file_path() { printf '%s' "/tmp/$1"; }
enable_log_capture() { :; }
bh_reset_summary() { :; }
bh_print_summary() { printf 'SUMMARY:%s\n' "$1"; }
bh_install_packages() { return 0; }

# shellcheck disable=SC1091
source "$REPO_ROOT/setup/lib/setup_runtime.sh"

test_initialize_setup_context_prefers_config_dir() {
  local temp_root
  temp_root="$(mktemp -d "${TMPDIR:-/tmp}/setup-runtime-guard.XXXXXX")"
  SCRIPT_DIR="$REPO_ROOT/setup"
  MACOS_SCRIPTS_CONFIG_DIR="$temp_root/config"

  initialize_setup_context

  assert_eq "$SETUP_LOG_FILE" "/tmp/macos-setup.log" "initialize setup context prepares log file"
  assert_eq "$DEFAULT_BREW_CONFIG_FILE" "$REPO_ROOT/setup/brew.conf.sh" "initialize setup context sets default brew config path"
  assert_eq "$BREW_CONFIG_FILE" "$temp_root/config/brew.conf.sh" "initialize setup context prefers config dir brew config"

  rm -rf "$temp_root"
}

test_run_setup_workflow_order() {
  local calls=()
  precheck() { calls+=("precheck"); }
  ensure_xcode_cli_installed() { calls+=("xcode"); }
  configure_homebrew() { calls+=("brew"); }
  run_language_environment_setup() { calls+=("languages"); }
  run_setup_completion_checks() { calls+=("completion"); }
  install_node() { calls+=("node"); }
  install_python() { calls+=("python"); }
  install_ruby() { calls+=("ruby"); }
  install_go() { calls+=("go"); }
  config_android_and_java() { calls+=("android"); }
  install_core_software() { calls+=("core"); }
  post_verification() { calls+=("verify"); }
  print_setup_completion() { calls+=("done"); }

  run_setup_workflow
  assert_eq "${calls[*]}" "precheck xcode brew languages core completion" "run setup workflow keeps expected execution order"
}

test_precheck_runs_expected_phases() {
  # 恢复真实实现，避免被前一个 workflow 顺序测试里的 stub 覆盖。
  # shellcheck disable=SC1091
  source "$REPO_ROOT/setup/lib/setup_runtime.sh"

  local calls=()
  print_header() { calls+=("header:$1"); }
  ensure_setup_brew_config_ready() { calls+=("config"); }
  verify_setup_platform_requirements() { calls+=("platform"); }
  verify_setup_network_access() { calls+=("network"); }
  verify_setup_brew_command_available() { calls+=("brew"); }
  success() { calls+=("success:$1"); }

  precheck
  assert_eq "${calls[*]}" "header:系统环境预检 platform config network brew success:系统环境预检通过" "precheck keeps expected phase order"
}

test_install_core_software_reports_failure() {
  # 恢复真实实现，避免被前一个 workflow 顺序测试里的 stub 覆盖。
  # shellcheck disable=SC1091
  source "$REPO_ROOT/setup/lib/setup_runtime.sh"

  local temp_root=""
  temp_root="$(mktemp -d "${TMPDIR:-/tmp}/setup-runtime-core.XXXXXX")"
  BREW_CONFIG_FILE="$temp_root/brew.conf.sh"
  cat > "$BREW_CONFIG_FILE" <<'EOF'
FORMULAE_DEV_TOOLS=(
  git
  node
)
CASKS_DEV_TOOLS=(
  iterm2
)
EOF

  local output=""
  local output_file=""
  output_file="$(mktemp "${TMPDIR:-/tmp}/setup-runtime-output.XXXXXX")"

  print_header() { printf 'HEADER:%s\n' "$1"; }
  bh_reset_summary() { :; }
  bh_print_summary() { printf 'SUMMARY:%s\n' "$1"; }
  bh_install_packages() {
    [[ "$1" == "--formulae" ]] && return 1
    return 0
  }

  local rc=0
  install_core_software > "$output_file" || rc=$?
  assert_eq "$rc" 1 "partial package failure returns nonzero"
  output="$(cat "$output_file")"
  rm -f "$output_file"
  rm -rf "$temp_root"
  assert_contains "$output" "HEADER:安装核心开发工具" "install core software prints header"
  assert_contains "$output" "SUMMARY:核心软件安装报告" "install core software prints summary"
  assert_contains "$output" "WARN:部分 Homebrew 包安装失败" "install core software warns on partial failure"
}

main() {
  cd "$REPO_ROOT"
  test_initialize_setup_context_prefers_config_dir
  test_run_setup_workflow_order
  test_precheck_runs_expected_phases
  test_install_core_software_reports_failure
  printf '\nSetup runtime guard passed: %d\n' "$PASS_COUNT"
}

main "$@"
