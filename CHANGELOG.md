# Changelog

All notable changes to **prana** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] — 2027-01-02

Major multi-vendor Linux portability, interactive cockpit, LVFS firmware engine, security auditor, Time Machine traces, and MCP/daemon control-plane release (Blood `v0.0.30`, `5.1 MiB` binary, zero `unsafe`, zero FFI, `libc.so.6`-only).

### Added
- **Interactive zero-FFI terminal cockpit (`prana watch`):** Pure-`std` `std.sys.Tty` full-screen dashboard with Unicode sparklines (Battery W, RAPL W, Pkg Temp, Fan RPM, dGPU duty %), Tier-1 hotkeys (`1`/`2`/`3` presets, `c` conservation, `a` audio cycle, `e` explain overlay, `b` 3s probe-burst overlay, `s` redacted bundle, `Space` pause, `q`/Ctrl+C exit), Omarchy `colors.toml` 24-bit palette auto-sync, and `--daemon` history + live lease TTL countdowns.
- **Multi-vendor Linux hardware portability:** Single-pass `SysfsInventory` discovery and declarative quirk table supporting 15 OEM/EC platform backends (IdeaPad/Yoga, ThinkPad, Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC, Steam Deck) plus generic ACPI and battery-less desktops, with standard Linux knobs working without `--force`.
- **Zero-`fwupd` LVFS firmware engine (`prana fw`):** Direct LVFS (`firmware.xml.zst` + Jcat + OpenSSL PKCS#7 verification) catalog matching, download, and generic FMP UEFI Capsule-on-Disk staging alongside Lenovo `<MTM4>_Win11.xml` / Insyde `isFlashApp` support (`--component GUID`, `--expected-sha256 HEX`).
- **Platform security auditor (`prana security`):** Read-only audit of UEFI Secure Boot / PK / KEK / db / dbx / MOR, TPM 2.0 PCR bank & event log, IOMMU / Thunderbolt DMA protection, kernel lockdown / LSMs / microcode / CPU mitigations, ACPI `WSMT`/`DMAR`/`IVRS`/`TPM2`, and rfkill / camera / V4L privacy.
- **Hardware Time Machine & Passport:** Redacted zstd-compressed **PRNT v2** `.prana-trace` archives (`prana trace record|replay|inspect|audit|profile-draft`), cross-source `prana diff` (snapshots, sysroots, `.prana-trace`), longitudinal `prana history` ledger, bounded `prana timeline` ring & regression bisection, and self-verified redacted `prana passport [--markdown]`.
- **Guided setup, safe auto-fix & composable scenes:** Dry-run-first `prana setup [--apply]` (Tier-1 user installs only; audited Tier-2 root commands printed, never auto-run), `prana fix [--apply-safe]` / `prana doctor --fix` (CAS + `VerifyGuard` rollback on `autonomous_safe` items only), and `prana profile list|show|apply` reversible scenes (`travel`, `docked`, `studio`, `gaming`) with LIFO rollback or composite `--ttl-ms` daemon leases.
- **Native display engine, panel brightness & universal Linux audio:** `prana display status|ac-switch` (EDID/DisplayID 2.0 + Hyprland/KDE/wlroots), `prana hook battery-low`, `prana ctl brightness <PCT%|RAW|+N%|-N%>`, and `prana audio list|sinks|health|bt [codec]` (generic PipeWire EQ presets, `off` bypass, Dummy Output / xrun health, Bluetooth A2DP codecs, and Cirrus `CS35L41`/`CS35L56` + SOF diagnostics).
- **Forensics & probe-burst v2:** Active `prana probe-burst` CPU idle C-state, `pmc_core` PC2..PC10, top CPU/context-switch process, `/proc/interrupts`, and `/sys/class/wakeup` delta attribution.
- **MCP 2025-06-18 & Daemon control plane:** Expanded MCP server to **20** read-only tools (**27** with `--allow-write`), **5** subscribable resources, **5** prompts, and `@derive(std.JsonSchema)` schemas; added crash-safe WAL-persisted daemon leases, declarative `policies.json` engine, NDJSON event streaming (`daemon events`), and hardened systemd user unit (`daemon unit`).
- **Release packaging & completions:** `prana completions <bash|zsh|fish>`, man page (`docs/prana.1`), parallel GitHub Release workflow with provenance attestation and bundled `skill/SKILL.md` + `hooks/`, AUR `PKGBUILD`, and Nix `flake.nix`.

### Changed
- Upgraded Blood toolchain from `v0.0.26` to `v0.0.30` (shrinking the portable release binary by ~17% to `5.1 MiB`, lowering peak RSS, and migrating cockpit TTY descriptors to Zero-FFI `/proc/self/fd/{0,1}` / `/dev/tty` / `std.os.Fd.virtual` handles), enabled strict `blood-lint.json` (`{"lexicon": true}`, `0 warnings, 0 advice, 0 dead`, zero `@allow`), migrated all hardware/MCP/ctl/flight paths directly onto `prana.sysfs.Read`/`Write`/`AccessProbe` (deleting the legacy 625-line MCP `MemSnapshot` hydrator), and parallelized subsystem probes via `std.tasks.PoolTasks`.
- Unified Tier-1 hardware controls under canonical `prana.ctl.Knob` (11 knobs including `backlight_brightness`), refined validation types, and multi-sample `VerifyGuard` verification.
- Scoped `prana setup` manual `udevadm trigger` guidance to hardware-specific subsystems instead of an unfiltered system-wide trigger, and added `/usr/share/prana/skill` and `<prefix>/share/prana/skill` lookup paths for packaged installs.

### Security
- Hardened `prana ctl udev-rules` with strict `[A-Za-z0-9._:-]+` token validation and `--` path separators, enforced canonical realpath + parent-symlink containment in `prana setup --apply`, added stateful CSI/SS3 escape parsing and control-sequence sanitization in the `prana watch` cockpit, and added strict `deny_unknown_fields: true` schema parsing for `profiles.json`, `policies.json`, and MCP inputs.

---

## [0.2.0] — 2026-12-29

- **AI-first agent plane (`schema_version: 2`):** Unified atomic `prana status --json`, `prana explain` causal chains, `prana probe-burst`, redacted `prana snapshot` / `diff` / `bundle` / `notify` / `reboot-verify`, and normalized exit codes (`0`–`4`) with stdout JSON errors.
- **Initial MCP server & user daemon:** `prana mcp` (pure-`std` stdio JSON-RPC 2.0 with read-only `SysfsRead` isolation and opt-in `--allow-write`) and `prana daemon` (`0600` Unix socket, telemetry ring buffer, timed auto-reverting Tier-1 leases).
- **Blood safety & performance core:** Capability-separated `SysfsRead`/`SysfsWrite`/`AccessProbe` middleware (`DryRun`, `Journal`, `Audit`), linear `StagePermit` / `StagedCapsule` firmware typestates with exhaustive `SimDisk`/`SimFs` crash testing, `FlightRecorder` (`bind.Pack` + `zstd`) deterministic offline replay, zero-alloc `@budget(max_heap_allocs: 0)` SMBIOS/ACPI (`prana tables`) & EDID parsers, and SIMD Insyde scanning.
- **Hardware controls, watch & restart-free audio:** Unified `prana ctl preset` + AC/battery `auto-power`, `--expect-previous` CAS & `--verify-seconds` auto-rollback, deadline-paced `prana watch --ring`, dedicated restart-free `prana audio unit`, and opt-in Omarchy hooks & agent skill.

---

## [0.1.0] — 2026-12-28

- Initial pure safe Blood (`v0.0.26`) hardware diagnostics CLI (`doctor`, `esrt`, `gpu clients`), zero-`fwupd` Lenovo `83DN` UEFI capsule inspection/download/staging (`fw check|inspect|download|stage|unstage`), opt-in `ctl` knobs, and minimal `90-prana.rules` udev rule generation.
