# Lamco 1.4.6 keeps the PortalGeneric input backend between RDP connections.
set -euo pipefail
port=$1
unit=lamco-rdp-server.service
invocation=$(systemctl --user show "$unit" -p InvocationID --value)
[[ -n $invocation ]]
signed_in=false

echo "Watching $unit for authenticated sessions" >&2
journalctl --user -u "$unit" -n 0 -f -o cat |
  while IFS= read -r line; do
    case "$line" in
      *"lamco_rdp_server::login: Login accepted:"*)
        signed_in=true
        echo "Login detected" >&2
        ;;
      *"lamco_rdp_server::server: Client disconnected - performing cleanup"*|\
      *"lamco_rdp_server::server: Clientdisconnected - performing cleanup"*)
        if [[ $signed_in != true ]]; then continue; fi
        signed_in=false
        # Give the socket time to close. Lamco restores the output on SIGTERM.
        sleep 0.5
        current=$(systemctl --user show "$unit" -p InvocationID --value)
        if [[ $current != "$invocation" ]]; then
          echo "Skipping restart: Lamco invocation changed" >&2
          continue
        fi
        connections=$(ss -Htn state established "sport = :$port")
        if [[ -n $connections ]]; then
          echo "Skipping restart: TCP client connected" >&2
          continue
        fi
        echo "Restarting idle Lamco after disconnect" >&2
        systemctl --user --no-block try-restart "$unit"
        ;;
    esac
  done
