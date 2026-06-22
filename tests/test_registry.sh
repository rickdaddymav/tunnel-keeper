#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../lib/registry.sh
. "$ROOT_DIR/lib/registry.sh"
# shellcheck source=../lib/process.sh
. "$ROOT_DIR/lib/process.sh"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT
CONFIG="$TMP_DIR/tunnels.json"
STATE="$TMP_DIR/run"

cat > "$CONFIG" <<'JSON'
{
  "db": {
    "local_port": 5432,
    "host": "jump.internal",
    "remote_host": "db.internal",
    "remote_port": 5432
  },
  "metrics": {
    "local_port": 9090,
    "remote_host": "127.0.0.1",
    "remote_port": 9090
  }
}
JSON

fail() {
  printf 'not ok: %s\n' "$*" >&2
  exit 1
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  [[ "$expected" == "$actual" ]] || fail "expected [$expected], got [$actual]"
}

test_validate_ok() {
  registry_validate "$CONFIG" >/dev/null
}

test_names() {
  local names
  names="$(registry_names "$CONFIG")"
  assert_eq $'db\nmetrics' "$names"
}

test_spec() {
  local spec
  spec="$(registry_spec "$CONFIG" db)"
  assert_eq $'5432\tjump.internal\tdb.internal\t5432' "$spec"
}

test_target() {
  local target
  target="$(registry_target "$CONFIG" db)"
  assert_eq "jump.internal:db.internal:5432 -> 127.0.0.1:5432" "$target"
}

test_unknown_name() {
  if registry_require "$CONFIG" missing 2>/dev/null; then
    fail "missing tunnel should not be accepted"
  fi
}

test_bad_port() {
  local bad="$TMP_DIR/bad.json"
  cat > "$bad" <<'JSON'
{"db": {"local_port": 0, "remote_host": "db.internal", "remote_port": 5432}}
JSON
  if registry_validate "$bad" >/dev/null 2>&1; then
    fail "port zero should be rejected"
  fi
}

test_dry_run() {
  mkdir -p "$STATE"
  TUNNEL_DRY_RUN=1 start_tunnel "$STATE" db "$(registry_spec "$CONFIG" db)" >/dev/null
  assert_eq "stopped" "$(tunnel_status "$STATE" db)"
}

run() {
  local label="$1"
  shift
  "$@"
  printf 'ok - %s\n' "$label"
}

run "validate" test_validate_ok
run "names" test_names
run "spec" test_spec
run "target" test_target
run "unknown name" test_unknown_name
run "bad port" test_bad_port
run "dry run" test_dry_run
printf 'all tests passed\n'
