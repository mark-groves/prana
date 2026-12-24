# Security Policy

## Reporting a Vulnerability

Please report security issues privately using GitHub Security Advisories for `mark-groves/prana`:
https://github.com/mark-groves/prana/security/advisories/new

Do not open public issues for suspected vulnerabilities involving firmware parsing, privilege boundaries, or package verification.

## Security Boundaries

- **Userspace only:** `prana` does not ship kernel modules, SPI flashers, or modprobe overrides.
- **Zero `unsafe` Blood:** All parsers and probes are written in safe Blood with explicit bounds and overflow checks.
- **No unaudited Blood TLS/crypto on firmware paths:** HTTPS fetches and SHA-256 verification delegate to host `curl --proto =https --tlsv1.2` and `sha256sum` behind the `Transport` capability service. Archive extraction delegates to host `bsdtar` with path-traversal, symlink, and size checks.
- **No Arch package installs:** `prana` never invokes `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, or `cabextract`.
- **Read-only by default:** Phase 1 and Phase 2A perform strictly read-only inspection; any future ESP / `OsIndications` staging will remain explicit opt-in.
