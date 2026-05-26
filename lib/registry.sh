#!/usr/bin/env bash
# Read and validate the JSON tunnel registry.

registry_validate() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    printf 'registry not found: %s\n' "$file" >&2
    return 1
  fi
  python3 - "$file" <<'PY'
import json
import re
import sys

path = sys.argv[1]
try:
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
except (OSError, json.JSONDecodeError) as exc:
    print(f"invalid registry: {exc}", file=sys.stderr)
    raise SystemExit(1)

if not isinstance(data, dict):
    print("invalid registry: top level must be an object", file=sys.stderr)
    raise SystemExit(1)

name_pattern = re.compile(r"^[a-z][a-z0-9_-]{1,30}$")
for name, entry in data.items():
    if not isinstance(name, str) or not name_pattern.match(name):
        print(f"invalid tunnel name: {name!r}", file=sys.stderr)
        raise SystemExit(1)
    if not isinstance(entry, dict):
        print(f"{name}: entry must be an object", file=sys.stderr)
        raise SystemExit(1)
    for key in ("local_port", "remote_host", "remote_port"):
        if key not in entry:
            print(f"{name}: missing {key}", file=sys.stderr)
            raise SystemExit(1)
    for key in ("local_port", "remote_port"):
        value = entry[key]
        if not isinstance(value, int) or isinstance(value, bool) or not 1 <= value <= 65535:
            print(f"{name}: {key} must be an integer from 1 to 65535", file=sys.stderr)
            raise SystemExit(1)
    for key in ("remote_host", "host"):
        if key not in entry:
            continue
        value = entry[key]
        if not isinstance(value, str) or not value or any(ch.isspace() for ch in value):
            print(f"{name}: {key} must be a non-empty host string", file=sys.stderr)
            raise SystemExit(1)
print(f"ok: {len(data)} tunnel(s)")
PY
}

registry_names() {
  local file="$1"
  python3 - "$file" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as handle:
    data = json.load(handle)
for name in data:
    print(name)
PY
}

registry_require() {
  local file="$1"
  local name="$2"
  python3 - "$file" "$name" <<'PY'
import json
import sys

path, name = sys.argv[1], sys.argv[2]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
if name not in data:
    print(f"unknown tunnel: {name}", file=sys.stderr)
    raise SystemExit(1)
PY
}

registry_spec() {
  local file="$1"
  local name="$2"
  python3 - "$file" "$name" <<'PY'
import json
import sys

path, name = sys.argv[1], sys.argv[2]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
entry = data[name]
host = entry.get("host", "127.0.0.1")
print(f"{entry['local_port']}\t{host}\t{entry['remote_host']}\t{entry['remote_port']}")
PY
}

registry_target() {
  local file="$1"
  local name="$2"
  python3 - "$file" "$name" <<'PY'
import json
import sys

path, name = sys.argv[1], sys.argv[2]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
entry = data[name]
host = entry.get("host", "127.0.0.1")
print(f"{host}:{entry['remote_host']}:{entry['remote_port']} -> 127.0.0.1:{entry['local_port']}")
PY
}
