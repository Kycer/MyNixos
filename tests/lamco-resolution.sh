#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_STATE_HOME=$tmp
export PATH="$tmp:$PATH"

# Use real adapter code and jq, with isolated compositor IPC.
for desktop in sway niri; do
  { echo '#!/usr/bin/env bash'; cat "nixos/desktops/$desktop-outputs.sh"; } > "$tmp/$desktop-outputs"
  chmod +x "$tmp/$desktop-outputs"
done
cat > "$tmp/swaymsg" <<'MOCK'
#!/usr/bin/env bash
if [[ $* == '-r -t get_outputs' ]]; then
  echo "$snapshot"
else
  echo "$*"
fi
MOCK
cat > "$tmp/niri" <<'MOCK'
#!/usr/bin/env bash
if [[ $* == 'msg --json outputs' ]]; then
  echo "$snapshot"
else
  echo "$*"
fi
MOCK
chmod +x "$tmp/swaymsg" "$tmp/niri"
resolution() {
  bash nixos/remote-desktop/lamco-resolution.sh "$tmp/$1-outputs" "$1" "$2"
}

export snapshot='[
  {"name":"HEADLESS-2","active":true,"current_mode":{"width":2400,"height":1591}},
  {"name":"DP-1","active":true,"current_mode":{"width":1920,"height":1080}},
  {"name":"DP-2","active":true,"current_mode":{"width":1280,"height":720}}
]'
resolution sway save
[[ -z $(resolution sway restore) ]]
[[ -z $(resolution niri restore) ]]
snapshot='[]'
if resolution sway save; then exit 1; fi
snapshot='[
  {"name":"HEADLESS-2","active":true,"current_mode":{"width":1920,"height":1080}},
  {"name":"DP-1","active":true,"current_mode":{"width":1280,"height":720}},
  {"name":"DP-2","active":false}
]'
[[ $(resolution sway restore) == $'output HEADLESS-2 mode --custom 2400x1591\noutput DP-1 mode 1920x1080' ]]

snapshot='{"DP-1":{"name":"DP-1","current_mode":1,"modes":[{"width":1280,"height":720},{"width":2560,"height":1440}]}}'
resolution niri save
snapshot='{"DP-1":{"name":"DP-1","current_mode":0,"modes":[{"width":1280,"height":720}]}}'
[[ $(resolution niri restore) == "msg output DP-1 mode 2560x1440" ]]
