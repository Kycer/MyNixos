# The desktop adapter lists active outputs as name<TAB>WIDTHxHEIGHT.
set -euo pipefail
adapter=$1
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/lamco-rdp-server
file=$state_dir/$2.outputs
action=$3

if [[ $action == restore && ! -s $file ]]; then exit 0; fi
outputs=$("$adapter" list)
[[ -n $outputs ]] || exit 1

case "$action" in
  save)
    umask 077
    mkdir -p "$state_dir"
    tmp=$(mktemp "$file.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    printf '%s\n' "$outputs" > "$tmp"
    mv -f "$tmp" "$file"
    ;;
  restore)
    declare -A saved=()
    while IFS=$'\t' read -r name mode; do
      [[ $name =~ ^[a-zA-Z0-9_.-]+$ && $mode =~ ^[1-9][0-9]*x[1-9][0-9]*$ ]] || continue
      saved[$name]=$mode
    done < "$file"
    while IFS=$'\t' read -r name current; do
      [[ $name =~ ^[a-zA-Z0-9_.-]+$ ]] || continue
      mode=${saved[$name]:-}
      [[ -n $mode && $mode != "$current" ]] || continue
      echo "Restoring $name to $mode" >&2
      "$adapter" set "$name" "$mode" || echo "Could not restore $name" >&2
    done <<< "$outputs"
    ;;
esac
