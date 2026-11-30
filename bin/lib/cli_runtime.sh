#!/bin/zsh
# filepath: bin/lib/cli_runtime.sh

# Shared CLI runtime stays intentionally small:
# - script runners
# - forwarded-arg loaders
# - reusable dispatch skeletons
# - generic CLI error/help helpers

# 需要吞掉后续值的选项；与 validators 中的带值选项保持一致。
# 新增带值选项时只改这一处，has_help_flag 不再维护第二份列表。
typeset -ga CLI_VALUE_OPTIONS=(
  -d --domain -t --type --notes-file --target --title --repo --volume
  --installer-path --version --modules
)
run_zsh_script() {
  local relative_path="$1"
  shift
  # 目录由执行入口按需创建；帮助和预览无需写入运行目录。
  /bin/zsh "$REPO_ROOT/$relative_path" "$@"
}

load_forwarded_args() {
  local target_name="$1"
  local builder_func="$2"
  shift 2

  local -a collected_args=()
  local arg
  while IFS= read -r arg; do
    collected_args+=("$arg")
  done < <("$builder_func" "$@")

  # 用 set -A 按名字写回调用方数组，避免 eval 重新解析参数。
  set -A "$target_name" "${collected_args[@]}"
}

run_maintain_installer_action() {
  local action="$1"
  shift
  run_zsh_script "maintain/macos_sys_usb_maker.sh" "$action" "$@"
}

# Use this only for the stable shape:
# help check -> validator -> action runner
dispatch_validated_action() {
  local help_checker="$1"
  local help_func="$2"
  local validator_func="$3"
  local runner_func="$4"
  local action="$5"
  shift 5

  "$help_checker" "$@" && {
    "$help_func"
    return 0
  }

  "$validator_func" "$@" || return 1
  "$runner_func" "$action" "$@"
}

usage_error() {
  local message="$1"
  local help_func="$2"

  error "参数错误: $message"
  echo
  "$help_func"
  return 1
}

command_error() {
  local message="$1"
  local help_func="$2"

  error "$message"
  echo
  "$help_func"
  return 1
}

is_help_arg() {
  case "$1" in
    help|-h|--help) return 0 ;;
    *) return 1 ;;
  esac
}

has_help_flag() {
  # 参数值中的 help/--help 仍是普通值，例如 --title help。
  while (( $# > 0 )); do
    case "$1" in
      --) return 1 ;;
      *)
        if (( ${CLI_VALUE_OPTIONS[(Ie)$1]} )); then
          (( $# >= 2 )) || return 1
          shift 2
          continue
        fi
        is_help_arg "$1" && return 0
        shift
        ;;
    esac
  done
  return 1
}

reject_extra_args() {
  local help_func="$1"
  shift

  [[ $# -eq 0 ]] && return 0
  usage_error "该命令不接受额外参数: $*" "$help_func"
}
