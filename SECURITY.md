# Security Policy

## Reporting a Vulnerability

Please report security issues privately using GitHub Security Advisories for `mark-groves/prana`:
https://github.com/mark-groves/prana/security/advisories/new

Do not open public issues for suspected vulnerabilities involving firmware parsing, privilege boundaries, or package verification.

## Security Boundaries

- **Userspace only:** `prana` does not ship kernel modules, SPI flashers, or modprobe overrides.
- **Zero `unsafe` Blood:** All parsers, probes, controls, MCP server, and daemon code are written in pure safe Blood with explicit bounds and overflow checks, compile-time `SysfsRead`/`SysfsWrite` capability separation, and linear firmware staging permits (`StagePermit` / `StagedCapsule`).
- **No unaudited Blood TLS/crypto on firmware paths:** HTTPS fetches and SHA-256 verification delegate to host `curl --proto =https --tlsv1.2` and `sha256sum` behind the `Transport` capability service. Archive extraction delegates to host `bsdtar` with path-traversal, symlink, and size checks.
- **No Arch package installs:** `prana` never invokes `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, or `cabextract`.
- **Fail-closed & read-only by default:** Diagnostic commands are strictly read-only, `fw stage` and `fw unstage` default to dry-run (`--apply` is Tier-2 human-gated), `prana mcp` exposes only read-only `SysfsRead` tools unless `--allow-write` is passed (and still refuses Tier-2 mutations), and `prana daemon` binds a `0600` Unix domain socket.
