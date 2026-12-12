#!/bin/bash
#
# drupal-prep fills an empty webroot from the bundled tarball, whether Drupal
# is at its top (up to Drupal 11) or in web/ (since Drupal 12), and finds the
# docroot. It runs here with its paths in $WORK and OpenRC stood in for.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

overlay drupal || fail "the generator failed"

for docroot in . web; do
    root=$WORK/layout-$docroot
    mkdir -p "$root/drupal-x/$docroot/core/lib" "$root/drupal-x/$docroot/sites/default" "$root/webroot"
    echo '<?php' > "$root/drupal-x/$docroot/core/lib/Drupal.php"
    echo '<?php' > "$root/drupal-x/$docroot/sites/default/default.settings.php"
    tar -czf "$root/drupal.tar.gz" -C "$root" drupal-x
    echo "$(id -un):$(id -gn)" > "$root/owner"

    sed "s#^\. /etc/conf.d/drupal#. '$WORK/drupal/overlay/etc/conf.d/drupal'; WEBROOT='$root/webroot'#
        s#/usr/share/drupal/drupal.tar.gz#$root/drupal.tar.gz#
        s#/run/drupal-owner#$root/owner#" \
        "$WORK/drupal/overlay/etc/init.d/drupal-prep" > "$root/drupal-prep"
    cat > "$root/run" <<RUN
ebegin() { :; }
ewarn() { echo "\$*"; }
eend() { return "\$1"; }
mountpoint() { return 0; }
. "$root/drupal-prep"
populate_webroot || exit 1
find_docroot > "$root/docroot"
RUN
    sh "$root/run" > "$root/log" 2>&1 || fail "layout $docroot: not installed: $(cat "$root/log")"
    [ "$(realpath "$(cat "$root/docroot")")" = "$(realpath "$root/webroot/$docroot")" ] \
        || fail "layout $docroot: served from $(cat "$root/docroot")"
    grep -q 'qemu-recipes: managed' "$root/webroot/$docroot/sites/default/settings.php" \
        || fail "layout $docroot: no settings.php"
done
echo PASS
