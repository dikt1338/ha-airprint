#!/usr/bin/env python3
"""Conservative fallback for legacy CUPS PPDs with missing device IDs."""
import re
import sys


def words(value):
    tokens = re.findall(r"[a-z0-9]+", value.casefold())
    while tokens and tokens[-1] in {"series", "cups", "printer"}:
        tokens.pop()
    return tokens


def normalized(value):
    return "".join(words(value))


def choose_driver(model, device_id, listing):
    query = normalized(model)
    if not query:
        return ""

    match = re.search(r"(?:^|;)(?:MFG|MANUFACTURER):([^;]+)", device_id, re.I)
    maker = words(match.group(1)) if match else []
    # The first word covers labels such as "Brother Industries, Ltd.".
    prefixes = {"".join(maker), maker[0]} if maker else set()
    prefixes.discard("")
    qualified = {query}
    if prefixes and not any(query.startswith(p) for p in prefixes):
        qualified.update(p + query for p in prefixes)

    exact, inferred = [], []
    for line in listing.splitlines():
        fields = line.strip().split(maxsplit=1)
        if len(fields) != 2:
            continue
        uri, description = fields
        tokens = words(description)
        candidate = "".join(tokens)
        if candidate in qualified:
            exact.append((uri, candidate))
        elif (
            not maker
            and len(tokens) > 1
            and len(query) >= 4
            and any(c.isalpha() for c in query)
            and any(c.isdigit() for c in query)
            and "".join(tokens[1:]) == query
        ):
            inferred.append((uri, candidate))

    # Duplicate PPDs for the same normalized model are OK; different vendors
    # or ambiguous models are not. Never perform a substring model match.
    for matches in (exact, inferred):
        if matches:
            if len({candidate for _, candidate in matches}) != 1:
                return ""
            return matches[0][0]
    return ""


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: match_driver.py MODEL DEVICE_ID")
    print(choose_driver(sys.argv[1], sys.argv[2], sys.stdin.read()))
