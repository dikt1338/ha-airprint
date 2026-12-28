#!/usr/bin/env bash
set -euo pipefail

mkdir -p /data /share/airprint/drivers /tmp/fixtures
printf '{"drivers":[],"printers":[]}\n' >/data/options.json
arch=$(dpkg --print-architecture)

if [[ "$arch" = amd64 ]]; then
    dpkg --print-foreign-architectures | grep -qx i386
    dpkg-query -W -f='${db:Status-Status}\n' libcups2:i386 | grep -qx installed
    legacy_arch=i386
else
    legacy_arch="$arch"
fi

make_deb() {
    local package=$1 package_arch=$2 target=$3 script=$4
    local dir="/tmp/fixtures/$package-$package_arch"
    mkdir -p "$dir/DEBIAN"
    printf 'Package: %s\nVersion: 1.0\nArchitecture: %s\nMaintainer: AirPrint Test <test@example.invalid>\nDescription: Synthetic driver fixture\n' "$package" "$package_arch" > "$dir/DEBIAN/control"
    printf '#!/bin/sh\nset -e\n%s\n' "$script" > "$dir/DEBIAN/postinst"
    chmod 755 "$dir/DEBIAN/postinst"
    dpkg-deb --build "$dir" "$target"
}

# Alphabetically, the CUPS wrapper is first. It fails unless LPR is configured.
make_deb fixture-lpr "$legacy_arch" /tmp/fixtures/legacy.deb 'touch /tmp/lpr-configured'
make_deb fixture-cupswrapper all /share/airprint/drivers/a-wrapper.deb 'test -f /tmp/lpr-configured; /etc/init.d/cups restart; touch /tmp/wrapper-configured'
tar czf /share/airprint/drivers/z-package.tar.gz -C /tmp/fixtures legacy.deb

/drivers.sh
test -f /tmp/lpr-configured
test -f /tmp/wrapper-configured
dpkg-query -W -f='${db:Status-Status}\n' fixture-cupswrapper | grep -qx installed
if pgrep -x cupsd; then
    echo "Vendor script started a CUPS daemon unexpectedly" >&2
    exit 1
fi

# Idempotency: a subsequent run is safe and does not start CUPS.
/drivers.sh
test -f /tmp/wrapper-configured

echo "Driver install smoke test passed on $arch"
