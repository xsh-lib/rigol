#? Description:
#?   Make the scope's mDNS name and hostname survive a reboot.
#?
#?   DHO800/900 firmware resets the LAN hostname to "RIGOL" on every boot (the
#?   mDNS toggle defaults on), so a name you set in the menu is lost. This util
#?   installs a tiny boot script that, once the SCPI server is up, re-sends
#?   `:LAN:HOST:NAME <name>`, `:LAN:MDNS ON`, `:LAN:APPLy` — so the scope is
#?   reliably reachable as `<name>.local` regardless of its DHCP address.
#?
#?   Mechanism (all reversible; `-u` reverts):
#?     * writes /data/local/tmp/netcfg/apply_lan.sh (waits for :5555, applies)
#?     * backs up /rigol/shell/start_rigol_app.sh to .bak (once)
#?     * appends a one-line, idempotent hook to that boot script
#?       (/rigol is a persistent ext4 partition; the script runs as root at boot)
#?     * applies once immediately
#?
#? Dependency:
#?   1. adb (Android platform-tools)
#?   2. xsh rigol/adb/connect
#?
#? Usage:
#?   @mdns-hook [-H HOST] [-n HOSTNAME]
#?   @mdns-hook [-H HOST] -u
#?
#? Options:
#?   [-H HOST]       Scope host/IP to reach NOW. Default: $XSH_RIGOL_HOST.
#?   [-n HOSTNAME]   Hostname to persist. Default: the scope's CURRENT hostname
#?                   (read via SCPI at install time) — i.e. the firmware's own
#?                   factory name (`RIGOL_<serial>`) unless you've changed it.
#?                   Pass -n to persist a custom, shorter name instead.
#?   [-u]            Uninstall: restore the boot-script backup and remove the
#?                   installed files.
#?
#? Return:
#?   0 on success; 1 on failure; 2 on bad arguments.
#?
#? Example:
#?   @mdns-hook                 # keep the scope's own hostname, enable mDNS
#?   @mdns-hook -n dho804       # persist a custom, shorter name instead
#?   @mdns-hook -u              # revert everything
#?
function mdns-hook () {
    declare host=${XSH_RIGOL_HOST:-rigol.local}
    declare hostname=""
    declare uninstall=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -H) host=$2; shift 2 ;;
            -n) hostname=$2; shift 2 ;;
            -u) uninstall=true; shift ;;
            -*) printf 'rigol/net/mdns-hook: unknown option %s\n' "$1" >&2; return 2 ;;
            *)  printf 'rigol/net/mdns-hook: unexpected argument %s\n' "$1" >&2; return 2 ;;
        esac
    done

    declare boot=/rigol/shell/start_rigol_app.sh
    declare apply=/data/local/tmp/netcfg/apply_lan.sh

    declare serial
    serial=$(xsh rigol/adb/connect -H "$host") || return 1

    if [[ $uninstall == true ]]; then
        adb -s "$serial" shell "
            [ -f ${boot}.bak ] && cp ${boot}.bak ${boot}
            sed -i '/apply_lan.sh/d;/xsh-lib\/rigol net\/mdns-hook/d' ${boot} 2>/dev/null
            rm -rf /data/local/tmp/netcfg
        " >/dev/null 2>&1
        printf 'rigol/net/mdns-hook: reverted (boot script restored, files removed).\n'
        return 0
    fi

    # Default hostname = the scope's current name (its factory RIGOL_<serial>,
    # unless already customized). Read it via SCPI so we don't hard-code any.
    if [[ -z $hostname ]]; then
        hostname=$(xsh rigol/scpi/send -H "$host" ':LAN:HOST:NAME?' 2>/dev/null | sed -n 's/.*-> //p')
        if [[ -z $hostname ]]; then
            printf 'rigol/net/mdns-hook: could not read current hostname; pass -n NAME\n' >&2
            return 1
        fi
    fi

    # 1) write the apply script (literal body; only the hostname is templated).
    adb -s "$serial" shell 'mkdir -p /data/local/tmp/netcfg' >/dev/null 2>&1
    declare tmpl
    tmpl=$(cat <<'SH'
#!/system/bin/bash
# Re-apply mDNS + hostname at boot. Installed by xsh-lib/rigol net/mdns-hook.
#
# The firmware resets LAN to its factory values (hostname RIGOL_<serial>,
# mDNS off) a VARIABLE time into boot -- sometimes after the SCPI server is
# already up -- so a single apply loses the race intermittently. We therefore
# re-apply until our value HOLDS for two consecutive checks (the firmware's
# one-shot init has passed) or we time out.
HOST=__HOSTNAME__
LOG=/data/local/tmp/netcfg/lan.log
PORT=5555

apply() {
  exec 3<>/dev/tcp/127.0.0.1/$PORT 2>/dev/null || return 1
  printf ':LAN:HOST:NAME %s\n:LAN:MDNS ON\n:LAN:APPLy\n' "$HOST" >&3
  exec 3>&- 2>/dev/null
}
current() {
  exec 3<>/dev/tcp/127.0.0.1/$PORT 2>/dev/null || return 1
  printf ':LAN:HOST:NAME?\n' >&3
  IFS= read -r -t 4 line <&3
  exec 3>&- 2>/dev/null
  printf '%s' "$line" | tr -d '\r\n'
}

# Wait for the SCPI server.
i=0
while [ $i -lt 40 ]; do
  (exec 3<>/dev/tcp/127.0.0.1/$PORT) 2>/dev/null && { exec 3>&- 2>/dev/null; break; }
  sleep 3; i=$((i+1))
done
if [ $i -ge 40 ]; then
  echo "$(date '+%m-%d %H:%M:%S') SCPI :$PORT never came up - skipped" >> "$LOG" 2>/dev/null
  exit 0
fi

# Re-apply until it sticks (two consecutive confirmations) or ~120s pass.
stable=0; k=0
while [ $k -lt 30 ]; do
  apply
  sleep 4
  if [ "$(current)" = "$HOST" ]; then
    stable=$((stable + 1))
    if [ $stable -ge 2 ]; then
      echo "$(date '+%m-%d %H:%M:%S') applied host=$HOST mdns=ON (stable)" >> "$LOG" 2>/dev/null
      exit 0
    fi
  else
    stable=0
  fi
  k=$((k + 1))
done
echo "$(date '+%m-%d %H:%M:%S') applied host=$HOST mdns=ON (timeout, last=$(current))" >> "$LOG" 2>/dev/null
exit 0
SH
)
    tmpl=${tmpl//__HOSTNAME__/$hostname}
    printf '%s\n' "$tmpl" | adb -s "$serial" shell "cat > $apply" || return 1
    adb -s "$serial" shell "chmod 755 $apply" >/dev/null 2>&1

    # 2) back up the boot script once, then append the hook if not present.
    adb -s "$serial" shell "[ -f ${boot}.bak ] || cp ${boot} ${boot}.bak" >/dev/null 2>&1
    if ! adb -s "$serial" shell "grep -q apply_lan.sh ${boot}" 2>/dev/null; then
        # Quoted heredoc keeps '&' literal on the device (no local expansion).
        adb -s "$serial" shell "cat >> ${boot}" <<'EOF'

# --- re-apply mDNS + hostname at boot (xsh-lib/rigol net/mdns-hook) ---
[ -x /data/local/tmp/netcfg/apply_lan.sh ] && ( /data/local/tmp/netcfg/apply_lan.sh & )
EOF
    fi

    # 3) apply once now, and report the live values.
    adb -s "$serial" shell "$apply" >/dev/null 2>&1
    printf 'rigol/net/mdns-hook: installed. Verifying...\n'
    xsh rigol/scpi/send -H "$host" ':LAN:HOST:NAME?' ':LAN:MDNS?'
}
