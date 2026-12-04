# shellcheck shell=bash
#
# Builds the boot overlays (apkovl) of aports/scripts/genapkovl-*.sh on any
# Linux, offline: chown is stood in for (the files would belong to root in
# the Alpine build), and so is wget, which answers grafana.com's API for the
# Grafana Zabbix plugin with a small fake one and fails every other download,
# as offline. The generators then bundle no WordPress, Drupal, Joomla or
# npm package, and say so, as they would without a network.
#
# source tests/helpers/overlay.sh; stand_ins       sets WORK and PATH
# overlay <profile> [hostname]   builds it in $WORK/<profile>, extracted into
#                                $WORK/<profile>/overlay; the generator's
#                                output goes to $WORK/<profile>/log

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
SCRIPTS=$REPO/aports/scripts
# the profiles of the smoke test, one generator each
# shellcheck disable=SC2034 # for the tests that source this
PROFILES=$(sed -n 's/^PROFILES="\(.*\)"$/\1/p' "$REPO/tests/smoke-test.sh")

stand_ins() {

    WORK=$(mktemp -d) || exit 1
    # shellcheck disable=SC2064 # WORK is fixed now
    trap "rm -rf '$WORK'" EXIT
    mkdir "$WORK/bin" "$WORK/plugin"
    export WORK

    printf '#!/bin/sh\nexit 0\n' > "$WORK/bin/chown"
    printf '#!/bin/sh\nexit 1\n' > "$WORK/bin/curl"

    # the fake plugin, and its checksum for the API to give
    mkdir -p "$WORK/plugin/alexanderzobnin-zabbix-app"
    echo '{"id": "alexanderzobnin-zabbix-app"}' > "$WORK/plugin/alexanderzobnin-zabbix-app/plugin.json"
    (cd "$WORK/plugin" && python3 -c 'import sys, zipfile
with zipfile.ZipFile("plugin.zip", "w") as z:
    z.write("alexanderzobnin-zabbix-app/plugin.json")')
    sha256sum "$WORK/plugin/plugin.zip" | cut -d' ' -f1 > "$WORK/plugin/sha256"

    cat > "$WORK/bin/wget" <<'WGET'
#!/bin/sh
out=-
while [ $# -gt 1 ]; do
    case $1 in
        -O) out=$2; shift 2 ;;
        *) shift ;;
    esac
done
api=https://grafana.com/api/plugins/alexanderzobnin-zabbix-app
case $1 in
    "$api") body=$(printf '{\n  "version": "9.9.9"\n}\n') ;;
    "$api/versions/9.9.9") body=$(printf '{\n  "packages": {\n    "linux-amd64": {\n      "sha256": "%s"\n    }\n  }\n}\n' "$(cat "$WORK/plugin/sha256")") ;;
    "$api/versions/9.9.9/download?os=linux&arch=amd64") cp "$WORK/plugin/plugin.zip" "$out"; exit 0 ;;
    *) exit 4 ;;
esac
if [ "$out" = - ]; then echo "$body"; else echo "$body" > "$out"; fi
WGET
    chmod +x "$WORK/bin/"*
    PATH="$WORK/bin:$PATH"

}

# overlay <profile> [hostname]: builds and extracts the overlay of a profile,
# with sh -e as their first line asks; OVERLAY_SH=bash, for kcov, which
# follows bash only
overlay() {

    local profile=$1 hostname=${2:-$1}
    mkdir -p "$WORK/$profile/overlay"
    (cd "$WORK/$profile" && "${OVERLAY_SH:-sh}" -e "$SCRIPTS/genapkovl-$profile.sh" "$hostname") > "$WORK/$profile/log" 2>&1 || return 1
    tar -xzf "$WORK/$profile/$hostname.apkovl.tar.gz" -C "$WORK/$profile/overlay"

}

# fail <message>: end the test as failed
fail() {

    echo "FAIL: $*" >&2
    exit 1

}
