# Lamco 1.4.6 keeps the PortalGeneric input backend between RDP connections.
set -euo pipefail
port=$1
unit=lamco-rdp-server.service
invocation=$(systemctl --user show "$unit" -p InvocationID --value)
[[ -n $invocation ]]
signed_in=false

journalctl --user -u "$unit" "_SYSTEMD_INVOCATION_ID=$invocation" -n 0 -f -o cat |
  while IFS= read -r line; do
    case "$line" in
      *"lamco_rdp_server::login: Login accepted:"*) signed_in=true ;;
      *"lamco_rdp_server::server: Client disconnected - performing cleanup"*)
        if [[ $signed_in != true ]]; then continue; fi
        signed_in=false
        # Allow Lamco's five-second output restore to finish. A fast reconnect
        # takes priority over recycling the input backend.
        sleep 6
        connections=$(ss -Htn state established "sport = :$port")
        [[ -z $connections ]] || continue
        current=$(systemctl --user show "$unit" -p InvocationID --value)
        [[ $current == "$invocation" ]] || continue
        systemctl --user --no-block try-restart "$unit"
        ;;
    esac
  done
