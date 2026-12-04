# shellcheck shell=bash
#
# Runs a copy of tests/smoke-test.sh in an empty repository folder, so ISO
# images built here make no difference, on a PATH of its own: stand-ins for
# qemu-system-x86_64 (it records its calls in $WORK/qemu-calls), qemu-img
# and curl, and the few programs the smoke test needs before it boots
# anything. Nothing is booted.
#
# source tests/helpers/smoke.sh; stand_ins   sets WORK
# smoke [profile...]                        runs the smoke test

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

stand_ins() {

    local tool
    WORK=$(mktemp -d) || exit 1
    # shellcheck disable=SC2064 # WORK is fixed now
    trap "rm -rf '$WORK'" EXIT
    mkdir -p "$WORK/bin" "$WORK/repo/tests"
    cp "$REPO/tests/smoke-test.sh" "$WORK/repo/tests/"
    export WORK

    # shellcheck disable=SC2016 # the stand-in expands them
    printf '#!/bin/sh\necho "qemu-system-x86_64 $*" >> "$WORK/qemu-calls"\n' > "$WORK/bin/qemu-system-x86_64"
    printf '#!/bin/sh\nexit 0\n' > "$WORK/bin/qemu-img"
    printf '#!/bin/sh\nexit 7\n' > "$WORK/bin/curl"
    chmod +x "$WORK/bin/"*
    for tool in bash dirname ls sort tail; do
        ln -s "$(command -v "$tool")" "$WORK/bin/$tool"
    done

}

# smoke [profile...]: runs the copy of the smoke test, on the PATH above
smoke() {

    PATH="$WORK/bin" bash "$WORK/repo/tests/smoke-test.sh" "$@"

}

# fail <message>: end the test as failed
fail() {

    echo "FAIL: $*" >&2
    exit 1

}
