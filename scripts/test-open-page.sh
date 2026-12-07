#!/bin/bash
# Tests open_page() in template/scripts/start.sh without opening a browser.
# Shadows `open` with a recorder and points HOME at a temp dir with a fake machines.json.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
START="$ROOT/template/scripts/start.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Extract just the open_page function (start.sh runs top-level code, so don't source it).
sed -n '/^open_page() {/,/^}/p' "$START" > "$TMP/fn.sh"
[ -s "$TMP/fn.sh" ] || { echo "FAIL: open_page not found in $START"; exit 1; }

HOST="$(python3 -c 'import socket;print(socket.gethostname().split(".")[0].lower())')"
PASS=0; FAIL=0

run_case() { # name, machines.json content ("" = no file), expect: open|skip
  local name="$1" json="$2" expect="$3" home="$TMP/$1"
  mkdir -p "$home/.config/appydave"
  [ -n "$json" ] && printf '%s' "$json" > "$home/.config/appydave/machines.json"
  local out rec="$home/opened"
  out="$(HOME="$home" bash -c "open() { echo \"\$1\" > '$rec'; }; source '$TMP/fn.sh'; open_page http://localhost:5500")"
  if [ "$expect" = skip ]; then
    if [ ! -e "$rec" ] && [[ "$out" == *"Not opening"* ]]; then PASS=$((PASS+1)); echo "ok   $name"
    else FAIL=$((FAIL+1)); echo "FAIL $name (out: $out)"; fi
  else
    if [ "$(cat "$rec" 2>/dev/null)" = "http://localhost:5500" ]; then PASS=$((PASS+1)); echo "ok   $name"
    else FAIL=$((FAIL+1)); echo "FAIL $name (out: $out)"; fi
  fi
}

run_case no_show "{\"machines\":[{\"tailscale_name\":\"$HOST\",\"no_show\":true}]}" skip
run_case listed  "{\"machines\":[{\"tailscale_name\":\"$HOST\"}]}" open
run_case missing "" open
run_case unreadable "{not json" open

echo "$PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
