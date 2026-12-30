#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Each ss call consumes one socket snapshot. No real service is restarted.
ss() {
  [[ $* == *"state established sport = :13998" ]] || return 1
  local snapshot
  read -r snapshot || return 1
  case "$snapshot" in
    up) echo connected ;;
    idle) ;;
    error) return 1 ;;
  esac
}
systemctl() {
  echo "$*"
  if [[ $fail_once == yes ]]; then
    fail_once=no
    return 1
  fi
}
sleep() {
  echo "wait $1"
  if (( --steps == 0 )); then exit 0; fi
}
save_modes() {
  echo "$1"
  return 1
}
export -f systemctl ss sleep save_modes
check() {
  local expected=$1 actual
  shift
  actual=$(printf '%s\n' "$@" | steps=$# fail_once=${fail_once:-no} bash nixos/remote-desktop/lamco-reconnect.sh 13998 "${helper:-}")
  [[ $actual == "$expected" ]] || { echo "Unexpected sequence: $actual" >&2; exit 1; }
}
poll="wait 1"
grace="wait 2"
restart="--user --no-block try-restart lamco-rdp-server.service"
check "$poll
$poll" idle idle
check "$poll
$grace
$restart
$poll
$poll" up idle idle idle
check "$poll
$grace
$poll" up idle up
check "$poll
$poll
$poll" up error up
check "$poll
$grace
$poll" up idle error
fail_once=yes check "$poll
$grace
$restart
$poll
$grace
$restart
$poll" up idle idle idle idle
# A failed snapshot must not prevent the keyboard workaround.
helper=save_modes check "$poll
save
$grace
$restart
$poll" up idle idle
