#!/usr/bin/env python3
"""Resolve previously configured printers even when discovery is empty."""
import json
import re
import sys
from pathlib import Path
from urllib.parse import unquote
from device_uri import cups_device_uri
from match_driver import choose_driver

CACHE = Path("/data/airprint-driver-cache.json")


def read_cache(path=CACHE):
    try:
        data = json.loads(path.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def remember(device, driver, path=CACHE):
    key = cups_device_uri(device)
    data = read_cache(path)
    if data.get(key) == driver:
        return
    data[key] = driver
    temp = path.with_suffix(".tmp")
    temp.write_text(json.dumps(data, ensure_ascii=False))
    temp.replace(path)


def offline_driver(device, listing, path=CACHE):
    key = cups_device_uri(device)
    installed = {line.split()[0] for line in listing.splitlines() if line.split()}
    cached = read_cache(path).get(key)
    if isinstance(cached, str) and cached in installed:
        return cached
    # Never infer a model from a custom display name or an IP address.
    if not key.startswith("dnssd://"):
        return ""
    service = unquote(key[len("dnssd://"):].split("/", 1)[0])
    model = re.split(r"\._[^.]+\._(?:tcp|udp)\.", service, maxsplit=1)
    if len(model) != 2:
        return ""
    return choose_driver(model[0], "", listing)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "resolve":
        print(offline_driver(sys.argv[2], sys.stdin.read()))
    elif len(sys.argv) == 4 and sys.argv[1] == "remember":
        remember(sys.argv[2], sys.argv[3])
    else:
        raise SystemExit("usage: configured_driver.py resolve DEVICE | remember DEVICE DRIVER")
