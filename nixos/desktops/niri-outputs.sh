set -euo pipefail
case "$1" in
  list)
    niri msg --json outputs | jq -r '
      .[] | select(.current_mode != null) | .modes[.current_mode] as $mode |
      [.name, "\($mode.width)x\($mode.height)"] | @tsv'
    ;;
  set) niri msg output "$2" mode "$3" ;;
esac
