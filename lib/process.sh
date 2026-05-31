#!/usr/bin/env bash
# PID-file helpers for background ssh tunnels.

tunnel_status() {
  local state_dir="$1"
  local name="$2"
  local pid_file="$state_dir/$name.pid"
  local pid
  if [[ ! -f "$pid_file" ]]; then
    printf 'stopped\n'
    return 0
  fi
  pid="$(cat -- "$pid_file")"
  if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
    printf 'running\n'
  else
    printf 'stale\n'
  fi
}

start_tunnel() {
  local state_dir="$1"
  local name="$2"
  local spec="$3"
  local pid_file="$state_dir/$name.pid"
  if [[ "$(tunnel_status "$state_dir" "$name")" == "running" ]]; then
    printf '%s is already running\n' "$name" >&2
    return 1
  fi
  local local_port
  local host
  local remote_host
  local remote_port
  IFS=$'\t' read -r local_port host remote_host remote_port <<< "$spec"
  if [[ "${TUNNEL_DRY_RUN:-0}" == "1" ]]; then
    printf 'dry-run: ssh -N -o ExitOnForwardFailure=yes -L %s:%s:%s %s\n' "$local_port" "$remote_host" "$remote_port" "$host"
    return 0
  fi
  ssh -N -o ExitOnForwardFailure=yes -L "${local_port}:${remote_host}:${remote_port}" "$host" &
  local pid=$!
  printf '%s\n' "$pid" > "$pid_file"
  sleep 0.2
  if ! kill -0 "$pid" 2>/dev/null; then
    rm -f -- "$pid_file"
    printf 'failed to start %s\n' "$name" >&2
    return 1
  fi
  printf 'started %s (pid %s)\n' "$name" "$pid"
}

stop_tunnel() {
  local state_dir="$1"
  local name="$2"
  local pid_file="$state_dir/$name.pid"
  local pid
  if [[ ! -f "$pid_file" ]]; then
    printf '%s is not running\n' "$name"
    return 0
  fi
  pid="$(cat -- "$pid_file")"
  if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
    kill "$pid" 2>/dev/null || true
    local attempt
    for attempt in 1 2 3 4 5; do
      kill -0 "$pid" 2>/dev/null || break
      sleep 0.1
    done
    if kill -0 "$pid" 2>/dev/null; then
      kill -9 "$pid" 2>/dev/null || true
    fi
  fi
  rm -f -- "$pid_file"
  printf 'stopped %s\n' "$name"
}
