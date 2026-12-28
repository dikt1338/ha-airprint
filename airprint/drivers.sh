#!/usr/bin/env bash
set -uo pipefail

OPTIONS=/data/options.json
DRIVERS=/share/airprint/drivers
WORK=/tmp/airprint-drivers
CACHE="$DRIVERS/.cache"
ARCH=$(dpkg --print-architecture)

mkdir -p "$DRIVERS" "$WORK" "$CACHE" /var/spool/lpd
shopt -s nullglob
sources=()

# Only run before the supervised CUPS daemon is started.
if pgrep -x cupsd >/dev/null 2>&1; then
    echo "[airprint] refusing driver installation while CUPS is running"
    exit 1
fi

# URLs in the add-on options are global; preserve the integration's existing
# per-printer single URL. Cache by URL, separate from manually supplied files.
while IFS= read -r url; do
    [ -n "$url" ] || continue
    name="${url%%\?*}"
    name="${name##*/}"
    case "$name" in
      *.deb|*.ppd|*.ppd.gz|*.tar.gz|*.tgz) ;;
      *) echo "[airprint] unsupported driver URL filename"; continue ;;
    esac
    hash=$(printf '%s' "$url" | sha256sum | cut -d' ' -f1)
    mkdir -p "$CACHE/$hash"
    file="$CACHE/$hash/$name"
    if [ ! -s "$file" ]; then
        echo "[airprint] downloading $name"
        if ! curl --proto '=http,https' --proto-redir '=http,https' -fsSL --retry 2 --connect-timeout 15 --max-time 300 -o "$file.part" -- "$url"; then
            echo "[airprint] download failed: $name"
            rm -f "$file.part"
            continue
        fi
        mv "$file.part" "$file"
    fi
    sources+=("$file")
done < <(jq -r '[(.drivers // [])[], (.printers // [])[].driver] | map(select(type == "string" and length > 0)) | unique | .[]' "$OPTIONS")

sources+=("$DRIVERS"/*.deb "$DRIVERS"/*.tar.gz "$DRIVERS"/*.tgz "$DRIVERS"/*.ppd "$DRIVERS"/*.ppd.gz)
packages=()
ppds=()
for file in "${sources[@]}"; do
    case "$file" in
      *.deb) packages+=("$file") ;;
      *.ppd|*.ppd.gz) ppds+=("$file") ;;
      *.tar.gz|*.tgz)
        key=$(printf '%s' "$file" | sha256sum | cut -d' ' -f1)
        dir="$WORK/$key"
        rm -rf "$dir"
        mkdir -p "$dir"
        echo "[airprint] unpacking ${file##*/}"
        if tar xzf "$file" --no-same-owner --no-same-permissions -C "$dir"; then
            while IFS= read -r -d '' pkg; do packages+=("$pkg"); done < <(find "$dir" -type f -name '*.deb' -print0)
        else
            echo "[airprint] unable to unpack ${file##*/}"
        fi
        ;;
    esac
done

# Read package metadata, not filename conventions. Prefer native over foreign
# architecture when a vendor archive ships both, and keep the newest version.
declare -A chosen=() ranks=() versions=()
for pkg in "${packages[@]}"; do
    name=$(dpkg-deb -f "$pkg" Package) || continue
    arch=$(dpkg-deb -f "$pkg" Architecture) || continue
    version=$(dpkg-deb -f "$pkg" Version) || continue
    case "$arch" in
      "$ARCH"|all) rank=2 ;;
      i386)
        if [ "$ARCH" != amd64 ]; then
          echo "[airprint] skipping ${pkg##*/}: architecture $arch on $ARCH"
          continue
        fi
        rank=1 ;;
      *) echo "[airprint] skipping ${pkg##*/}: architecture $arch on $ARCH"; continue ;;
    esac
    if ! [[ "$name" =~ ^[a-z0-9][a-z0-9+.-]+$ ]] || [ -z "$version" ]; then
        echo "[airprint] invalid package metadata: ${pkg##*/}"
        continue
    fi
    if [[ -v 'chosen[$name]' ]]; then
        if (( rank < ranks[$name] )); then continue; fi
        if (( rank == ranks[$name] )) && ! dpkg --compare-versions "$version" gt "${versions[$name]}"; then continue; fi
    fi
    chosen[$name]="$pkg"
    ranks[$name]="$rank"
    versions[$name]="$version"
done

lpr=()
other=()
if (( ${#chosen[@]} )); then
    while IFS= read -r name; do
        pkg="${chosen[$name]}"
        case "${name,,}" in
          *lpr*|*lpd*) lpr+=("$pkg") ;;
          *) other+=("$pkg") ;;
        esac
    done < <(printf '%s\n' "${!chosen[@]}" | sort)
fi

install_group() {
    (( $# )) || return 0
    local pkg
    for pkg in "$@"; do echo "[airprint] installing ${pkg##*/}"; done
    # APT can resolve declared dependencies across all packages in a group.
    # Do not silently remove already-installed packages on dependency failure.
    if ! apt-get -y --no-install-recommends --no-remove install "$@"; then
        echo "[airprint] installation failed; refreshing package indexes and retrying"
        apt-get update || return 1
        apt-get -y --no-install-recommends --no-remove install "$@" || return 1
    fi
}

# Some old Brother wrappers lack a declared dependency on the LPR package.
# Finish all LPR installations before running the wrapper's maintainer script.
if install_group "${lpr[@]}"; then
    if ! install_group "${other[@]}"; then
        echo "[airprint] one or more driver packages failed; see APT output above"
    fi
else
    echo "[airprint] LPR driver installation failed; skipping dependent wrappers"
fi

for ppd in "${ppds[@]}"; do
    echo "[airprint] adding ${ppd##*/}"
    install -m 0644 "$ppd" /usr/share/cups/model/ || echo "[airprint] PPD installation failed: ${ppd##*/}"
done
exit 0
