set -euo pipefail
case "$1" in
  list)
    swaymsg -r -t get_outputs | jq -r '
      .[] | select(.active and .current_mode != null) |
      [.name, "\(.current_mode.width)x\(.current_mode.height)"] | @tsv'
    ;;
  set)
    # Headless outputs can use arbitrary client sizes outside their mode list.
    if [[ $2 == HEADLESS-* ]]; then
      swaymsg "output $2 mode --custom $3"
    else
      swaymsg "output $2 mode $3"
    fi
    ;;
esac
