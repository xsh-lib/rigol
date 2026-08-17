#? Description:
#?   Pop (or dismiss) an Android system overlay on the scope's screen from the
#?   shell — the "way into everything" when the scope has no Windows/Super key.
#?
#?   The DHO800/900 UI runs fullscreen over Android 7.1 and hides the status
#?   bar; the documented trick is a USB keyboard's Super+N. This util does the
#?   same thing over adb, no keyboard needed, and can dismiss it again so the
#?   scope screen is left as it was.
#?
#?   Note: stock firmware ships no input method, so text fields in the overlay
#?   can't be typed into until an IME is installed — see rigol/ui/ime-install.
#?
#? Dependency:
#?   1. adb (Android platform-tools)
#?   2. xsh rigol/adb/connect
#?
#? Usage:
#?   @panel [-H HOST] [ACTION]
#?
#? Options:
#?   [-H HOST]   Scope host/IP. Default: $XSH_RIGOL_HOST (rigol.local).
#?
#?   [ACTION]    One of:
#?                 settings       Pull down the quick-settings panel (default).
#?                 notifications  Pull down the notification shade.
#?                 collapse       Dismiss any open panel (restore scope screen).
#?                 wifi           Open the Wi-Fi settings activity.
#?                 android        Open the top-level Android Settings.
#?                 home | back    Send the HOME / BACK key.
#?
#? Return:
#?   0 on success; 2 on a bad option/action.
#?
#? Example:
#?   @panel                 # quick-settings overlay
#?   @panel wifi            # jump straight to Wi-Fi settings
#?   @panel collapse        # put the scope screen back
#?
function panel () {
    declare host=${XSH_RIGOL_HOST:-rigol.local}
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -H) host=$2; shift 2 ;;
            -*) printf 'rigol/ui/panel: unknown option %s\n' "$1" >&2; return 2 ;;
            *)  break ;;
        esac
    done
    declare action=${1:-settings}

    declare cmd
    case "$action" in
        settings)      cmd='cmd statusbar expand-settings' ;;
        notifications) cmd='cmd statusbar expand-notifications' ;;
        collapse)      cmd='cmd statusbar collapse' ;;
        wifi)          cmd='am start -a android.settings.WIFI_SETTINGS' ;;
        android)       cmd='am start -a android.settings.SETTINGS' ;;
        home)          cmd='input keyevent HOME' ;;
        back)          cmd='input keyevent BACK' ;;
        *) printf 'rigol/ui/panel: unknown action %s\n' "$action" >&2; return 2 ;;
    esac

    declare serial
    serial=$(xsh rigol/adb/connect -H "$host") || return 1
    adb -s "$serial" shell "$cmd" >/dev/null 2>&1
}
