#? Description:
#?   Install a soft-keyboard (IME) APK onto the scope, then enable it and set
#?   it as the default input method — giving the touchscreen a virtual keyboard
#?   for text fields (Wi-Fi passwords, filenames, SMB paths, ...).
#?
#?   Stock DHO800/900 firmware ships NO input method, so any on-screen keyboard
#?   must be side-loaded. A tiny, permission-free choice is Simple Keyboard
#?   (F-Droid: rkr.simplekeyboard.inputmethod).
#?
#?   The new IME id is auto-detected by diffing `ime list -s` before/after the
#?   install; pass -i to skip detection.
#?
#? Dependency:
#?   1. adb (Android platform-tools)
#?   2. xsh rigol/adb/connect
#?
#? Usage:
#?   @ime-install [-H HOST] [-i IME_ID] APK
#?
#? Options:
#?   [-H HOST]     Scope host/IP. Default: $XSH_RIGOL_HOST (rigol.local).
#?   [-i IME_ID]   IME component id to enable, e.g.
#?                 rkr.simplekeyboard.inputmethod/.latin.LatinIME.
#?                 If omitted, the id that newly appears after install is used.
#?   APK           Path to the local .apk file to install.
#?
#? Return:
#?   0 on success; 1 on install/enable failure; 2 on bad arguments.
#?
#? Example:
#?   @ime-install ./simplekeyboard.apk
#?   @ime-install -i rkr.simplekeyboard.inputmethod/.latin.LatinIME ./sk.apk
#?
function ime-install () {
    declare host=${XSH_RIGOL_HOST:-rigol.local}
    declare ime_id=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -H) host=$2; shift 2 ;;
            -i) ime_id=$2; shift 2 ;;
            -*) printf 'rigol/ui/ime-install: unknown option %s\n' "$1" >&2; return 2 ;;
            *)  break ;;
        esac
    done
    declare apk=${1:?rigol/ui/ime-install: missing APK path}
    if [[ ! -f $apk ]]; then
        printf 'rigol/ui/ime-install: APK not found: %s\n' "$apk" >&2
        return 2
    fi

    declare serial
    serial=$(xsh rigol/adb/connect -H "$host") || return 1

    declare before after
    before=$(adb -s "$serial" shell ime list -s -a 2>/dev/null | tr -d '\r')

    if ! adb -s "$serial" install -r -g "$apk" 2>&1 | grep -q '^Success'; then
        printf 'rigol/ui/ime-install: adb install failed\n' >&2
        return 1
    fi

    if [[ -z $ime_id ]]; then
        after=$(adb -s "$serial" shell ime list -s -a 2>/dev/null | tr -d '\r')
        # The id that appears in `after` but not in `before` is the new IME.
        ime_id=$(comm -13 <(printf '%s\n' "$before" | sort) \
                          <(printf '%s\n' "$after"  | sort) | head -n1)
    fi
    if [[ -z $ime_id ]]; then
        printf 'rigol/ui/ime-install: could not detect IME id; pass it with -i.\n' >&2
        printf '  available IMEs:\n' >&2
        adb -s "$serial" shell ime list -s -a 2>/dev/null | sed 's/^/    /' >&2
        return 1
    fi

    adb -s "$serial" shell ime enable "$ime_id" >/dev/null 2>&1
    adb -s "$serial" shell ime set "$ime_id" >/dev/null 2>&1
    printf 'rigol/ui/ime-install: default IME is now %s\n' \
        "$(adb -s "$serial" shell settings get secure default_input_method 2>/dev/null | tr -d '\r')"
}
