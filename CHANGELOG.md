# Changelog

`prana` follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2027-01-02

`prana` now supports 15 OEM laptop platform drivers alongside generic ACPI fallbacks, bringing portable diagnostics, controls, and LVFS firmware checks to Linux laptops and desktops beyond the original Lenovo model. Run `prana ctl status` to see [what your hardware exposes](docs/troubleshooting.md#missing-controls-and-permissions).

### Added

- **Interactive live dashboard:** `prana watch` opens a full-screen terminal cockpit with live sparklines, `explain` and `probe-burst` overlays, Omarchy `colors.toml` theme support, and instant mode shortcuts, alongside `--plain` and `--json` for read-only streaming.
- **Offline hardware traces:** Record, inspect, replay, audit, and generate quirk profile drafts from `.prana-trace` files with `prana trace`.
- **Timelines and history:** Track local trace regressions with `prana timeline` and view multi-day daemon telemetry summaries with `prana history`.
- **Security audits:** Run `prana security` to inspect Secure Boot, TPM, kernel hardening, DMA isolation, and hardware privacy switches.
- **Hardware passports:** Generate a redacted, shareable system summary with `prana passport --markdown` or `--json`.
- **LVFS firmware provider:** Check, verify, download, and stage UEFI firmware updates from LVFS in addition to Lenovo's catalog.
- **Guided setup and safe fixes:** Preview optional user integrations with `prana setup` (apply with `--apply`) and review or apply reversible remediations with `prana fix` (`--apply-safe`).
- **Multi-setting profiles:** Switch named scenes (`travel`, `docked`, `studio`, `gaming`, or custom `profiles.json`) with `prana profile`, with rollback on failure and optional daemon leases.
- **Display inspection and switching:** Read EDID/DisplayID and live Wayland modes on Hyprland, KDE Plasma, and wlroots via `prana display status`, and switch refresh rate and VRR on Hyprland via `prana display ac-switch`.
- **Omarchy low-battery hook:** Added `prana hook battery-low` and wrapper hooks for low-battery power saving and diagnostic capture.
- **Audio diagnostics and Bluetooth codecs:** Added `prana audio health`, `prana audio sinks`, Bluetooth codec switching (`prana audio bt codec`), `off` speaker bypass, and custom user presets.
- **Daemon policies, events, and WAL recovery:** Added rule-based `policies.json` automation, filtered `daemon events` streaming, and write-ahead log crash recovery for active leases.
- **Packaging and provenance:** Added `prana completions` (bash, zsh, fish), the `docs/prana.1` man page, an Arch AUR `PKGBUILD` (`prana-bin`), a Nix flake, and release build provenance attestations.

### Changed

- `prana probe-burst` now samples CPU idle states, interrupts, wakeups, and process activity alongside power draw and dGPU duty cycle.
- Hardware controls share a unified verification and rollback engine with optional `--verify-seconds` post-write monitoring.
- The local MCP server now exposes 20 read-only tools by default, 7 write/action tools under `--allow-write`, 5 subscribable resources, and 5 diagnostic prompts.
- `prana setup` detects packaged agent skills and generates hardware-specific `udev` guidance.
- Hardware probes execute in parallel, and release binaries build on Blood `v0.0.30`.

### Security

- Generated `udev` rules validate sysfs device names strictly, preventing malformed or injected rule output.
- `prana setup` and `profiles.json` reject symlink escapes outside their intended user directories.
- The interactive `prana watch` dashboard strips terminal control sequences from displayed hardware strings.
- Profile files, daemon policies, and MCP tool arguments reject unknown fields.

## [0.2.0] - 2026-12-29

### Added

- Power diagnostics (`status`, `explain`, `probe-burst`, and `watch`) with versioned JSON output and consistent exit codes.
- State comparison and incident workflows: `snapshot`, `diff`, `bundle`, `notify`, and `reboot-verify`.
- Local MCP server and optional user daemon with ring-buffer telemetry and auto-reverting timed leases.
- Power presets, `auto-power` AC/battery switching, `--expect-previous` compare-and-swap guards, post-write verification and rollback, restart-free speaker filter unit generation, and optional Omarchy hooks and agent skill instructions.

### Changed

- Enforced compile-time separation between hardware reads and writes, added simulated power-loss crash tests for firmware staging, and hardened SMBIOS/ACPI and firmware parsers.

## [0.1.0] - 2026-12-28

### Added

- Initial release with hardware diagnostics (`doctor`), UEFI ESRT inspection (`esrt`), and dedicated GPU client detection (`gpu clients`).
- Lenovo `83DN` firmware catalog lookup, capsule inspection and staging (`fw`), hardware controls (`ctl`), and `udev` rule generation.

[0.3.0]: https://github.com/mark-groves/prana/releases/tag/v0.3.0
[0.2.0]: https://github.com/mark-groves/prana/tree/v0.2.0
[0.1.0]: https://github.com/mark-groves/prana/tree/v0.1.0
