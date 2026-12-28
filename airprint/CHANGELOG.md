# 1.12.2

- Add AMD64 i386 support and 32-bit CUPS/runtime libraries at build time.
- Accept multiple global driver URLs and the existing per-printer URL.
- Select Debian packages based on architecture and version metadata.
- Install vendor LPR packages before wrappers; use APT and show errors.
- Isolate CUPS service restarts from the container supervisor.
- Build the fork's image locally in Home Assistant; no upstream registry dependency.
- Add synthetic package-installation smoke tests for both supported architectures.

Hardware printing with legacy vendor drivers still requires validation.
