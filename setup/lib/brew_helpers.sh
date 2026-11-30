#!/bin/zsh
# Homebrew 安装辅助函数库
# 提供批量安装、重试、失败收集与日志汇总能力，便于在各脚本中复用。

# ===== 日志函数兜底（由 lib/utils.sh 统一提供）=====
source "${${(%):-%x}:A:h}/../../lib/utils.sh"

# ===== 全局状态 =====
: "${BH_DEFAULT_RETRIES:=2}"
BH_INSTALLED_ITEMS=()
BH_SKIPPED_ITEMS=()
BH_FAILED_ITEMS=()
BH_DRY_RUN_ITEMS=()

bh_reset_summary() {
  BH_INSTALLED_ITEMS=()
  BH_SKIPPED_ITEMS=()
  BH_FAILED_ITEMS=()
  BH_DRY_RUN_ITEMS=()
}

bh_require_commands() {
  local missing=()
  local cmd
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
  done
  if [[ ${#missing[@]} -gt 0 ]]; then
    log_error "缺少命令: ${missing[*]}"
    return 1
  fi
  return 0
}

bh__is_installed() {
  local type="$1"
  local item="$2"
  if [[ "$type" = "cask" ]]; then
    brew list --cask "$item" &>/dev/null
  else
    brew list "$item" &>/dev/null
  fi
}

bh__install_command() {
  local mode="$1"   # install / reinstall
  local type="$2"   # formula / cask
  shift 2
  local args=()
  if [[ "$mode" = "reinstall" ]]; then
    args=(brew reinstall)
  else
    args=(brew install)
  fi
  [[ "$type" = "cask" ]] && args+=(--cask)
  args+=("$@")
  "${args[@]}"
}

# 按是否已安装把安装项分为待安装/已存在两组。
# 结果通过 set -A 写回调用方命名的数组（zsh 的 typeset -n 在部分 5.9 构建不可用）。
bh__partition_items() {
  local type="$1" force="$2" label="$3" to_name="$4" already_name="$5"
  shift 5
  local item
  local -a to=() already=()
  for item in "$@"; do
    if [[ "$force" != "true" ]] && bh__is_installed "$type" "$item"; then
      already+=("$item")
      BH_SKIPPED_ITEMS+=("$item")
      log_debug "$label: $item 已安装，跳过"
    else
      to+=("$item")
    fi
  done
  set -A "$to_name" "${to[@]}"
  set -A "$already_name" "${already[@]}"
}

# 批量安装失败后逐项重试；失败项通过 set -A 写回调用方命名的数组。
bh__install_individually() {
  local mode="$1" type="$2" retries="$3" label="$4" failed_name="$5"
  shift 5
  local item attempt ret ok
  local -a failed_items=()
  for item in "$@"; do
    if [[ "$mode" != "reinstall" ]] && bh__is_installed "$type" "$item"; then
      BH_SKIPPED_ITEMS+=("$item")
      continue
    fi
    ok=false
    for (( attempt = 1; attempt <= retries; attempt++ )); do
      ret=0
      bh__install_command "$mode" "$type" "$item" || ret=$?
      (( ret == 0 )) && { ok=true; break; }
      warning "$label：$item 第 $attempt/$retries 次安装失败 (状态码 $ret)"
      sleep 2
    done
    if [[ "$ok" == "true" ]]; then
      BH_INSTALLED_ITEMS+=("$item")
    else
      failed_items+=("$item")
      BH_FAILED_ITEMS+=("$item")
    fi
  done
  set -A "$failed_name" "${failed_items[@]}"
}

bh_install_packages() {
  local type="formula"
  local dry_run="${BH_DRY_RUN:-false}"
  local force="false"
  local retries="$BH_DEFAULT_RETRIES"
  local label="Homebrew 包"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --formulae|--formula|--formulas) type="formula"; shift ;;
      --cask|--casks) type="cask"; shift ;;
      --dry-run) dry_run="true"; shift ;;
      --force) force="true"; shift ;;
      --retries) retries="${2:-1}"; shift 2 ;;
      --label) label="${2:-Homebrew 包}"; shift 2 ;;
      --) shift; break ;;
      -h|--help)
        echo "用法: bh_install_packages [--cask] [--dry-run] [--force] [--retries N] [--label 名称] item1 item2 ..."
        return 0
        ;;
      *) break ;;
    esac
  done

  local items=("$@")
  [[ ${#items[@]} -gt 0 ]] || { log_info "$label：未提供安装项"; return 0; }

  command -v brew >/dev/null 2>&1 || {
    log_error "brew 未安装，无法执行 $label";
    return 1
  }

  [[ "$retries" =~ ^[0-9]+$ ]] || retries=1
  (( retries < 1 )) && retries=1

  local to_install=()
  local already=()
  bh__partition_items "$type" "$force" "$label" to_install already "${items[@]}"

  if [[ ${#already[@]} -gt 0 ]]; then
    log_info "$label：已存在 ${#already[@]} 项 -> ${already[*]}"
  fi

  if [[ ${#to_install[@]} -eq 0 ]]; then
    success "$label：无需额外安装"
    return 0
  fi

  if [[ "$dry_run" = "true" ]]; then
    BH_DRY_RUN_ITEMS+=("${to_install[@]}")
    warning "$label：Dry run 模式，将安装 -> ${to_install[*]}"
    return 0
  fi

  local bulk_mode="install"
  [[ "$force" = "true" ]] && bulk_mode="reinstall"

  local command_status=0
  bh__install_command "$bulk_mode" "$type" "${to_install[@]}" || command_status=$?

  if [[ $command_status -eq 0 ]]; then
    BH_INSTALLED_ITEMS+=("${to_install[@]}")
    success "$label：批量处理成功（${#to_install[@]} 项）"
    return 0
  fi

  warning "$label：批量处理失败，开始逐项安装（重试 ${retries} 次）"
  local failed=()
  bh__install_individually "$bulk_mode" "$type" "$retries" "$label" failed "${to_install[@]}"

  if [[ ${#failed[@]} -gt 0 ]]; then
    log_error "$label：以下项目安装失败 -> ${failed[*]}"
    return 1
  fi

  success "$label：全部安装完成"
  return 0
}

bh_print_summary() {
  local title="${1:-Homebrew 安装报告}"
  print_header "$title"

  local installed="${BH_INSTALLED_ITEMS[*]:-}";
  local skipped="${BH_SKIPPED_ITEMS[*]:-}";
  local dryrun="${BH_DRY_RUN_ITEMS[*]:-}";
  local failed="${BH_FAILED_ITEMS[*]:-}"

  print_table_row "新安装" "${installed:-无}" 18
  print_table_row "已存在" "${skipped:-无}" 18
  if [[ -n "$dryrun" ]]; then
    print_table_row "Dry Run" "$dryrun" 18
  fi

  if [[ -n "$failed" ]]; then
    warning "安装失败 (${#BH_FAILED_ITEMS[@]}): $failed"
  else
    success "所有 Homebrew 包处理完毕"
  fi
}
