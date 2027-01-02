# Security Policy

## Reporting a Vulnerability

Please report suspected security issues privately through GitHub Security Advisories:

https://github.com/mark-groves/prana/security/advisories/new

Do not open public issues for bugs involving firmware parsing, privilege boundaries, or package verification. Maintainers aim to acknowledge private reports within 72 hours and coordinate a fix before public disclosure.

## Important User Risks

Review these boundaries before enabling privileged or mutating features:

- **UEFI and LVFS firmware updates (`prana fw stage --apply`):** Updating BIOS/UEFI firmware always carries a risk of bricking your machine if power is lost or the vendor firmware is defective, even with checksums, signature checks, and dry-run defaults. Plug in AC power, ensure the battery is charged, back up your data, and read vendor release notes before passing `--apply`.
- **Optional `wheel` udev rules (`90-prana.rules`):** Installing these rules lets any member of the `wheel` group write to the selected hardware settings (power profile, CPU efficiency, screen/keyboard brightness, battery charge limits, and Lenovo IdeaPad ACPI toggles) without `sudo`. Review `prana ctl udev-rules` before installing.
- **MCP write mode (`prana mcp --allow-write`):** Allows connected AI agents to run reversible hardware controls. All write tools default to dry-run and refuse firmware or root-level actions, but you should only enable `--allow-write` for trusted local sessions.
- **Local user daemon (`prana daemon`):** The daemon socket is `0600` and checks the connecting user's UID, meaning any process running under your Linux user account can query telemetry or request temporary setting changes.
- **Audio and policy files:** `prana audio set` manages symlinks in `~/.config/pipewire/` and `~/.config/wireplumber/`. Use `--no-restart` or the dedicated speaker-tuning service (`prana audio unit`) to avoid interrupting active calls. `prana daemon` only reads policies from `$XDG_CONFIG_HOME/prana/policies.json` and rejects unknown fields.

## Security Design

- **Userspace only:** `prana` ships no kernel modules, SPI flashers, or modprobe overrides.
- **Safe Blood, zero FFI:** The entire binary is written in safe Blood with zero `unsafe` code, compile-time FFI restrictions, and compiler-enforced separation between read-only hardware probes and hardware writes. See [Architecture & Blood](docs/architecture-and-blood.md) for details.
- **System tools for TLS, signatures, and archives:** Firmware downloads and verification never rely on custom cryptography. `prana` delegates HTTPS, SHA-256, PKCS#7 signature checks, and archive extraction to pre-installed `curl` (TLS 1.2+, strict host allowlist), `sha256sum`, `openssl` (pinned to the official LVFS CA root), and `bsdtar` (with path-traversal, symlink, and size checks). See [Firmware Updates](docs/firmware-architecture.md).
- **No package installs:** `prana` never runs `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, or `cabextract`.
- **Strict safety tiers:**
  - Read-only commands (`status`, `doctor`, `explain`, `security`, `passport`, `tables`, `display status`, `audio health`) cannot modify hardware.
  - `prana setup` and `prana fix` default to dry-run. `setup --apply` only writes user-owned files (and refuses paths outside user directories), and `fix --apply-safe` only applies reversible controls with automatic rollback on failure.
  - `prana fw stage` and `fw unstage` default to dry-run; `--apply` always requires explicit user action.
  - `prana ctl udev-rules` strictly validates discovered device names before generating rules so malformed sysfs names cannot inject udev syntax.
  - Standard Linux controls work on any machine without `--force`. Lenovo IdeaPad-specific toggles check the laptop model first and refuse unless `--force` is passed.
- **Privacy redaction by default:** Snapshots, incident bundles, `.prana-trace` archives, and hardware passports strip serial numbers, GPU UUIDs, MAC addresses, usernames, and raw certificates. `prana passport` and `prana trace audit` verify redaction and fail closed if sensitive data appears.
- **Safe terminal and subprocess handling:** The `prana watch` dashboard strips terminal control sequences from untrusted strings (such as process names or DMI fields) and always restores terminal state on exit. External tools (`hyprctl`, `wpctl`, `pw-dump`, `systemctl`, `notify-send`) are invoked directly with argument arrays and timeouts, never through a shell.
- **Isolated MCP server and user daemon:** `prana mcp` exposes 20 read-only tools by default (27 with `--allow-write`), rejects unknown input fields, and logs warnings to `stderr`. The user daemon binds a mode-`0600` Unix socket, checks peer UIDs, persists timed setting leases to a write-ahead log for crash recovery, and generates a hardened `systemd --user` service. See [Agent Integration & MCP](docs/agent-integration.md).
