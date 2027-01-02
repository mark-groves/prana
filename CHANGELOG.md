# Changelog

All notable changes to `prana` are documented here.

This project follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2027-01-02

Major release adding multi-vendor Linux support, an interactive terminal dashboard, direct LVFS firmware updates, a platform security audit, recordable hardware traces, and an expanded MCP server and user daemon. Built with Blood `v0.0.30` (5.1 MiB portable `x86_64` binary, zero `unsafe`, zero FFI, `libc.so.6` only).

### Added

- **Interactive terminal dashboard (`prana watch`):** Full-screen terminal UI with live sparklines (battery watts, CPU watts, package temperature, fan speed, discrete GPU duty), keyboard shortcuts (`1`/`2`/`3` power presets, `c` battery conservation, `a` audio mode, `e` explain overlay, `b` 3-second probe burst, `s` save bundle, `Space` pause, `q` quit), automatic Omarchy theme colors, and `--daemon` history with live lease countdowns.
- **Broad Linux hardware support:** Automatic discovery across 15 laptop platform drivers (IdeaPad/Yoga, ThinkPad, Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC, Steam Deck), plus generic ACPI and battery-less desktops. Standard Linux controls work on any host without `--force`.
- **Direct LVFS firmware updates (`prana fw`):** Downloads, verifies (SHA-256 and Jcat PKCS#7 signatures), and stages UEFI firmware capsules directly from LVFS alongside Lenovo's official catalog, without `fwupd`.
- **Security audit (`prana security`):** Read-only check of Secure Boot keys and revocation lists, TPM 2.0, IOMMU and Thunderbolt DMA protection, kernel lockdown and CPU mitigations, security ACPI tables, and camera/radio privacy switches.
- **Hardware traces, history, and passport:** Redacted, compressed `.prana-trace` archives (`prana trace record|replay|inspect|audit|profile-draft`), side-by-side comparison (`prana diff`), longitudinal tracking (`prana history`), regression bisection (`prana timeline`), and shareable redacted reports (`prana passport --markdown`).
- **Guided setup, safe auto-fix, and profiles:** Dry-run-first `prana setup [--apply]` for user-owned components, `prana fix [--apply-safe]` / `prana doctor --fix` for safe reversible fixes with automatic rollback, and composable multi-setting scenes (`prana profile list|show|apply` with `travel`, `docked`, `studio`, and `gaming` defaults).
- **Display, backlight, and audio controls:** `prana display status|ac-switch` (EDID/DisplayID plus Hyprland, KDE, and wlroots), `prana hook battery-low`, `prana ctl brightness`, and `prana audio list|sinks|health|bt` (PipeWire speaker EQ presets, clean `off` bypass, Dummy Output and xrun checks, Bluetooth codec switching, and Cirrus/SOF smart-amp diagnostics).
- **Expanded active profiling (`prana probe-burst`):** Measures CPU idle C-states, `pmc_core` package sleep states, top CPU and context-switch processes, interrupt deltas, and wakeup sources.
- **MCP 2025-06-18 server and daemon:** Expanded `prana mcp` to 20 read-only tools (27 with `--allow-write`), 5 subscribable resources, and 5 diagnostic prompts. Added crash-recoverable timed leases, declarative `policies.json` rules, live NDJSON event streaming (`daemon events`), and hardened user unit generation (`daemon unit`).
- **Packaging and completions:** Shell completions (`prana completions bash|zsh|fish`), man page (`docs/prana.1`), GitHub release workflow with provenance attestations, AUR `PKGBUILD`, and Nix `flake.nix`.

### Changed

- Upgraded Blood toolchain from `v0.0.26` to `v0.0.30` (reducing binary size by ~17% to 5.1 MiB and lowering memory use), enabled strict zero-warning/zero-dead-code linting, and parallelized hardware probes.
- Unified hardware controls under a single canonical knob model (11 knobs including display brightness) with multi-sample verification and automatic rollback.
- Scoped `prana setup` manual `udevadm trigger` commands to hardware-specific subsystems and added standard packaged skill lookup paths (`/usr/share/prana/skill`).

### Security

- Hardened `prana ctl udev-rules` with strict device-name allowlists and `--` path separators.
- Added symlink and realpath boundary checks to `prana setup --apply`.
- Added terminal control-sequence sanitization and safe escape-key parsing in `prana watch`.
- Enabled strict unknown-field rejection on `profiles.json`, `policies.json`, and MCP tool inputs.

## [0.2.0] - 2026-12-29

- Added versioned JSON output (`schema_version: 2`) across all commands, normalized exit codes (0 to 4), `prana status`, `prana explain`, `prana probe-burst`, `prana snapshot`, `prana diff`, `prana bundle`, `prana notify`, and `prana reboot-verify`.
- Added initial `prana mcp` stdio server (read-only by default, opt-in `--allow-write`) and `prana daemon` user service with telemetry ring buffer and timed setting leases.
- Added compile-time read/write sysfs isolation, linear firmware staging checks with power-loss crash simulation tests, offline trace replay, zero-allocation SMBIOS/ACPI/EDID parsers, and SIMD Insyde firmware scanning.
- Added unified `prana ctl preset`, AC/battery `auto-power`, optimistic concurrency checks (`--expect-previous`), verification rollback (`--verify-seconds`), `prana watch`, restart-free PipeWire audio unit, and opt-in Omarchy hooks and skill.

## [0.1.0] - 2026-12-28

- Initial release written in safe Blood (`v0.0.26`) with hardware diagnostics (`doctor`, `esrt`, `gpu clients`), zero-`fwupd` Lenovo `83DN` UEFI capsule tools (`fw check|inspect|download|stage|unstage`), opt-in `ctl` hardware controls, and minimal `90-prana.rules` generation.
