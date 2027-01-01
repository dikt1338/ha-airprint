FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN if [ "$(dpkg --print-architecture)" = amd64 ]; then dpkg --add-architecture i386; fi \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      a2ps \
      avahi-daemon \
      avahi-utils \
      ca-certificates \
      cups \
      cups-bsd \
      cups-client \
      cups-filters \
      curl \
      dbus \
      jq \
      file \
      ghostscript \
      python3 \
      procps \
      snmp \
 && apt-get install -y --no-install-recommends \
      printer-driver-all \
      printer-driver-brlaser \
      printer-driver-cups-pdf \
      openprinting-ppds \
      foomatic-db-compressed-ppds \
 && apt-get install -y --no-install-recommends \
      libcupsimage2 \
      libgtk-3-0 \
      libjpeg62-turbo \
      libjbig0 \
      libgcrypt20 \
      lsb-release \
 && if [ "$(dpkg --print-architecture)" = amd64 ]; then \
      apt-get install -y --no-install-recommends libc6:i386 libstdc++6:i386 libcups2:i386 libcupsimage2:i386; \
    fi \
 && mkdir -p /var/spool/lpd \
 && printf '#!/bin/sh\nexit 101\n' > /usr/sbin/policy-rc.d \
 && chmod 755 /usr/sbin/policy-rc.d \
 && dpkg-divert --local --rename --add /etc/init.d/cups \
 && printf '#!/bin/sh\n# CUPS is supervised by /run.sh, not SysV init.\nexit 0\n' > /etc/init.d/cups \
 && chmod 755 /etc/init.d/cups \
 && rm -rf /var/lib/apt/lists/*

COPY cupsd.conf /etc/cups/cupsd.conf
COPY cupsd.conf /usr/share/airprint/cupsd.conf
COPY avahi-daemon.conf /etc/avahi/avahi-daemon.conf
COPY printer.png /usr/share/airprint/printer.png
COPY run.sh /run.sh
COPY monitor.sh /monitor.sh
COPY drivers.sh /drivers.sh
COPY discover.sh /discover.sh
COPY match_driver.py /match_driver.py
COPY configured_driver.py /configured_driver.py
COPY render_cups_config.py /render_cups_config.py
COPY device_uri.py /device_uri.py
COPY queue.sh /queue.sh
RUN chmod +x /run.sh /monitor.sh /drivers.sh /discover.sh /queue.sh

CMD ["/run.sh"]
