#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$ROOT_DIR/agent-manager/scripts/inventory.sh"

TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT

assert_contains() {
  local haystack="$1" needle="$2" msg="$3"
  if [[ "$haystack" != *"$needle"* ]]; then
    echo "FAIL: $msg" >&2
    echo "  Expected to contain: $needle" >&2
    echo "  Actual output:" >&2
    echo "$haystack" >&2
    exit 1
  fi
}

assert_not_contains() {
  local haystack="$1" needle="$2" msg="$3"
  if [[ "$haystack" == *"$needle"* ]]; then
    echo "FAIL: $msg" >&2
    echo "  Expected NOT to contain: $needle" >&2
    echo "  Actual output:" >&2
    echo "$haystack" >&2
    exit 1
  fi
}

# 1. Empty workspace with existing empty .zcode/agents directory should show fallback
H1="$TMP_ROOT/case1_home"
W1="$TMP_ROOT/case1_ws"
mkdir -p "$H1" "$W1/.zcode/agents"
out1="$(cd "$W1" && HOME="$H1" bash "$SCRIPT")"
assert_contains "$out1" "无本地定义文件" "empty .zcode/agents dir should trigger fallback"

# 2. Frontmatter-only parsing, CRLF, single quotes, and >60 char truncation
H2="$TMP_ROOT/case2_home"
W2="$TMP_ROOT/case2_ws"
mkdir -p "$H2/.zcode/agents" "$W2/.zcode/agents"
printf -- "---\r\nname: 'crlf-agent'\r\ndescription: \"A description that is definitely much longer than sixty characters in total length\"\r\n---\r\nname: body-fake-name\r\ndescription: body-fake-desc\r\n" > "$H2/.zcode/agents/crlf.md"
printf -- "No frontmatter here\nname: should-be-ignored\ndescription: should-also-be-ignored\n" > "$W2/.zcode/agents/plain-file.md"

out2="$(cd "$W2" && HOME="$H2" bash "$SCRIPT")"
assert_contains "$out2" "- crlf-agent [用户级] — A description that is definitely much longer than sixty char…" "CRLF, single quotes, and truncation"
assert_not_contains "$out2" "body-fake-name" "body lines must not override frontmatter"
assert_contains "$out2" "- plain-file [工作区级]" "file without frontmatter falls back to basename"
assert_not_contains "$out2" "should-be-ignored" "body lines without frontmatter must be ignored"
assert_not_contains "$out2" "无本地定义文件" "non-empty inventory must not print fallback"

# 3. HOME == PWD should not duplicate entries
H3="$TMP_ROOT/case3_same"
mkdir -p "$H3/.zcode/agents"
printf -- "---\nname: solo\ndescription: one\n---\n" > "$H3/.zcode/agents/solo.md"
out3="$(cd "$H3" && HOME="$H3" bash "$SCRIPT")"
count3="$(printf '%s\n' "$out3" | grep -c 'solo')"
if [ "$count3" -ne 1 ]; then
  echo "FAIL: expected solo to appear once when HOME==PWD, got $count3" >&2
  exit 1
fi

echo "All inventory.sh tests passed."
