# 1.12.6

- Restore configured print queues even when the physical printer is offline at startup, using a persistent, validated driver association or a conservative DNS-SD model match.
- Keep the original DNS-SD destination so a printer can reconnect without a fixed IP address.
- Fix monitoring of DNS-SD addresses and empty queue-record fields.
- Retry failed print jobs at one-minute intervals with a limit of 1440 retries instead of the default five. Pending jobs are not guaranteed to survive container recreation.
- Add offline-recovery regression tests.

# 1.12.5

- Include the legacy Brother filter's missing native `file` and `a2ps` dependencies.
- Encode Avahi escaped service-name bytes as standard URI percent escapes before configuring CUPS, preserving the existing Home Assistant device ID.
- Handle SIGTERM and SIGINT, stop background services and exit cleanly.
- Add regression tests for DNS-SD URI encoding and shutdown behavior.
- Brother HL-3040CN physical CUPS test page printed successfully on HAOS after applying the dependency and URI fixes manually. The complete upgraded build still needs a final AirPrint test.

# 1.12.4

- Configure additional trusted IPv4 print networks without allowing arbitrary remote clients.
- Validate CIDRs, reject unrestricted and invalid input, and keep the existing admin ACLs.
- Preserve custom ACLs by configuring sharing directly rather than rewriting the configuration via cupsctl.
- Explicitly advertise CUPS and AirPrint Bonjour subtypes.
- Add ACL rendering tests; VLAN routing and Bonjour forwarding must be configured on the router.

# 1.12.3

- Match legacy PPD model names despite differences in generic suffixes, punctuation and manufacturer prefixes.
- Add regression tests using the observed Brother HL-3040CN CUPS model listing.
- Never select different models based on a partial numeric match; reject ambiguous inferred vendor matches.

# 1.12.2

- Add AMD64 i386 support and 32-bit CUPS/runtime libraries at build time.
- Accept multiple global driver URLs and the existing per-printer URL.
- Select Debian packages based on architecture and version metadata.
- Install vendor LPR packages before wrappers; use APT and show errors.
- Isolate CUPS service restarts from the container supervisor.
- Build the fork's image locally in Home Assistant; no upstream registry dependency.
- Add synthetic package-installation smoke tests for both supported architectures.

Hardware printing with legacy vendor drivers still requires validation.
