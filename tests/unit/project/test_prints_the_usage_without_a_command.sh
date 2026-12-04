#!/bin/bash
#
# Without a command, project.sh prints its usage and exits with 1.

repo=$(cd "$(dirname "$0")/../../.." && pwd) || exit 1
output=$(cd "$(mktemp -d)" && "${OVERLAY_SH:-sh}" "$repo/project.sh" 2>&1)
status=$?

[ "$status" -eq 1 ] || { echo "FAIL: exit code $status, not 1" >&2; exit 1; }
[ "$output" = "Usage: ./project.sh {start|lint|clean}" ] || { echo "FAIL: it said: $output" >&2; exit 1; }
echo PASS
