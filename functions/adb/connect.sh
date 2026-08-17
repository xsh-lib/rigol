#? Description:
#?   Connect adb to a RIGOL DHO800/900 scope over the network and elevate to
#?   root, then print the adb serial (`<host>:<port>`) on stdout.
#?
#?   These scopes are Android (RK3399) boxes with adb enabled by default on
#?   TCP 55555. `adb root` restarts adbd as root and needs NO password. The
#?   printed serial is meant to be captured and passed to `adb -s <serial>`,
#?   which is exactly what the other rigol/* utils do internally.
#?
#? Dependency:
#?   1. adb (Android platform-tools) — `brew install android-platform-tools`
#?
#? Usage:
#?   @connect [-H HOST] [-p PORT]
#?
#? Options:
#?   [-H HOST]   Scope host/IP. Default: $XSH_RIGOL_HOST (rigol.local).
#?   [-p PORT]   adb port.       Default: $XSH_RIGOL_ADB_PORT (55555).
#?
#? Return:
#?   0 with the adb serial printed to stdout on success.
#?   1 if adb could not connect.
#?
#? Example:
#?   @connect
#?   @connect -H 192.168.1.100
#?   serial=$(xsh rigol/adb/connect) && adb -s "$serial" shell 'getprop ro.product.model'
#?
function connect () {
    declare host=${XSH_RIGOL_HOST:-rigol.local}
    declare port=${XSH_RIGOL_ADB_PORT:-55555}
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -H) host=$2; shift 2 ;;
            -p) port=$2; shift 2 ;;
            -*) printf 'rigol/adb/connect: unknown option %s\n' "$1" >&2; return 2 ;;
            *)  printf 'rigol/adb/connect: unexpected argument %s\n' "$1" >&2; return 2 ;;
        esac
    done

    declare serial=${host}:${port}

    if ! adb connect "$serial" >/dev/null 2>&1; then
        printf 'rigol/adb/connect: adb connect %s failed\n' "$serial" >&2
        return 1
    fi
    # Elevate; adbd restarts, so reconnect. Both are idempotent.
    adb -s "$serial" root >/dev/null 2>&1
    adb connect "$serial" >/dev/null 2>&1

    if ! adb -s "$serial" shell true >/dev/null 2>&1; then
        printf 'rigol/adb/connect: %s is not responding to adb shell\n' "$serial" >&2
        return 1
    fi

    printf '%s\n' "$serial"
}
