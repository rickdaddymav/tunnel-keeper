#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT
CONFIG="$TMP_DIR/tunnels.json"
STATE="$TMP_DIR/run"

cat > "$CONFIG" <<'JSON'
{
  "web": {
    "local_port": 8080,
    "remote_host": "127.0.0.1",
    "remote_port": 80
  }
}
JSON

output="$(
  TUNNEL_CONFIG="$CONFIG" \
  TUNNEL_STATE_DIR="$STATE" \
  TUNNEL_DRY_RUN=1 \
  "$ROOT_DIR/bin/tunnel" start web
)"

[[ "$output" == dry-run:* ]] || {
  printf 'unexpected output: %s\n' "$output" >&2
  exit 1
}
[[ ! -f "$STATE/web.pid" ]] || {
  printf 'dry run should not write a pid file\n' >&2
  exit 1
}
printf 'cli dry run ok\n'
