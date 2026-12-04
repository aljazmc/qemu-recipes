# shellcheck shell=bash
#
# A throwaway git repository for the tests of .github/test_per_fix.sh:
#
# source tests/helpers/history.sh; history   sets WORK, a repository with the
# check in .github/; commit <date> <subject> [file...] adds a commit there.

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

history() {

    WORK=$(mktemp -d) || exit 1
    # shellcheck disable=SC2064 # WORK is fixed now
    trap "rm -rf '$WORK'" EXIT
    mkdir "$WORK/.github"
    cp "$REPO/.github/test_per_fix.sh" "$WORK/.github/"
    git -C "$WORK" init -q -b main
    git -C "$WORK" config user.name test
    git -C "$WORK" config user.email test@example.com

}

# commit <date> <subject> [file...]: changes the files (lib/x.sh if none);
# the date is at noon unless it has a time, e.g. "2026-12-04 00:01"
commit() {

    local date=$1 subject=$2 file
    [[ "$date" == *" "* ]] || date="$date 12:00"
    shift 2
    [ $# -gt 0 ] || set -- lib/x.sh
    for file in "$@"; do
        mkdir -p "$WORK/$(dirname "$file")"
        echo "$subject" >> "$WORK/$file"
        git -C "$WORK" add "$file"
    done
    GIT_AUTHOR_DATE="$date" GIT_COMMITTER_DATE="$date" \
        git -C "$WORK" commit -q -m "$subject"

}

# fail <message>: end the test as failed
fail() {

    echo "FAIL: $*" >&2
    exit 1

}
