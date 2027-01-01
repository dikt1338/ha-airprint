<p align="center">
  <img src="custom_components/airprint/brand/icon.png" width="128" alt="AirPrint">
</p>

<h1 align="center">AirPrint for Home Assistant</h1>

<p align="center">
  Share any network printer as an AirPrint printer, from Home Assistant.
</p>

---

Home Assistant becomes the print server: it advertises your printer over AirPrint, runs the printer's driver, and gives you sensors for toner, page count and whether the thing is out of paper.

It works with printers that have **no AirPrint support at all** — including host-based printers that speak no IPP, no PostScript and no PCL, and cannot otherwise be printed to from a phone or tablet.

## Legacy drivers fork (1.12.6)

Based on [Aaron Fagan's AirPrint](https://github.com/aaronfagan/ha-airprint). This fork adds support for older 32-bit Debian printer drivers on x86-64, multi-package installations, and container-safe CUPS startup. It does not redistribute proprietary drivers. The Brother HL-3040CN has successfully printed a physical CUPS test page on HAOS after installing the legacy runtime tools and correcting the DNS-SD URI. Both fixes are now included in this version. The user also confirmed successful iPhone AirPrint printing with 1.12.5.

## Does my printer need this?

If your printer already does AirPrint, you don't need this — print to it directly.

If it doesn't, and you have been keeping a computer switched on so that everyone can print, this replaces it. Any printer reachable on your network over **port 9100 (socket) or 515 (LPD)** will work.

## Install

Two pieces: an **add-on** (the print server) and an **integration** (the setup screens and the sensors).

**1. Add-on** — Settings → Add-ons → Add-on Store → ⋮ → **Repositories** → add:

```
https://github.com/dikt1338/ha-airprint
```

Install **AirPrint (Legacy Drivers)** and start it. The Supervisor builds the image locally on first install (amd64 or aarch64); this can take several minutes. Stop the original AirPrint add-on first, as both use port 8099 and advertise the same mDNS service. The existing AirPrint integration can be reused; reload it after the new add-on starts.

**2. Integration** — add this repository to [HACS](https://hacs.xyz) as an Integration, install **AirPrint**, then restart Home Assistant. (Or copy `custom_components/airprint` into your `config` folder and restart.)

**3. Add your printer** — Home Assistant finds the add-on by itself and shows an **AirPrint** card under Settings → Devices & Services. Click **Add**. Your printer is already filled in:

| Field | |
| --- | --- |
| **Name** | Pre-filled with the printer's make and model. This is the name shown in the print dialogue. Clear it to go back to the make and model. |
| **Location** | Optional. Shown under the name when printing. |
| **Icon** | Optional. An emoji shown in front of the name — see [Icons](#icons). |

There is no IP address to type. The printer is found on the network, and stays found even if its address changes — see [How it finds your printer](#how-it-finds-your-printer).

If no driver is available for your printer, you are asked for one here — see [Drivers](#drivers).

That's it. The printer now appears in the print dialogue on any device that speaks AirPrint.

## Sensors

Each printer becomes a device in Home Assistant:

| Entity | What it tells you |
| --- | --- |
| **Status** | `Ready`, `Printing`, `Out of paper`, `Paper jam`, `Toner low`, `Door open`, `Offline`, `No driver` |
| **Health** | `OK` / `Problem` — the one to alert on |
| **Online** | Whether the printer answers on the network |
| **Queue** | Jobs waiting |
| **Toner** | Percentage remaining, with the cartridge name |
| **Printed** | The printer's lifetime page counter |

Toner, page count and the *reason* behind a problem come from **SNMP** (the standard Printer MIB). Printers that don't expose it don't get those sensors; everything else still works.

You also get a notification when a printer is refusing jobs with work queued behind it — *"Out of paper"* — when a printer turns up on the network that isn't set up yet, and when a printer has no driver and so cannot print.

## Drivers

Most printers need nothing here.

The free driver set is bundled — over 11,000 drivers (Gutenprint, brlaser, foomatic, the OpenPrinting PPDs) — and the right one is **matched to your printer automatically** from its device ID. If the add-on's log shows a driver and a queue, you're done.

**If your printer needs a driver from its manufacturer**, supply it yourself — vendor drivers are proprietary and cannot be shipped with the add-on. Two ways:

**Give Home Assistant a link to it.** If no driver is matched when you add the printer, you are asked for one. Paste a link and it is downloaded, cached and installed — it belongs to that printer, and you can change it later from its **Driver file URL** field.

Skip it and the printer is still added, but its **Status** reads `No driver` and Home Assistant raises a repair until you supply one.

A `.deb`, a `.ppd` or a vendor `.tar.gz` all work — for a tarball, the packages inside that match your architecture are found and installed. Changing a URL stops selecting the previous cached file. Cached downloads can be removed from the hidden .cache directory if desired; manually placed files are never removed.

Any URL works, so **host the driver yourself** if you can. Vendor links are usually version-pinned and break when the vendor ships an update.

**Or drop the file in.** Put a `.deb`, `.ppd` or `.tar.gz` into `/share/airprint/drivers` (Home Assistant's *share* folder, reachable with the Samba or File Editor add-on). It is installed on start.

For printers with several packages, add URLs in the add-on's global `drivers` list (leave the existing `printers` settings intact), or copy all packages into the shared drivers directory. The old per-printer URL remains supported.

Example for the Brother HL-3040CN:

```yaml
drivers:
  - https://download.brother.com/welcome/dlf005905/hl3040cnlpr-1.1.2-1.i386.deb
  - https://download.brother.com/welcome/dlf005907/hl3040cncupswrapper-1.1.2-2.i386.deb
```

If both files are already in `/share/airprint/drivers/`, leave the global list empty. Files in that directory remain across container recreation. Use only drivers from trusted sources: packages can execute scripts within the add-on. The installer reads Debian package metadata, selects compatible architectures, installs LPR packages before wrappers and reports APT errors. i386 packages are only supported on amd64, not aarch64. The image provides the 32-bit libraries and disables SysV CUPS restart commands so only the add-on supervises the daemon.

If nothing matches your printer, the add-on says so in its log and skips it, rather than setting up a queue that cannot print.

<details>
<summary><b>Example: a host-based Canon laser</b></summary>

<br>

Canon's imageCLASS / i-SENSYS lasers are host-based, and no free driver drives them. Canon publishes one Linux driver covering the whole family — a single package holds **429 PPDs**, with an arm64 build too.

1. Open Canon's [UFR II/UFRII LT Printer Driver for Linux](https://asia.canon/en/support/0100924010) page and copy the download link for the `.tar.gz`.
2. Paste it into the printer's **Driver file URL** field when Home Assistant asks for a driver.
3. Start the add-on. It logs what it installed and the driver it matched:

```
[airprint] downloading driver linux-UFRII-drv-v630-m17n-10.tar.gz
[airprint] installing cnrdrvcups-ufr2-uk_6.30-1.10_amd64.deb
[airprint] Canon MF4800 Series: driver CNRCUPSMF4800ZK.ppd
```

The PPD for the MF4800 series is `CNRCUPSMF4800ZK.ppd` — **`CNR`**, not the `CNCUPS…` most guides (and some of Canon's own documentation) will tell you.

</details>

## How it finds your printer

The print queue holds the printer's Bonjour name, not its IP address:

```
dnssd://PRINTER._pdl-datastream._tcp.local/
```

CUPS resolves it to an address **at the moment you print** — the same *"Looking for printer…"* step a laptop does. The printer's IP can change and it is simply found again: nothing to reconfigure, no address to keep in sync.

If the printer is switched off, its configured queue remains advertised and reports **Offline**. The add-on remembers a successfully configured driver in persistent data and checks that it is still installed. On the first offline start, it can also match an exact model from the saved Bonjour name. CUPS retries failed jobs at 60-second intervals (up to 1440 retries); the original Bonjour destination resolves again when the printer returns. Pending jobs are not guaranteed to survive an add-on/container recreation.

A printer that advertises no Bonjour service at all is the one case where you are asked for an address.

## Icons

**On iOS, a printer's "icon" is an emoji in its name.** The print picker shows the advertised name and ignores the icon image entirely. So pick an emoji in the **Icon** field and it is prefixed to the name — in the print dialogue and in Home Assistant, so the printer reads the same in both.

It is also a way to tell two printers apart when they share a name.

Desktop clients *do* fetch the icon image, and the add-on serves one automatically. Nothing to configure.

## Printing across VLANs

Add only trusted client subnets in the add-on configuration (keep existing printer and driver options):

```yaml
trusted_networks:
  - 192.168.10.0/24
```

The list is empty by default. These IPv4 CIDRs can access the CUPS print service; administration remains limited to the local network. Do not expose TCP 631 to the Internet. Allow TCP 631 from the trusted client VLAN to Home Assistant in your router/firewall, and configure an mDNS/Bonjour gateway or reflector for AirPrint between the two VLANs. The add-on cannot bridge an external router's VLANs.

## Troubleshooting

- **The printer doesn't appear when I print.** Check the add-on's log: it should show a driver and a queue for your printer. If it says no driver matched, see [Drivers](#drivers).
- **It appears, but jobs never print.** Check the **Status** sensor — out of paper, jammed and door-open are all reported there. Many printers refuse connections entirely when they are out of paper.
- **It never appears at all.** Home Assistant OS runs its own mDNS stack, and this add-on runs Avahi alongside it. It works, and it is [known to fail for some people](https://github.com/MaxWinterstein/homeassistant-addons/issues/508). That is the place to look.
- **Home Assistant offers to set up an "IPP" integration.** That is Home Assistant discovering this add-on, which is now genuinely an IPP printer. Ignore the card.

## Notes

- **Multiple printers** — add as many as you like. Each becomes its own device.
- **CUPS 3.x** drops the classic driver model that proprietary vendor drivers rely on. The add-on is pinned to Debian bookworm (CUPS 2.4). Not urgent, but worth knowing.

## Additional Information
- [Blog Article](https://www.aaronfagan.ca/blog/2026/airprint-for-home-assistant/)

## Licence

[MIT](LICENSE). Vendor drivers are downloaded from the vendor and covered by their own licences; none are redistributed here.
