#!/bin/bash
#
# clean removes the checkout of aports, the ISOs and the disk, but keeps every
# script of this project in aports/scripts, by name, and the repository's own
# folders. Runs on a copy of the folders in a temporary directory.

repo=$(cd "$(dirname "$0")/../../.." && pwd) || exit 1
work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT

mkdir -p "$work/aports/scripts" "$work/aports/main/zlib" "$work/iso" "$work/tests" "$work/.github/workflows"
cp "$repo"/aports/scripts/*.sh "$work/aports/scripts/"
touch "$work/aports/scripts/mkimage.sh" "$work/iso/alpine-v3.24-node-x86_64.iso" "$work/alpine.qcow2" "$work/tests/smoke-test.sh"
(cd "$work" && "${OVERLAY_SH:-sh}" "$repo/project.sh" clean) > /dev/null 2>&1

for script in "$repo"/aports/scripts/*.sh; do
    [ -e "$work/aports/scripts/$(basename "$script")" ] || { echo "FAIL: clean removed $(basename "$script")" >&2; exit 1; }
done
for gone in aports/scripts/mkimage.sh aports/main iso alpine.qcow2; do
    [ ! -e "$work/$gone" ] || { echo "FAIL: clean kept $gone" >&2; exit 1; }
done
[ -e "$work/tests/smoke-test.sh" ] || { echo "FAIL: clean removed tests/" >&2; exit 1; }
echo PASS
