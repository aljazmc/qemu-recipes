# shellcheck shell=sh disable=SC2034,SC2154
# Sourced by aports' mkimage.sh, which sets image_ext etc. and reads the
# variables set here (title, apks, apkovl, output_filename, ...)

profile_node() {
    profile_virt
    kernel_flavors="virt"
    # root tmpfs (diskless): up to 75% of RAM instead of 50%, the packages live there
    kernel_cmdline="$kernel_cmdline rootflags=size=75%"
    title="Node"
    desc="Self-hosted Node.js development server (Node.js, PostgreSQL 19)"
    profile_abbrev="node"
    hostname="node"
    apks="$apks
        blkid
        e2fsprogs
        nodejs
        npm
        openssh
        openssh-server-common-openrc
        postgresql19
        postgresql19-client
        postgresql19-openrc
        postgresql-common
        postgresql-common-openrc
        avahi
        avahi-openrc
        dbus
        dbus-openrc
        prometheus-node-exporter
        prometheus-node-exporter-openrc
        zabbix-agent2
        zabbix-agent2-openrc
    "
    apkovl="aports/scripts/genapkovl-node.sh"
    # alpine-<release>-<profile>-<arch>.iso, e.g. alpine-v3.25-node-x86_64.iso
    output_filename="alpine-${RELEASE}-${PROFILE}-${ARCH}.${image_ext}"
}
