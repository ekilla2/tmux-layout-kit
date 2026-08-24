#!/usr/bin/env bash
# shellcheck shell=bash

set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/layouts.sh
. "$ROOT/lib/layouts.sh"

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
PASS=0
FAIL=0

pass() {
  PASS=$((PASS + 1))
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'not ok - %s\n' "$1" >&2
}

assert_eq() {
  local expected=$1
  local actual=$2
  local label=$3
  if [ "$expected" = "$actual" ]; then
    pass
  else
    fail "$label"
    printf '  expected: %s\n  actual:   %s\n' "$expected" "$actual" >&2
  fi
}

assert_contains() {
  local haystack=$1
  local needle=$2
  local label=$3
  case $haystack in
    *"$needle"*) pass ;;
    *) fail "$label"; printf '  missing: %s\n' "$needle" >&2 ;;
  esac
}

CONFIG="$ROOT/config/layouts.toml"

assert_eq "dev review ops" "$(layout_names "$CONFIG" | tr '\n' ' ' | sed 's/ $//')" "layout names"
if layout_has "$CONFIG" dev; then pass; else fail "dev layout exists"; fi
if layout_has "$CONFIG" missing; then fail "missing layout rejected"; else pass; fi
assert_eq "Editor, shell, and log tail for daily work" "$(layout_field "$CONFIG" dev description)" "description field"
assert_eq "~/src/app" "$(layout_field "$CONFIG" dev root)" "root field"
assert_eq "editor shell logs" "$(layout_windows "$CONFIG" dev | tr '\n' ' ' | sed 's/ $//')" "windows list"
assert_eq "editor" "$(layout_field "$CONFIG" dev focus)" "focus field"

if layout_validate "$CONFIG"; then pass; else fail "valid config passes"; fi

cat > "$TMP/bad.toml" <<'TOML'
[layouts.broken]
description = "Missing root and windows"
focus = "editor"
TOML

if layout_validate "$TMP/bad.toml" 2>/dev/null; then
  fail "invalid config rejected"
else
  pass
fi

cat > "$TMP/bad-focus.toml" <<'TOML'
[layouts.broken]
description = "Focus is not declared"
root = "~/src/app"
windows = ["shell"]
focus = "editor"
TOML

if layout_validate "$TMP/bad-focus.toml" 2>/dev/null; then
  fail "invalid focus rejected"
else
  pass
fi

list_output=$("$ROOT/bin/tmux-up" --list --config "$CONFIG")
assert_contains "$list_output" "dev" "cli list contains dev"

dry_run=$("$ROOT/bin/tmux-up" --layout dev --session test-session --config "$CONFIG")
assert_contains "$dry_run" "tmux new-session -d -s test-session" "dry run creates session"
assert_contains "$dry_run" "tmux new-window -t test-session: -n shell" "dry run adds window"
assert_contains "$dry_run" "tmux select-window -t test-session:editor" "dry run selects focus"

if "$ROOT/bin/tmux-up" --layout missing --config "$CONFIG" >/dev/null 2>&1; then
  fail "unknown layout exits non-zero"
else
  pass
fi

if "$ROOT/bin/tmux-up" --layout dev --session 'bad name' --config "$CONFIG" >/dev/null 2>&1; then
  fail "unsafe session rejected"
else
  pass
fi

printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
