#!/bin/zsh
# filepath: tests/docs_guard.sh
# 文档护栏：相对链接、front matter、双语配对与索引可达性。
#
# 范围：docs/ 下全部 Markdown、根 README/CHANGELOG、AGENTS.md 与
# .github/instructions/。只读检查，不访问网络，可在 macOS 与 Linux 的 zsh 下运行。
# 仅校验链接目标文件存在，不校验 #anchor 是否有效。
set -euo pipefail
source "${0:A:h}/lib/guard.sh"
ROOT="${0:A:h:h}"
cd "$ROOT"

typeset -a PROBLEMS
problem() { PROBLEMS+=("$1") }

typeset -a DOCS GOVERNED
for doc in docs/**/*.md(N); do DOCS+=("$doc"); done
GOVERNED=("${DOCS[@]}" README.md README.en.md CHANGELOG.md CHANGELOG.en.md AGENTS.md)
for doc in .github/instructions/*.md(N); do GOVERNED+=("$doc"); done

front_matter() {
  awk 'NR == 1 && $0 != "---" { exit } NR == 1 { next } /^---[[:space:]]*$/ { exit } { print }' "$1"
}

front_value() {
  local fm="$1" key="$2"
  print -r -- "$fm" | awk -v k="$key" 'index($0, k ":") == 1 { sub("^" k ":[[:space:]]*", ""); print; exit }'
}

# 输出一行一个链接目标（跳过行内代码围栏）。
# 用 awk + grep + sed 解析 Markdown 链接，避免 zsh 模式对 ]( 的歧义。
link_targets() {
  local file="$1"
  awk '
    /^[[:space:]]*```/ || /^[[:space:]]*~~~/ { in_code = !in_code; next }
    !in_code { print }
  ' "$file" | grep -oE '\]\([^)]*\)' | sed 's/^](//; s/)$//' || true
}

check_links() {
  local file="$1" target resolved
  while IFS= read -r target; do
    case "$target" in
      ''|'#'*|'http://'*|'https://'*|'mailto:'*|*%*) continue ;;
    esac
    target="${target%%[[:space:]]*}"
    [[ "$target" == '<'*'>' ]] && target="${target[2,-2]}"
    target="${target%%#*}"
    [[ -n "$target" ]] || continue
    resolved="${file:h}/${target}"
    resolved="${resolved:A}"
    [[ -e "$resolved" ]] || problem "$file: 链接目标不存在: $target"
  done < <(link_targets "$file")
}

# 1. 相对链接存在。
for doc in "${GOVERNED[@]}"; do
  [[ -f "$doc" ]] || { problem "$doc: 文档缺失"; continue }
  check_links "$doc"
done

# 2. front matter 四字段（仅正式文档，不含 agent 指令）。
for doc in "${DOCS[@]}" README.md README.en.md CHANGELOG.md CHANGELOG.en.md; do
  fm="$(front_matter "$doc")"
  if [[ -z "$fm" ]]; then
    problem "$doc: 缺少 front matter"
    continue
  fi
  for key in title status owner updated; do
    [[ -n "$(front_value "$fm" "$key")" ]] || problem "$doc: front matter 缺少 $key"
  done
done

# 3. 双语配对与 owner/status 一致。
for doc in "${DOCS[@]}"; do
  case "$doc" in
    *.en.md) [[ -f "${doc%.en.md}.md" ]] || problem "$doc: 缺少中文对应文件" ;;
    *) [[ -f "${doc%.md}.en.md" ]] || problem "$doc: 缺少英文对应文件" ;;
  esac
done
for doc in "${DOCS[@]}"; do
  [[ "$doc" == *.en.md ]] && continue
  pair="${doc%.md}.en.md"
  [[ -f "$pair" ]] || continue
  for key in owner status; do
    left="$(front_value "$(front_matter "$doc")" "$key")"
    right="$(front_value "$(front_matter "$pair")" "$key")"
    [[ "$left" == "$right" ]] || problem "$doc / $pair: $key 不一致（$left != $right）"
  done
done

# 4. 索引可达性：从 docs/README 与各级目录 README 出发 BFS。
typeset -A seen
typeset -a queue
add_root() {
  local path="${1:A}"
  [[ -f "$path" ]] || return 0
  [[ -n "${seen[$path]:-}" ]] && return 0
  seen[$path]=1
  queue+=("$path")
}
add_root docs/README.md
for doc in docs/**/README.md(N) docs/**/README.en.md(N); do add_root "$doc"; done
index=1
while (( index <= ${#queue} )); do
  current="${queue[index]}"
  index=$((index + 1))
  while IFS= read -r target; do
    case "$target" in
      ''|'#'*|'http://'*|'https://'*|'mailto:'*|*%*) continue ;;
    esac
    target="${target%%[[:space:]]*}"
    [[ "$target" == '<'*'>' ]] && target="${target[2,-2]}"
    target="${target%%#*}"
    [[ -n "$target" ]] || continue
    resolved="${current:h}/${target}"
    resolved="${resolved:A}"
    [[ "$resolved" == "$ROOT/docs/"*.md ]] || continue
    [[ -f "$resolved" ]] || continue
    [[ -n "${seen[$resolved]:-}" ]] && continue
    seen[$resolved]=1
    queue+=("$resolved")
  done < <(link_targets "$current")
done
for doc in "${DOCS[@]}"; do
  [[ -n "${seen[${doc:A}]:-}" ]] || problem "$doc: 未被索引链接（docs/README 或目录 README 不可达）"
done

if (( ${#PROBLEMS} > 0 )); then
  print -u2 -- "文档检查发现 ${#PROBLEMS} 个问题:"
  for issue in "${PROBLEMS[@]}"; do
    print -u2 -- " - $issue"
  done
  exit 1
fi
pass "docs: 相对链接、front matter、双语配对与索引可达性"
