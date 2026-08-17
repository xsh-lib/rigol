#? Description:
#?   Send one or more SCPI commands to the scope over the LXI raw-socket port
#?   and print the reply of every query (a command containing '?').
#?
#?   Uses a short-lived TCP socket via python3 (portable across bash and zsh;
#?   no bash-only /dev/tcp, no `nc` dependency).
#?
#? Dependency:
#?   1. python3
#?
#? Usage:
#?   @send [-H HOST] [-p PORT] CMD [CMD ...]
#?
#? Options:
#?   [-H HOST]   Scope host/IP. Default: $XSH_RIGOL_HOST (rigol.local).
#?   [-p PORT]   SCPI port.     Default: $XSH_RIGOL_SCPI_PORT (5555).
#?   CMD ...     One or more SCPI commands. Queries (with '?') print a reply,
#?               prefixed with the command; setters print nothing.
#?
#? Return:
#?   0 on success; 1 on connection error; 2 on bad arguments.
#?
#? Example:
#?   @send '*IDN?'
#?   @send ':LAN:HOST:NAME rigol' ':LAN:MDNS ON' ':LAN:APPLy'
#?   @send ':LAN:HOST:NAME?' ':LAN:MDNS?'
#?
function send () {
    declare host=${XSH_RIGOL_HOST:-rigol.local}
    declare port=${XSH_RIGOL_SCPI_PORT:-5555}
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -H) host=$2; shift 2 ;;
            -p) port=$2; shift 2 ;;
            -*) printf 'rigol/scpi/send: unknown option %s\n' "$1" >&2; return 2 ;;
            *)  break ;;
        esac
    done
    if [[ $# -eq 0 ]]; then
        printf 'rigol/scpi/send: no SCPI command given\n' >&2
        return 2
    fi

    XSH_RIGOL_HOST=$host XSH_RIGOL_SCPI_PORT=$port python3 - "$@" <<'PY'
import os, socket, sys
host = os.environ['XSH_RIGOL_HOST']
port = int(os.environ['XSH_RIGOL_SCPI_PORT'])
try:
    s = socket.create_connection((host, port), 4)
except OSError as e:
    sys.stderr.write("rigol/scpi/send: cannot connect to %s:%d (%s)\n" % (host, port, e))
    sys.exit(1)
s.settimeout(4)
rc = 0
for cmd in sys.argv[1:]:
    s.sendall((cmd + "\n").encode())
    if "?" in cmd:
        try:
            reply = s.recv(65536).decode(errors="replace").strip()
            print("%s -> %s" % (cmd, reply))
        except OSError as e:
            sys.stderr.write("rigol/scpi/send: no reply to %s (%s)\n" % (cmd, e))
            rc = 1
s.close()
sys.exit(rc)
PY
}
