#!/usr/bin/env bash
set -euo pipefail
port=${1:-13998}
resolution=${2:-}
unit=lamco-rdp-server.service
had_connection=false

echo "Watching TCP port $port for RDP connections" >&2
while true; do
  if ! connections=$(ss -Hnt state established "sport = :$port"); then
    echo "Cannot read TCP connections, skipping this poll" >&2
  elif [[ -n $connections ]]; then
    if [[ $had_connection == false ]]; then
      echo "RDP connection detected" >&2
    fi
    had_connection=true
  elif [[ $had_connection == true ]]; then
    # Capture the client mode before Lamco restores the desktop on exit.
    if [[ -n $resolution ]]; then
      "$resolution" save || echo "Could not save RDP output sizes" >&2
    fi
    sleep 2
    if ! connections=$(ss -Hnt state established "sport = :$port"); then
      echo "Cannot confirm disconnect, skipping restart" >&2
    elif [[ -n $connections ]]; then
      echo "RDP reconnected, skipping restart" >&2
    else
      echo "RDP disconnected, requesting Lamco restart" >&2
      # PartOf restarts this watcher too. Do not block on our own stop job.
      if systemctl --user --no-block try-restart "$unit"; then
        had_connection=false
      fi
    fi
  fi
  sleep 1
done
