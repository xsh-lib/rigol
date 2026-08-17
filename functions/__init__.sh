#? -----------------------------------------------------------------------------
#? xsh library INIT file for xsh-lib/rigol.
#?
#? Sourced right before any function utility of this library is imported.
#?
#? Shared defaults (override in your environment before calling any util):
#?
#?   XSH_RIGOL_HOST       Host/IP of the scope. Default: rigol.local (its mDNS
#?                        name — see rigol/net/mdns-hook). Any util's -H flag
#?                        takes precedence over this.
#?   XSH_RIGOL_ADB_PORT   adb TCP port on the scope. Default: 55555 (enabled by
#?                        default on DHO800/900; `adb root` needs no password).
#?   XSH_RIGOL_SCPI_PORT  SCPI raw-socket port. Default: 5555.
#?
#? Scalars are exported so sub-processes (the util functions run as such) see
#? them. Arrays are intentionally not used here (Bash can't export them).
#? -----------------------------------------------------------------------------

export XSH_RIGOL_HOST=${XSH_RIGOL_HOST:-rigol.local}
export XSH_RIGOL_ADB_PORT=${XSH_RIGOL_ADB_PORT:-55555}
export XSH_RIGOL_SCPI_PORT=${XSH_RIGOL_SCPI_PORT:-5555}
