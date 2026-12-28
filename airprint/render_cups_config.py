#!/usr/bin/env python3
"""Render the CUPS LAN ACL from explicitly trusted routed IPv4 networks."""
import ipaddress
import json
from pathlib import Path
import sys


def render(template, networks):
    if not isinstance(networks, list):
        raise ValueError("trusted_networks must be a list of IPv4 CIDRs")
    allowed = []
    for value in networks:
        if not isinstance(value, str) or "/" not in value:
            raise ValueError("trusted_networks entries must be IPv4 CIDRs, e.g. 192.168.10.0/24")
        network = ipaddress.IPv4Network(value, strict=True)
        if network.prefixlen == 0:
            raise ValueError("trusted_networks must not grant access to all IPv4 addresses")
        if network not in allowed:
            allowed.append(network)
    marker = "<Location />\n  Order allow,deny\n  Allow @LOCAL\n</Location>"
    if template.count(marker) != 1:
        raise ValueError("CUPS root ACL template missing or ambiguous")
    extra = "".join(f"  Allow from {network}\n" for network in allowed)
    return template.replace(marker, marker.replace("</Location>", extra + "</Location>"), 1)


def main():
    if len(sys.argv) != 3:
        raise SystemExit("usage: render_cups_config.py TEMPLATE OPTIONS")
    try:
        template = Path(sys.argv[1]).read_text()
        options = json.loads(Path(sys.argv[2]).read_text())
        networks = options.get("trusted_networks", [])
        result = render(template, networks)
    except (ValueError, OSError, AttributeError) as err:
        print(f"[airprint] invalid CUPS trusted_networks configuration: {err}", file=sys.stderr)
        return 1
    print(result, end="")
    if networks:
        print("[airprint] additional CUPS print networks: " + ", ".join(networks), file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
