#!/bin/bash
#
# A word that is not one of its commands gets the usage and exit code 1;
# project.sh never runs it, be it a variable or a program like ls.

repo=$(cd "$(dirname "$0")/../../.." && pwd) || exit 1
output=$(cd "$(mktemp -d)" && "${OVERLAY_SH:-sh}" "$repo/project.sh" ls 2>&1)
status=$?

[ "$status" -eq 1 ] || { echo "FAIL: exit code $status, not 1" >&2; exit 1; }
[ "$output" = "Usage: ./project.sh {start|lint|clean}" ] || { echo "FAIL: it ran ls: $output" >&2; exit 1; }
echo PASS
