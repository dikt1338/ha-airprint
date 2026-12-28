#!/usr/bin/env python3
"""Convert avahi-browse's escaped service names to CUPS DNS-SD URIs."""
import re
import sys
from urllib.parse import quote_from_bytes


def cups_device_uri(uri):
    if not uri.startswith("dnssd://"):
        return uri
    authority, separator, path = uri[len("dnssd://"):].partition("/")
    if "\\" in authority:
        # avahi-browse -p uses decimal byte escapes, e.g. \032 for a space.
        raw = authority.encode("utf-8")

        def unescape(match):
            value = match.group(1)
            if len(value) == 3 and value.isdigit():
                number = int(value)
                if number > 255:
                    raise ValueError("Invalid Avahi byte escape")
                return bytes([number])
            return value

        raw = re.sub(rb"\\([0-9]{3}|.)", unescape, raw)
        authority = quote_from_bytes(raw, safe="-._~")
    else:
        # Already percent-encoded CUPS URIs must not be encoded a second time.
        authority = re.sub(r"%(?![0-9A-Fa-f]{2})", "%25", authority)
        authority = quote_from_bytes(authority.encode("utf-8"), safe="-._~%")
    return "dnssd://" + authority + separator + path


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: device_uri.py DEVICE_URI")
    print(cups_device_uri(sys.argv[1]))
