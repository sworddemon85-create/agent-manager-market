#!/usr/bin/env bash
# SessionStart hook: print a compact inventory of locally defined subagents.
# Runs at every session start; stdout is injected as context. Keep it short and
# fail-safe: any error must never block session start.
set -uo pipefail

extract_frontmatter_field() {
  local file="$1" key="$2"
  awk -v key="$key" '
    { sub(/\r$/, "") }
    NR == 1 {
      if ($0 == "---") { in_fm = 1; next }
      else { exit }
    }
    in_fm && ($0 == "---" || $0 == "...") { exit }
    in_fm && index($0, key ":") == 1 {
      val = substr($0, length(key) + 2)
      sub(/^[[:space:]]+/, "", val)
      sub(/[[:space:]]+$/, "", val)
      if ((substr(val, 1, 1) == "\"" && substr(val, length(val), 1) == "\"") ||
          (substr(val, 1, 1) == "\047" && substr(val, length(val), 1) == "\047")) {
        if (length(val) >= 2) {
          val = substr(val, 2, length(val) - 2)
        }
      }
      print val
      exit
    }
  ' "$file" 2>/dev/null || true
}

print_dir() {
  local dir="$1" scope="$2"
  [ -d "$dir" ] || return 0
  local f base name desc
  for f in "$dir"/*.md; do
    [ -e "$f" ] || continue
    base=$(basename "$f" .md)
    name=$(extract_frontmatter_field "$f" "name")
    desc=$(extract_frontmatter_field "$f" "description")
    [ -n "$name" ] || name="$base"
    if [ "${#desc}" -gt 60 ]; then
      desc="${desc:0:60}…"
    fi
    echo "- $name [$scope] ${desc:+— $desc}"
  done
}

echo "本地智能体定义(agent-manager 盘点):"
user_dir="${HOME:-}/.zcode/agents"
ws_dir="$PWD/.zcode/agents"

output=""
if [ -n "${HOME:-}" ]; then
  user_out=$(print_dir "$user_dir" "用户级")
  [ -n "$user_out" ] && output="$user_out"
fi

same_dir=0
if [ -n "${HOME:-}" ] && [ -d "$user_dir" ] && [ -d "$ws_dir" ]; then
  if [ "$(cd "$user_dir" 2>/dev/null && pwd -P)" = "$(cd "$ws_dir" 2>/dev/null && pwd -P)" ]; then
    same_dir=1
  fi
fi

if [ "$same_dir" -eq 0 ]; then
  ws_out=$(print_dir "$ws_dir" "工作区级")
  if [ -n "$ws_out" ]; then
    output="${output:+${output}$'\n'}${ws_out}"
  fi
fi

if [ -n "$output" ]; then
  printf '%s\n' "$output"
else
  echo "- (无本地定义文件,仅运行时内置智能体可用)"
fi
exit 0
