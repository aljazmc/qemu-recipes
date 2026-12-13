#!/bin/bash
#
# check_node_exporter, the Icinga check plugin of the icinga profile, turns the
# metrics of node_exporter into a state (its exit status), a text and
# performance data. wget is stood in for and gives the metrics in $WORK/metrics.

# shellcheck source=tests/helpers/overlay.sh
source "$(dirname "$0")/../../helpers/overlay.sh"
stand_ins

overlay icinga || fail "the generator failed: $(tail -n 3 "$WORK/icinga/log")"
plugin=$WORK/icinga/overlay/usr/local/bin/check_node_exporter

cat > "$WORK/metrics" <<'METRICS'
node_cpu_seconds_total{cpu="0",mode="idle"} 100
node_cpu_seconds_total{cpu="0",mode="user"} 5
node_cpu_seconds_total{cpu="1",mode="idle"} 100
node_filesystem_avail_bytes{device="/dev/vda",fstype="ext4",mountpoint="/data"} 5e+08
node_filesystem_avail_bytes{device="/dev/vda",fstype="ext4",mountpoint="/var/lib/db"} 5e+08
node_filesystem_avail_bytes{device="tmpfs",fstype="tmpfs",mountpoint="/"} 9e+08
node_filesystem_avail_bytes{device="tmpfs",fstype="tmpfs",mountpoint="/run"} 0
node_filesystem_size_bytes{device="/dev/vda",fstype="ext4",mountpoint="/data"} 1e+09
node_filesystem_size_bytes{device="/dev/vda",fstype="ext4",mountpoint="/var/lib/db"} 1e+09
node_filesystem_size_bytes{device="tmpfs",fstype="tmpfs",mountpoint="/"} 1e+09
node_filesystem_size_bytes{device="tmpfs",fstype="tmpfs",mountpoint="/run"} 1e+06
node_load1 3
node_memory_MemAvailable_bytes 2.5e+08
node_memory_MemTotal_bytes 1e+09
METRICS
# shellcheck disable=SC2016 # the stand-in expands it
printf '#!/bin/sh\ncat "$WORK/metrics" 2> /dev/null\n' > "$WORK/bin/wget"

# check <exit status> <text> <mode> <warning> <critical>
check() {

    local status=0 output
    output=$("$plugin" -H 192.0.2.1 -m "$3" -w "$4" -c "$5") || status=$?
    [ "$status" -eq "$1" ] || fail "$3 -w $4 -c $5: exit status $status, not $1: $output"
    [[ "$output" == *"$2"* ]] || fail "$3 -w $4 -c $5: no '$2' in: $output"

}

check 0 "OK - load1 per CPU 1.50 | 'load1 per CPU'=1.50;2;4;0;" load 2 4
check 1 "WARNING - memory 75.00% | 'memory'=75.00%;70;90;0;100" memory 70 90
check 2 "CRITICAL - memory 75.00%" memory 50 70
# the root filesystem and each data disk once, but no other tmpfs
check 0 "OK - /data 50.00%, / 10.00% | '/data'=50.00%;80;90;0;100 '/'=10.00%;80;90;0;100" disk 80 90
check 1 "WARNING - /data 50.00%" disk 40 90

rm "$WORK/metrics"
check 2 "CRITICAL - no answer from node_exporter on 192.0.2.1:9100" load 2 4
echo "node_load1 3" > "$WORK/metrics"
check 3 "UNKNOWN - no memory metrics" memory 80 90
echo PASS
