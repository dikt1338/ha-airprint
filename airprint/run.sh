#!/usr/bin/env bash
set -euo pipefail

OPTIONS=/data/options.json
QUEUES=/tmp/airprint-queues
STATUS_DIR=/srv

CHILDREN=()
DBUS_PID=""
AVAHI_STARTED=0

shutdown() {
    trap '' TERM INT
    echo "[airprint] stopping services"
    if (( ${#CHILDREN[@]} )); then
        kill -TERM "${CHILDREN[@]}" 2>/dev/null || true
        for pid in "${CHILDREN[@]}"; do wait "$pid" 2>/dev/null || true; done
    fi
    if (( AVAHI_STARTED )); then avahi-daemon --kill 2>/dev/null || true; fi
    if [[ -n "$DBUS_PID" ]]; then kill -TERM "$DBUS_PID" 2>/dev/null || true; fi
    exit 0
}
trap shutdown TERM INT

# Do not install legacy packages while the supervised CUPS daemon is running.
pkill -x cupsd 2>/dev/null && sleep 2
rm -f /run/cups/cupsd.pid
/drivers.sh &
CHILDREN=("$!")
wait "${CHILDREN[0]}"
CHILDREN=()
# Some vendor scripts start CUPS directly; stop any temporary daemon before
# launching the single supervised instance.
pkill -x cupsd 2>/dev/null && sleep 2
rm -f /run/cups/cupsd.pid

python3 /render_cups_config.py /usr/share/airprint/cupsd.conf "$OPTIONS" > /etc/cups/cupsd.conf
chmod 0644 /etc/cups/cupsd.conf
cupsd -t

if grep -q '^SystemGroup' /etc/cups/cups-files.conf 2>/dev/null; then
	sed -i 's/^SystemGroup.*/SystemGroup root lpadmin/' /etc/cups/cups-files.conf
else
	echo 'SystemGroup root lpadmin' >> /etc/cups/cups-files.conf
fi

mkdir -p /run/dbus
rm -f /run/dbus/pid
DBUS_PID=$(dbus-daemon --system --fork --print-pid=1)

avahi-daemon --daemonize --no-chroot
AVAHI_STARTED=1

cupsd -f &
CUPSD_PID=$!
CHILDREN+=("$CUPSD_PID")

for _ in $(seq 1 60); do
	if lpstat -r 2>/dev/null | grep -q "is running"; then
		break
	fi
	sleep 1
done

if ! lpstat -r 2>/dev/null | grep -q "is running"; then
	echo "[airprint] cupsd failed to start"
	exit 1
fi

mkdir -p "${STATUS_DIR}"
echo '{"printers":[],"discovered":[],"slug":""}' > "${STATUS_DIR}/status.json"
: > "${QUEUES}"

COUNT=$(jq '.printers | length' "${OPTIONS}")
if [ "${COUNT}" -eq 0 ]; then
	echo "[airprint] no printers configured yet — add one in Home Assistant"
fi

FOUND=$(/discover.sh)

for i in $(seq 0 $((COUNT - 1))); do
	NAME=$(jq -r ".printers[${i}].name" "${OPTIONS}")
	DEVICE=$(jq -r ".printers[${i}].device // \"\"" "${OPTIONS}")
	LOCATION=$(jq -r ".printers[${i}].location // \"\"" "${OPTIONS}")
	PRINTER_ICON=$(jq -r ".printers[${i}].icon // \"\"" "${OPTIONS}")

	QUEUE=$(printf '%s' "${NAME}" | tr -cs 'A-Za-z0-9_-' '_' | sed -e 's/^_*//' -e 's/_*$//')
	if [ -z "${QUEUE}" ]; then
		echo "[airprint] skipping printer ${i}: the name needs letters or numbers"
		continue
	fi

	SUFFIX=2
	BASE="${QUEUE}"
	while cut -f1 "${QUEUES}" | grep -qxF "${QUEUE}"; do
		QUEUE="${BASE}_${SUFFIX}"
		SUFFIX=$((SUFFIX + 1))
	done

	if [ -z "${DEVICE}" ]; then
		DEVICE=$(printf '%s' "${FOUND}" | jq -r '.[0].device // ""')
	elif ! printf '%s' "${DEVICE}" | grep -q '://'; then
		DEVICE="socket://${DEVICE}"
	fi

	if [ -z "${DEVICE}" ]; then
		echo "[airprint] skipping ${NAME}: no printer found on the network"
		continue
	fi

	DRIVER=$(printf '%s' "${FOUND}" | jq -r --arg d "${DEVICE}" '.[] | select(.device == $d) | .driver // ""' | head -1)

	if [ -z "${DRIVER}" ]; then
		DRIVER=$(lpinfo -m 2>/dev/null | python3 /configured_driver.py resolve "${DEVICE}" || true)
		[ -z "${DRIVER}" ] || echo "[airprint] ${NAME}: using installed driver without discovery"
	fi

	if [ -z "${PRINTER_ICON}" ]; then
		LABEL="${NAME}"
	else
		LABEL="${PRINTER_ICON} ${NAME}"
	fi

	if [ -z "${DRIVER}" ]; then
		echo "[airprint] ${NAME}: no driver matched yet (printer may be offline) - will keep trying"
		printf '%s\t%s\t%s\t%s\t%s\n' "${QUEUE}" "${DEVICE}" "${LABEL}" "${LOCATION}" "" >> "${QUEUES}"
		continue
	fi

	echo "[airprint] ${NAME}: driver ${DRIVER}"

	if ! /queue.sh "${QUEUE}" "${DEVICE}" "${LABEL}" "${LOCATION}" "${DRIVER}"; then
		echo "[airprint] ${NAME}: could not create the print queue - will keep trying"
		printf '%s\t%s\t%s\t%s\t%s\n' "${QUEUE}" "${DEVICE}" "${LABEL}" "${LOCATION}" "" >> "${QUEUES}"
		continue
	fi

	printf '%s\t%s\t%s\t%s\t%s\n' "${QUEUE}" "${DEVICE}" "${LABEL}" "${LOCATION}" "${DRIVER}" >> "${QUEUES}"
	echo "[airprint] ${LABEL} -> ${DEVICE}"
done

# Sharing is enabled in cupsd.conf and queue.sh. Do not use cupsctl here:
# it can regenerate location ACLs and discard the explicitly trusted CIDRs.

/monitor.sh &
CHILDREN+=("$!")
python3 -m http.server 8099 --directory /srv --bind 0.0.0.0 >/dev/null 2>&1 &
CHILDREN+=("$!")
avahi-publish -s "AirPrint add-on" _airprint-status._tcp 8099 >/dev/null 2>&1 &
CHILDREN+=("$!")

wait "${CUPSD_PID}"
