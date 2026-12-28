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
