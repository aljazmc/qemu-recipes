#!/bin/bash
#
# Run every test, tests/**/test_*.sh, under kcov and print how much of the
# scripts given they reach, file by file; in CI also in the job summary. The
# HTML report is coverage/merged/index.html. Needs kcov, the package of Debian
# and Ubuntu, and python3.
#
# .github/coverage.sh <path>...   the scripts to measure, e.g. lib project.sh

cd "$(dirname "$0")/.." || exit 1
if [ $# -eq 0 ]; then
    echo "usage: coverage.sh <path>..." >&2
    exit 1
fi
if ! command -v kcov > /dev/null; then
    echo "coverage.sh needs kcov: apt-get install kcov" >&2
    exit 1
fi

# a pattern a path of the scripts has to contain: a folder ends with /
include=
for path in "$@"; do
    [ -d "$path" ] && path=${path%/}/
    include+="${include:+,}$PWD/$path"
done

rm -rf coverage/runs coverage/merged
mkdir -p coverage/runs
status=0
count=0
while IFS= read -r test; do
    count=$((count + 1))
    # kcov runs the test itself, as a bash script, so it has to be executable
    if ! kcov --include-pattern="$include" "$PWD/coverage/runs/$count" "$test" > /dev/null 2>&1; then
        echo "FAIL: $test" >&2
        status=1
    fi
done < <(find tests -name 'test_*.sh' -type f | sort)
kcov --merge "$PWD/coverage/merged" "$PWD"/coverage/runs/* > /dev/null

python3 - "$PWD" coverage/merged/kcov-merged/coverage.json <<'PYTHON' | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
import json, sys
root, report = sys.argv[1] + "/", json.load(open(sys.argv[2]))
print("| File | Lines | Covered | Coverage |\n| --- | ---: | ---: | ---: |")
for f in sorted(report["files"], key=lambda f: f["file"]):
    print(f"| {f['file'].replace(root, '')} | {f['total_lines']} | {f['covered_lines']} | {f['percent_covered']} % |")
print(f"| **Total** | {report['total_lines']} | {report['covered_lines']} | **{report['percent_covered']} %** |")
PYTHON
exit "$status"
