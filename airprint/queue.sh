#!/usr/bin/env bash
set -uo pipefail

QUEUE=$1
# Preserve the discovered device ID in Home Assistant; encode only the
# URI passed to the CUPS backend.
DEVICE=$(python3 /device_uri.py "$2") || exit 1
LABEL=$3
LOCATION=$4
DRIVER=$5

lpadmin -p "${QUEUE}" \
	-v "${DEVICE}" \
	-m "${DRIVER}" \
	-D "${LABEL}" \
	-L "${LOCATION}" \
	-o printer-is-shared=true \
	-o printer-error-policy=retry-job \
	-E || exit 1

# Keep a validated driver association across container recreation.
python3 /configured_driver.py remember "$2" "${DRIVER}" || echo "[airprint] could not save driver association for ${QUEUE}"

mkdir -p /var/cache/cups/images
cp /usr/share/airprint/printer.png "/var/cache/cups/images/${QUEUE}.png"
