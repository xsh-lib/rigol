#!/bin/bash
#
# Tests for xsh-lib/rigol. Plain assertions, no external framework (mirrors
# xsh-lib/core/test.sh). Runs under bash and zsh.
#
# These are static checks only — they do NOT touch a real scope (CI has none).
# They verify the library loads, every utility is listed, and each utility's
# argument parsing rejects bad input / prints help metadata.
#
# Usage:
#   xsh load xsh-lib/core <user>/rigol   # one-time
#   bash test.sh                         # or: zsh test.sh
#

# Make `xsh` available as a function when run as a child process (see
# xsh-lib/git/test.sh for the rationale).
if ! type xsh 2>/dev/null | grep -q 'function'; then
    # shellcheck source=/dev/null
    . ~/.xshrc
fi

set -e -o pipefail

__dir=$(cd "$(dirname "$0")" && pwd)
__lib=$(awk -F= '/^name=/{print $2; exit}' "$__dir/xsh.lib")
[ -n "$__lib" ] || { echo "test.sh: could not read library name from xsh.lib" >&2; exit 1; }

xsh log info "xsh list ${__lib}/"
xsh list "${__lib}/*" >/dev/null

# Every utility must be listable and expose help metadata.
for util in adb/connect ui/panel ui/ime-install net/mdns-hook scpi/send; do
    xsh log info "help: ${__lib}/${util}"
    xsh help "${__lib}/${util}" >/dev/null
done

# Argument validation: unknown option must fail (non-zero).
if xsh "${__lib}/ui/panel" --nope >/dev/null 2>&1; then
    echo "test.sh: ui/panel accepted an unknown option" >&2
    exit 1
fi

# scpi/send with no command must fail.
if xsh "${__lib}/scpi/send" >/dev/null 2>&1; then
    echo "test.sh: scpi/send accepted zero commands" >&2
    exit 1
fi

# ime-install with a missing APK path must fail.
if xsh "${__lib}/ui/ime-install" /no/such/file.apk >/dev/null 2>&1; then
    echo "test.sh: ui/ime-install accepted a nonexistent APK" >&2
    exit 1
fi

xsh log info "all rigol tests passed"
