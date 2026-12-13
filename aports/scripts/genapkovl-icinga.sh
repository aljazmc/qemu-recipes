#!/bin/sh -e
# genapkovl-icinga.sh - build the boot overlay (apkovl) for the "icinga" profile
# Installed by mkimg.icinga.sh via apkovl
#
# The resulting VM boots straight into Icinga 2 and Grafana, and monitors
# every VM from this repository it finds on the monitoring network (see
# monitoring-agent.sh): each one becomes an Icinga host (variable profile)
# that is pinged and gets the services ssh, load, memory and disk, the last
# three read from its node_exporter. VMs that come up later are added within
# ~10s, and a host follows its VM when the VM's address changes. Nothing has
# to be installed or configured inside the guest.
#
# Icinga 2 writes the states and performance data of its checks to
# VictoriaMetrics, which Grafana reads as a Prometheus data source. There is
# no Icinga Web: it needs Icinga DB, which Alpine doesn't package.
#
# Start QEMU with e.g.:
#
#   mkdir -p ~/icinga-dev
#   qemu-img create -f qcow2 ~/icinga-data.qcow2 4G   # optional, keeps the data
#   qemu-system-x86_64 -enable-kvm -m 2048 -smp 2 \
#       -cdrom iso/alpine-v3.25-icinga-x86_64.iso \
#       -nic user,model=virtio-net-pci,hostfwd=tcp::3000-:3000,hostfwd=tcp::5665-:5665,hostfwd=tcp::2222-:22 \
#       -nic socket,model=virtio-net-pci,mcast=230.0.0.1:1234,localaddr=127.0.0.1 \
#       -virtfs local,path="$HOME/icinga-dev",mount_tag=icinga,security_model=none,id=icinga \
#       -drive file="$HOME/icinga-data.qcow2",if=virtio,format=qcow2
#
# and open http://localhost:3000 (Grafana, admin / admin). The Icinga 2 API is
# at https://localhost:5665/v1 (root / icinga, self-signed certificate).
#
# - The shared directory (/srv/icinga) holds:
#     conf.d/*.conf     your own Icinga 2 objects (hosts, services, commands...)
#     hosts/*.conf      the discovered VMs, one file each, written by the VM
#     dashboards/*.json Grafana dashboards (folder "Shared")
#   Changes are picked up within ~10s (Icinga 2 is reloaded, unless the
#   configuration has an error). An empty directory gets these folders and an
#   example service.
# - A host stays when its VM goes away, and is DOWN then. Delete its file in
#   hosts/ to forget it.
# - Grafana has the dashboard "VMs (Icinga)" (folder qemu-recipes).
# - A blank virtio disk is formatted (ext4, label "icingadata") on first boot
#   and holds the Icinga 2, VictoriaMetrics and Grafana data from then on.
#   Without it they live in RAM and are lost on poweroff.
#
# Build-time settings (environment variables):
#   ICINGA_API_USER         Icinga 2 API user                [root]
#   ICINGA_API_PASSWORD     Icinga 2 API password            [icinga]
#   ICINGA_CHECK_INTERVAL   time between two checks          [30s]
#   METRICS_RETENTION       how long metrics are kept        [15d]
#   GRAFANA_ADMIN_USER      Grafana admin login              [admin]
#   GRAFANA_ADMIN_PASSWORD  Grafana admin password           [admin]

HOSTNAME="${1:-icinga}"

: "${ICINGA_API_USER:=root}"
: "${ICINGA_API_PASSWORD:=icinga}"
: "${ICINGA_CHECK_INTERVAL:=30s}"
: "${METRICS_RETENTION:=15d}"

cleanup() { rm -rf "$tmp"; }
tmp="$(mktemp -d)"
trap cleanup EXIT

makefile() {
	# makefile <owner> <perms> <file>  (content from stdin)
	cat > "$3"
	chown "$1" "$3"
	chmod "$2" "$3"
}

rc_add() {
	# rc_add <service> <runlevel>
	mkdir -p "$tmp"/etc/runlevels/"$2"
	ln -sf /etc/init.d/"$1" "$tmp"/etc/runlevels/"$2"/"$1"
}

# Agents and the monitoring network, shared by all profiles
. "$(dirname "$0")"/monitoring-agent.sh
. "$(dirname "$0")"/monitoring-grafana.sh

mkdir -p "$tmp"/etc
makefile root:root 0644 "$tmp"/etc/hostname <<EOF
$HOSTNAME
EOF

mkdir -p "$tmp"/etc/network
makefile root:root 0644 "$tmp"/etc/network/interfaces <<EOF
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet dhcp
EOF

# --- Packages installed from the boot media at every boot --------------------
mkdir -p "$tmp"/etc/apk
makefile root:root 0644 "$tmp"/etc/apk/world <<EOF
alpine-base
blkid
e2fsprogs
icinga2
icinga2-openrc
monitoring-plugins
openssh
openssh-server-common-openrc
victoria-metrics
victoria-metrics-openrc
EOF

# --- 9p (host shared folder) kernel modules ----------------------------------
mkdir -p "$tmp"/etc/modules-load.d
makefile root:root 0644 "$tmp"/etc/modules-load.d/icinga.conf <<EOF
9pnet_virtio
9p
EOF

# --- Settings shared by the icinga-* services --------------------------------
mkdir -p "$tmp"/etc/conf.d
makefile root:root 0644 "$tmp"/etc/conf.d/icinga-dev <<EOF
# Settings for /etc/init.d/icinga-prep and icinga-discover

SHARE="/srv/icinga"
# virtio-9p mount_tag of the host shared folder (-virtfs ...,mount_tag=icinga)
SHARE_TAG="icinga"
# filesystem label of the persistent data disk
DATA_LABEL="icingadata"
EOF

# Speaks InfluxDB's line protocol to Icinga 2 and Prometheus' API to Grafana
# (also to the one of a grafana VM, so it listens on every interface)
# - latencyOffset: a new state shows up after 5s instead of 30s
# - minStalenessInterval: no gaps, although a retry comes sooner than a check
makefile root:root 0644 "$tmp"/etc/conf.d/victoria-metrics <<EOF
victoriametrics_home=/var/lib/victoria-metrics
victoriametrics_opts="-storageDataPath \$victoriametrics_home -httpListenAddr :8428 -retentionPeriod $METRICS_RETENTION
	-search.latencyOffset 5s -search.minStalenessInterval 2m"
supervisor=supervise-daemon
output_log=/var/log/victoria-metrics.log
error_log=/var/log/victoria-metrics.log
EOF

# --- Icinga 2 --------------------------------------------------------------------
# The packaged icinga2.conf includes features-enabled/ and conf.d/
mkdir -p "$tmp"/etc/icinga2/features-enabled "$tmp"/etc/icinga2/conf.d
ln -s ../features-available/checker.conf "$tmp"/etc/icinga2/features-enabled/checker.conf

# warnings only: the log is kept in RAM
makefile root:root 0644 "$tmp"/etc/icinga2/features-enabled/mainlog.conf <<'EOF'
object FileLogger "main-log" {
  severity = "warning"
  path = LogDir + "/icinga2.log"
}
EOF

# Metrics icinga_value, _warn, _crit (performance data, label metric) and
# icinga_state, _reachable, _acknowledgement... (metadata) in VictoriaMetrics
makefile root:root 0644 "$tmp"/etc/icinga2/features-enabled/influxdb.conf <<'EOF'
object InfluxdbWriter "influxdb" {
  host = "127.0.0.1"
  port = 8428
  database = "icinga2"
  flush_interval = 5s
  enable_send_thresholds = true
  enable_send_metadata = true
  host_template = {
    measurement = "icinga"
    tags = {
      hostname = "$host.name$"
      profile = "$host.vars.profile$"
    }
  }
  service_template = {
    measurement = "icinga"
    tags = {
      hostname = "$host.name$"
      profile = "$host.vars.profile$"
      service = "$service.name$"
    }
  }
}
EOF

makefile root:root 0644 "$tmp"/etc/icinga2/features-enabled/api.conf <<EOF
object ApiListener "api" {
  ticket_salt = TicketSalt
}

object ApiUser "$ICINGA_API_USER" {
  password = "$ICINGA_API_PASSWORD"
  permissions = [ "*" ]
}
EOF

makefile root:root 0644 "$tmp"/etc/icinga2/conf.d/qemu-recipes.conf <<EOF
/* Icinga 2 for qemu-recipes: the VMs on the monitoring network are found by
 * /etc/init.d/icinga-discover, which writes a host for each to
 * /srv/icinga/hosts. Add your own objects in /srv/icinga/conf.d, the shared
 * directory, instead of here.
 */

object IcingaApplication "app" { }

template Host "qemu-recipes-vm" {
  check_command = "hostalive"
  check_interval = $ICINGA_CHECK_INTERVAL
  retry_interval = 10s
  max_check_attempts = 3
}

template Service "qemu-recipes-service" {
  check_interval = $ICINGA_CHECK_INTERVAL
  retry_interval = 10s
  max_check_attempts = 3
}

object HostGroup "qemu-recipes" {
  display_name = "qemu-recipes VMs"
  assign where "qemu-recipes-vm" in host.templates
}

object CheckCommand "node-exporter" {
  command = [ "/usr/local/bin/check_node_exporter" ]
  arguments = {
    "-H" = "\$address\$"
    "-p" = "\$node_exporter_port\$"
    "-m" = "\$node_exporter_mode\$"
    "-w" = "\$node_exporter_warning\$"
    "-c" = "\$node_exporter_critical\$"
  }
  vars.node_exporter_port = 9100
}

apply Service "ssh" {
  import "qemu-recipes-service"
  check_command = "ssh"
  assign where "qemu-recipes-vm" in host.templates
}

// load average per CPU (1m)
apply Service "load" {
  import "qemu-recipes-service"
  check_command = "node-exporter"
  vars.node_exporter_mode = "load"
  vars.node_exporter_warning = 2
  vars.node_exporter_critical = 4
  assign where host.vars.node_exporter_port
}

// memory and disk: percent used
apply Service "memory" {
  import "qemu-recipes-service"
  check_command = "node-exporter"
  vars.node_exporter_mode = "memory"
  vars.node_exporter_warning = 80
  vars.node_exporter_critical = 90
  assign where host.vars.node_exporter_port
}

apply Service "disk" {
  import "qemu-recipes-service"
  check_command = "node-exporter"
  vars.node_exporter_mode = "disk"
  vars.node_exporter_warning = 80
  vars.node_exporter_critical = 90
  assign where host.vars.node_exporter_port
}

// this VM itself, over loopback (it is skipped in the peer list)
object Host "$HOSTNAME" {
  import "qemu-recipes-vm"
  address = "127.0.0.1"
  vars.profile = "icinga"
  vars.node_exporter_port = 9100
}

include_recursive "/srv/icinga/hosts"
include_recursive "/srv/icinga/conf.d"
EOF

mkdir -p "$tmp"/usr/local/bin
makefile root:root 0755 "$tmp"/usr/local/bin/check_node_exporter <<'EOF'
#!/bin/sh
# check_node_exporter - Icinga check plugin: load, memory or disk of a VM, from
# the metrics of its node_exporter
#   -H <address> [-p <port>] -m load|memory|disk -w <warning> -c <critical>
# load is the 1m average per CPU, memory and disk are percent used; disk
# checks the root filesystem (RAM) and every data disk.

port=9100
while getopts H:p:m:w:c: opt; do
	case $opt in
	H) host=$OPTARG ;;
	p) port=$OPTARG ;;
	m) mode=$OPTARG ;;
	w) warn=$OPTARG ;;
	c) crit=$OPTARG ;;
	*) exit 3 ;;
	esac
done
if [ -z "$host" ] || [ -z "$mode" ] || [ -z "$warn" ] || [ -z "$crit" ]; then
	echo "UNKNOWN - usage: check_node_exporter -H <address> [-p <port>] -m load|memory|disk -w <warning> -c <critical>"
	exit 3
fi

if ! metrics=$(wget -q -T 10 -O - "http://$host:$port/metrics" 2>&1); then
	echo "CRITICAL - no answer from node_exporter on $host:$port"
	exit 2
fi

echo "$metrics" | awk -v mode="$mode" -v warn="$warn" -v crit="$crit" '
	function label(name,   s) {
		if (!match($0, name "=\"[^\"]*\"")) return ""
		s = substr($0, RSTART, RLENGTH)
		gsub(/^[^"]*"|"$/, "", s)
		return s
	}
	# result <name> <value> <unit> <perfdata max>
	function result(name, value, unit, max) {
		found = 1
		if (value >= crit) state = 2
		else if (value >= warn && state < 1) state = 1
		text = text sprintf("%s%s %.2f%s", text == "" ? "" : ", ", name, value, unit)
		perf = perf sprintf(" \047%s\047=%.2f%s;%s;%s;0;%s", name, value, unit, warn, crit, max)
	}
	/^node_load1 / { load = $2; has_load = 1 }
	/^node_cpu_seconds_total\{.*mode="idle"/ { cpus++ }
	/^node_memory_MemTotal_bytes / { total = $2 }
	/^node_memory_MemAvailable_bytes / { avail = $2 }
	/^node_filesystem_(size|avail)_bytes\{/ {
		mount = label("mountpoint")
		if (mount != "/" && label("fstype") != "ext4") next
		if (/^node_filesystem_size/) {
			size[mount] = $NF
			# a data disk is mounted several times (bind mounts)
			dev = label("device")
			if (mount == "/" || !(dev in seen)) { seen[dev] = 1; order[++n] = mount }
		} else free[mount] = $NF
	}
	END {
		if (mode == "load" && has_load && cpus)
			result("load1 per CPU", load / cpus, "", "")
		if (mode == "memory" && total)
			result("memory", 100 * (1 - avail / total), "%", 100)
		if (mode == "disk")
			for (i = 1; i <= n; i++)
				if (size[order[i]] > 0)
					result(order[i], 100 * (1 - free[order[i]] / size[order[i]]), "%", 100)
		if (!found) { print "UNKNOWN - no " mode " metrics"; exit 3 }
		split("OK WARNING CRITICAL", names, " ")
		print names[state + 1] " - " text " |" perf
		exit state
	}'
EOF

# --- Grafana -----------------------------------------------------------------------
grafana_setup /srv/icinga/dashboards
makefile root:root 0644 "$tmp"/etc/grafana/provisioning/datasources/icinga.yaml <<EOF
apiVersion: 1
datasources:
  - name: Icinga
    uid: icinga
    type: prometheus
    access: proxy
    url: http://localhost:8428
    isDefault: true
    jsonData:
      timeInterval: $ICINGA_CHECK_INTERVAL
EOF

# --- Service: mount share, prepare data storage, populate share --------------
mkdir -p "$tmp"/etc/init.d
makefile root:root 0755 "$tmp"/etc/init.d/icinga-prep <<'EOF'
#!/sbin/openrc-run

description="Mount the shared directory and prepare Icinga/Grafana storage"

depend() {
	need localmount
	after modules hostname
	before icinga2 victoria-metrics grafana
}

. /etc/conf.d/icinga-dev

mount_share() {
	mountpoint -q "$SHARE" && return 0
	mkdir -p "$SHARE"
	ebegin "Mounting host share '$SHARE_TAG' on $SHARE"
	if mount -t 9p -o trans=virtio,version=9p2000.L,msize=512000 \
			"$SHARE_TAG" "$SHARE" 2>/dev/null; then
		eend 0
	else
		eend 1 "no share found, $SHARE is kept in RAM"
	fi
}

# Use a virtio disk labelled $DATA_LABEL for the data, formatting the first
# blank (no filesystem, no partitions) virtio disk on first boot.
prepare_storage() {
	local dev= d= n= data=/var/lib/monitoring-data

	dev=$(blkid -L "$DATA_LABEL" 2>/dev/null) || dev=
	if [ -z "$dev" ]; then
		for d in /dev/vd?; do
			[ -b "$d" ] || continue
			n=${d#/dev/}
			ls -d /sys/block/"$n"/"$n"?* >/dev/null 2>&1 && continue
			[ -n "$(blkid -p -o value -s TYPE "$d" 2>/dev/null)" ] && continue
			[ -n "$(blkid -p -o value -s PTTYPE "$d" 2>/dev/null)" ] && continue
			ebegin "Formatting blank disk $d for Icinga and Grafana data"
			mkfs.ext4 -q -L "$DATA_LABEL" "$d"
			eend $? || return 1
			dev=$d
			break
		done
	fi

	mkdir -p /var/lib/icinga2 /var/lib/victoria-metrics /var/lib/grafana
	if [ -n "$dev" ] && ! mountpoint -q /var/lib/icinga2; then
		ebegin "Mounting $dev as Icinga and Grafana storage"
		mkdir -p "$data"
		mount -t ext4 "$dev" "$data" \
			&& mkdir -p "$data"/icinga2 "$data"/victoria-metrics "$data"/grafana \
			&& mount --bind "$data"/icinga2 /var/lib/icinga2 \
			&& mount --bind "$data"/victoria-metrics /var/lib/victoria-metrics \
			&& mount --bind "$data"/grafana /var/lib/grafana
		eend $?
	elif [ -z "$dev" ]; then
		ewarn "No persistent disk, Icinga and Grafana data are kept in RAM"
	fi
	mkdir -p /var/lib/grafana/data /var/lib/icinga2/certs
	chown -R icinga:icinga /var/lib/icinga2
	chown -R victoriametrics:victoriametrics /var/lib/victoria-metrics
	chown -R grafana:grafana /var/lib/grafana
}

# The API listener needs a CA and a certificate for this host name.
prepare_certificate() {
	local certs=/var/lib/icinga2/certs ca=/var/lib/icinga2/ca name rc=0
	name=$(hostname)
	[ -s "$certs/$name.crt" ] && return 0
	ebegin "Creating the certificate of the Icinga 2 API"
	{
		{ [ -s "$ca"/ca.crt ] || icinga2 pki new-ca; } \
			&& icinga2 pki new-cert --cn "$name" --key "$certs/$name.key" --csr "$certs/$name.csr" \
			&& icinga2 pki sign-csr --csr "$certs/$name.csr" --cert "$certs/$name.crt" \
			&& cp "$ca"/ca.crt "$certs"/ca.crt \
			&& chown -R icinga:icinga "$certs" "$ca"
	} > /var/log/icinga-prep.log 2>&1 || rc=1
	eend $rc "failed, see /var/log/icinga-prep.log"
}

populate_share() {
	mkdir -p "$SHARE"/conf.d "$SHARE"/hosts "$SHARE"/dashboards
	[ -n "$(ls -A "$SHARE"/conf.d)" ] && return 0
	cat > "$SHARE"/conf.d/example.conf <<-'CONF'
	// Example objects, loaded by Icinga 2 from the shared directory.
	// Edit or add *.conf files here: Icinga 2 reloads them within ~10s. If it
	// doesn't, see /var/log/icinga2/startup.log in the VM for the error.

	// the web server of the VMs that have one on port 80
	apply Service "http" {
	  import "qemu-recipes-service"
	  check_command = "http"
	  assign where host.vars.profile in [ "drupal", "joomla", "lamp", "laravel", "wordpress", "zabbix" ]
	}
	CONF
}

start() {
	mount_share
	prepare_storage || return 1
	prepare_certificate || return 1
	populate_share
}
EOF

# --- Service: add the VMs on the monitoring network as Icinga hosts ----------
makefile root:root 0755 "$tmp"/etc/init.d/icinga-discover <<'EOF'
#!/sbin/openrc-run

description="Add the qemu-recipes VMs found on the monitoring network to Icinga"

supervisor=supervise-daemon
command=/usr/local/bin/icinga-discover
output_log=/var/log/icinga-discover.log
error_log=/var/log/icinga-discover.log
respawn_delay=5
respawn_max=0

depend() {
	need icinga-prep avahi-daemon
	after icinga2
}
EOF

makefile root:root 0755 "$tmp"/usr/local/bin/icinga-discover <<'EOF'
#!/bin/sh
# icinga-discover - every 10s, write an Icinga host for each VM on the
# monitoring network into the shared directory, and reload Icinga 2 when the
# hosts or the objects in the shared directory change.

. /etc/conf.d/icinga-dev

# What the VMs announce ends up in Icinga's configuration language, so only
# plain names, addresses and ports get through.
plain() {
	printf '%s' "$1" | tr -cd 'a-zA-Z0-9._-'
}

# host <name> <ip> <profile> <node_exporter port>
host() {
	cat <<-CONF
	// Written by icinga-discover. Delete this file to forget the VM.
	object Host "$1" {
	  import "qemu-recipes-vm"
	  address = "$2"
	  vars.profile = "$3"
	  vars.node_exporter_port = "$4"
	}
	CONF
}

discover() {
	local own
	own=" $(ip -4 -o addr show | awk '{ split($4, a, "/"); printf "%s ", a[1] }')"
	qemu-recipes-peers | while read -r name ip txt; do
		case $own in *" $ip "*) continue ;; esac
		port='' profile=''
		for kv in $txt; do
			case $kv in
			node_exporter=*) port=$(plain "${kv#*=}") ;;
			profile=*) profile=$(plain "${kv#*=}") ;;
			esac
		done
		name=$(plain "$name") ip=$(plain "$ip")
		[ -n "$name" ] && [ -n "$ip" ] && [ -n "$port" ] || continue
		# another icinga VM: the name is taken by this one
		[ "$name" = "$(hostname)" ] && name="$name-peer"
		file="$SHARE/hosts/$name.conf"
		host "$name" "$ip" "$profile" "$port" > "$file.new"
		if cmp -s "$file.new" "$file"; then
			rm -f "$file.new"
		else
			mv "$file.new" "$file"
			echo "icinga-discover: host $name ($profile, $ip)"
		fi
	done
}

config_sum() {
	find "$SHARE"/hosts "$SHARE"/conf.d -name '*.conf' -type f 2>/dev/null \
		| sort | xargs -r md5sum | md5sum
}

# reload checks the configuration first and leaves Icinga 2 alone on an error
reload() {
	if rc-service -q icinga2 status 2>/dev/null; then
		rc-service icinga2 reload
	else
		# it doesn't start with an error in the shared directory
		rc-service icinga2 zap >/dev/null 2>&1
		rc-service icinga2 start
	fi
}

last_config=$(config_sum)
while :; do
	discover
	config=$(config_sum)
	if [ "$config" != "$last_config" ]; then
		last_config=$config
		echo "icinga-discover: configuration changed, reloading"
		reload || echo "icinga-discover: reload failed, see /var/log/icinga2/startup.log"
	fi
	sleep 10
done
EOF

# --- Monitoring agents (see monitoring-agent.sh) ---------------------------
# VictoriaMetrics answers like Prometheus: a grafana VM adds it as a data source
monitoring_agent icinga icinga_api=5665 prometheus=8428 grafana=3000
monitoring_peers_tool

# --- Enable services ---------------------------------------------------------
for svc in devfs dmesg mdev hwdrivers modloop; do
	rc_add "$svc" sysinit
done
for svc in hwclock modules sysctl hostname bootmisc syslog; do
	rc_add "$svc" boot
done
for svc in networking sshd icinga-prep victoria-metrics icinga2 icinga-discover; do
	rc_add "$svc" default
done
for svc in mount-ro killprocs savecache; do
	rc_add "$svc" shutdown
done

tar -c -C "$tmp" etc usr | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
