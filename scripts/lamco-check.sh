#!/usr/bin/env bash
# Run in a Sway terminal inside the first working cloudbox RDP session.
set -eu -o pipefail
unit=lamco-rdp-server.service
start=$(date +%s)
inconclusive() { echo "无法判定：$*"; exit 2; }
connection() {
  ss -Htn state established 'sport = :13998' | awk 'NR==1 {peer=$NF} END {if (NR==1) print peer}'
}
snapshot() {
  date '+%T'
  systemctl --user show "$unit" -p MainPID -p ActiveState
  swaymsg -p -t get_inputs | grep -E 'Input device|Type: keyboard|Active Keyboard Layout' || true
}
[[ -t 0 && -n ${SWAYSOCK:-} ]] || inconclusive "请在 cloudbox 的 Sway 桌面终端中运行"
first=$(connection)
[[ -n $first ]] || inconclusive "需要且仅需要一个 13998 端口的 RDP 连接"
pid=$(systemctl --user show "$unit" -p MainPID --value)
snapshot
echo "首次连接：请按字母 v，无需回车"
read -rsn1 -t 30 key && [[ $key == [vV] ]] || inconclusive "首次按键未通过"
echo "请保留终端，断开 RDP，等 10 秒再重连。点击本窗口并按字母 v，无需回车。"
while [[ $(connection) == "$first" ]]; do
  (( SECONDS < 120 )) || inconclusive "未检测到断线"
  sleep 0.5
done
snapshot
while true; do
  second=$(connection)
  [[ -n $second && $second != "$first" ]] && break
  (( SECONDS < 240 )) || inconclusive "未检测到新连接"
  sleep 0.5
done
echo "检测到新 TCP 连接。请在 60 秒内点击本窗口并按字母 v"
result=1
if read -rsn1 -t 60 key; then
  [[ $key == [vV] ]] || inconclusive "收到了其他按键"
  result=0
fi
snapshot
journalctl --user -u "$unit" --since "@$start" -o cat --no-pager |
  grep -Eio 'Client disconnected|Disconnect cleanup complete|NoKeymap|Client connection, peer|V key pressed|V key released|Injecting V key press|Injecting V key release|Keyboard injection failed' | uniq -c || true
[[ $(connection) == "$second" ]] ||
  inconclusive "第二次连接已断开或变化"
if [[ $(systemctl --user show "$unit" -p MainPID --value) != "$pid" ]]; then
  echo "两次连接之间 Lamco 已重启"
fi
if (( result == 0 )); then
  echo "通过：两次均收到字母 v"
else
  echo "重连后未收到按键。仅在已登录、窗口有焦点且按过 v 时判为复现。"
fi
exit "$result"
