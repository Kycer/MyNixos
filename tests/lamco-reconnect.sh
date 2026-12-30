#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Replay only the lifecycle messages, without touching the real user service.
systemctl() {
  case "$*" in
    *show*) echo "${invocation_after_wait:-test-invocation}" ;;
    *) echo "$*" ;;
  esac
}
journalctl() { cat; }
ss() {
  [[ $* == *":13998"* ]] || return 1
  echo "$connections"
}
sleep() {
  [[ $1 == 0.5 ]] || return 1
  invocation_after_wait=${next_invocation:-test-invocation}
}
export -f systemctl journalctl ss sleep
check() {
  local actual
  actual=$(printf '%s\n' "${@:3}" | connections="$1" bash nixos/remote-desktop/lamco-reconnect.sh 13998)
  [[ $actual == "$2" ]] || { echo "Unexpected action: $actual" >&2; exit 1; }
}
login="INFO lamco_rdp_server::login: Login accepted: showing the desktop"
disconnect="INFO lamco_rdp_server::server: Client disconnected - performing cleanup"
restart="--user --no-block try-restart lamco-rdp-server.service"
check "" "$restart" "$login" "$disconnect"
check "" "$restart" "$login" "INFO lamco_rdp_server::server: Clientdisconnected - performing cleanup"
check "" "$restart" "$login" "$disconnect" "$disconnect"
check "" "" "$login" "INFO lamco_rdp_server::server::display_handler: Client disconnect signaled to pipeline"
check "" "" "$disconnect"
check "active" "" "$login" "$disconnect"
check "" "" "$login" "WARN keyboard: NoKeymap"
next_invocation=changed check "" "" "$login" "$disconnect"
