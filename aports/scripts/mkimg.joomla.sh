# shellcheck shell=sh disable=SC2034,SC2154
# Sourced by aports' mkimage.sh, which sets image_ext etc. and reads the
# variables set here (title, apks, apkovl, output_filename, ...)

profile_joomla() {
    profile_virt
    kernel_flavors="virt"
    # root tmpfs (diskless): up to 75% of RAM instead of 50%, the packages live there
    kernel_cmdline="$kernel_cmdline rootflags=size=75%"
    title="Joomla"
    desc="Self-hosted Joomla development server (Apache, PHP 8.5, MariaDB)"
    profile_abbrev="joomla"
    hostname="joomla"
    apks="$apks
        apache2
        apache2-openrc
        blkid
        e2fsprogs
        mariadb
        mariadb-client
        mariadb-openrc
        openssh
        openssh-server-common-openrc
        php85
        php85-apache2
        php85-ctype
        php85-curl
        php85-dom
        php85-exif
        php85-fileinfo
        php85-gd
        php85-iconv
        php85-intl
        php85-mbstring
        php85-mysqli
        php85-openssl
        php85-pdo
        php85-pdo_mysql
        php85-pecl-apcu
        php85-phar
        php85-posix
        php85-session
        php85-simplexml
        php85-sodium
        php85-tokenizer
        php85-xml
        php85-xmlreader
        php85-xmlwriter
        php85-zip
        php85-zlib
        avahi
        avahi-openrc
        dbus
        dbus-openrc
        prometheus-node-exporter
        prometheus-node-exporter-openrc
        zabbix-agent2
        zabbix-agent2-openrc
    "
    apkovl="aports/scripts/genapkovl-joomla.sh"
    # alpine-<release>-<profile>-<arch>.iso, e.g. alpine-v3.25-joomla-x86_64.iso
    output_filename="alpine-${RELEASE}-${PROFILE}-${ARCH}.${image_ext}"
}
