# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)

Standalone hardware companion, diagnostics, agent-ready causal engine, opt-in firmware staging, and sysfs control CLI for the **Lenovo Yoga Pro 9 16IMH9** (`LENOVO` / `83DN`) running Omarchy Linux. Written in pure safe **Blood** (zero `unsafe`, zero Arch package dependencies, zero unaudited Blood TLS/crypto).

## Toolchain & Updates

- **Blood compiler:** `v0.0.23` installed in `~/.blood/toolchains/v0.0.23`, symlinked at `~/.local/bin/blood -> ~/.blood/bin/blood`.
- **Omarchy integration:** `~/.config/omarchy/hooks/post-update.d/blood-update` runs `"$BLOOD_BIN" update </dev/null` during `omarchy update`, skipping cleanly if absent and exiting `0` with a warning on offline/transient failure.
- **Zero Arch packages:** `prana` intentionally never installs or invokes `pacman`/`yay`/`paru`/`fwupd`/`innoextract`/`cabextract`/`7z` or modifies `/usr/share/omarchy/`. Firmware transport and extraction use only pre-installed `curl`, `sha256sum`, `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, and `chattr` behind testable Blood services.

## Build, Test, Lint

```sh
blood check
blood lint
blood test
blood test --fuzz 10
blood build --opt z -o ./prana
```

Release builds use `--opt z` (`~1.69 MB` binary, `-23.8%` vs unoptimized `2.22 MB`, no `ld.lld` required).

## Usage

```sh
./prana --help
./prana --version

# Diagnostics, telemetry & causal analysis (read-only)
./prana status [--json]                # single atomic v2 snapshot (power, thermals, drift, GPU, audio, ctl)
./prana doctor [--json] [--only-issues] [--sysroot DIR]
                                       # full diagnostics or compact issue-only view with stable IDs
./prana explain [--json] [--sysroot DIR]
                                       # hypothesis-driven causal chains & tiered remediations
./prana probe-burst [--seconds N] [--json] [--sysroot DIR]
                                       # active 1..10s micro-experiment (draw, dGPU duty, new clients, temp delta)
./prana esrt [--json] [--sysroot DIR]  # inspect UEFI ESRT firmware table entries
./prana tables [--json]                # zero-alloc SMBIOS (0/1/4/17, redacted) & ACPI (FACP/BGRT) parser
./prana gpu clients [--json]           # list processes holding dGPU DRM / NVIDIA nodes
./prana watch [--interval-ms 1000] [--count N] [--ring N] [--no-clear] [--json]
                                       # deadline-paced monitor with optional anomaly ring buffer (NDJSON)

# Incident bundles, diffs & post-reboot verification
./prana snapshot --out DIR [--sysroot DIR] [--json]
                                       # sanitized sysroot tree + redaction attestation
./prana diff <BASE_DIR> <CUR_DIR> [--json]
                                       # structured delta of issues, BIOS, ESRT, profile, thermals, dGPU, S0ix
./prana bundle --out DIR [--sysroot DIR] [--json]
                                       # redacted incident package for agent handoff
./prana notify --bundle DIR [--dry-run] [--json]
                                       # strict-argv omarchy-notification-send command builder
./prana reboot-verify --bundle DIR [--register] [--json]
                                       # pre-reboot snapshot + read-only post-reboot.md (fw unstage --apply stays human-gated!)

# Firmware (check/inspect/download + dry-run-default ESP staging)
./prana fw check [--json]              # check Lenovo 83DN_Win11.xml catalog (HTTPS + SHA-256)
./prana fw inspect <FILE> [--json]     # read-only mmap inspect .exe (7z-SFX), .cab, .fd, or .cap
./prana fw download [--out DIR]        # download & SHA-256-verify package (default: $XDG_CACHE_HOME/prana/fw)
./prana fw stage <FILE>                # dry-run gate check & capsule plan (default --esp /boot)
./prana fw stage <FILE> --apply        # Tier-2 human-gated: write ESP capsule & arm OsIndications
./prana fw unstage                     # dry-run check for staged prana-*.cap files
./prana fw unstage --apply             # Tier-2 human-gated: remove prana-*.cap & clear OsIndications bit 0x04

# Hardware controls (opt-in sysfs writes; supports --dry-run, --expect-previous, --verify-seconds, --force, --json, --sysroot)
./prana ctl status [--json]            # read all knobs, active preset, and write-access status
./prana ctl preset <quiet|balanced|performance>
                                       # set platform_profile + CPU EPP together (fail-closed)
./prana ctl auto-power [--ac PRESET] [--battery PRESET]
                                       # apply AC or battery preset from live power supply state
./prana ctl conservation <on|off>      # battery conservation mode (also accepts 1|0|true|false)
./prana ctl camera <on|off>            # camera power killswitch
./prana ctl fn-lock <on|off>           # Fn-Lock toggle
./prana ctl usb-charging <on|off>      # always-on USB charging
./prana ctl profile <VALUE>            # ACPI platform_profile (validated against choices)
./prana ctl epp <VALUE>                # CPU energy_performance_preference (all CPUs; string or 0..=255)
./prana ctl kbd <LEVEL>                # keyboard backlight brightness (0..=max_brightness)
./prana ctl charge-type <Fast|Standard|Long_Life>
                                       # opt-in BAT0/charge_types control
./prana ctl udev-rules                 # print minimal 90-prana-yoga-83dn.rules to stdout
./prana ctl auto-power-rules [--ac balanced] [--battery quiet]
                                       # print 91-prana-auto-power.rules for AC/battery auto-switching

# Speaker tuning (Lenovo Windows 11 Dolby PipeWire profiles; music / dynamic)
./prana audio status [--json]          # show active Dolby profile, available modes, and 4-amp status
./prana audio set <music|dynamic> [--dry-run] [--no-restart] [--json]
                                       # switch Dolby speaker filter (restart-free unit supported)
./prana audio unit                     # print restart-free pipewire -c speaker-tuning user unit

# Agent runtime (pure safe Blood stdlib)
./prana mcp [--allow-write]            # stdio JSON-RPC 2.0 MCP server (read-only by default)
./prana daemon [--socket PATH]         # 0600 Unix socket daemon with rolling ring buffer & expiring Tier-1 leases
```

All `--json` responses use `schema_version: 2`, including stdout JSON error envelopes on failure.

Normalized exit codes:
- `0`: `ok`, `warn`, `needs_root` (read-only probes), `dry_run_ready`, `staged`, `unstaged`, `nothing_staged`, or successful control action
- `1`: diagnostic `fail`, blocked gate, or command/I/O error
- `2`: invalid CLI argument, value, preset, audio mode, or out-of-range level
- `3`: `needs_root` on a mutating command
- `4`: guard rejection (`NotTargetModel`) or optimistic concurrency `StateConflict` (`--expect-previous`)

## Blood Safety Architecture

- **Capability services (`src/sysfs.blood`):** `SysfsRead`, `SysfsWrite`, and `AccessProbe` separate read-only and mutating effects, with forwarding middleware (`SysfsWrite.DryRun`, `SysfsWrite.Journal` with `rollback()`, and `SysfsRead.Audit`).
- **Linear firmware permits (`src/fw/stage.blood`):** namespace-sealed `linear struct StagePermit` (minted only after all 10 hard gates pass) and `linear struct StagedCapsule` (compiler-enforced consumption via `commit_armed(move s)` or `rollback(move s)`), preserving post-rename FAT32 `sha256sum` read-back.
- **Exhaustive crash testing (`src/fw/stage_tests.blood`):** `std.sim.SimDisk` + `std.sys.SimFs` + `std.sim.sim_fs_cut_sweep()` and `SimFsFaults` (`eio_at`, `short_write_at`, `space`) prove fail-closed invariants across every write/sync/rename barrier.
- **Zero-alloc binary parsers & SIMD:** `@budget(max_heap_allocs: 0)` parsers with `std.Tape` property tests for EDID 1.4/CEA-861 (`src/hw/edid.blood`) and SMBIOS/ACPI (`src/hw/tables.blood`), zero-copy `mmap_ro_os` firmware inspection (`src/fw/inspect.blood`), single-pass `bsdtar -tvf --numeric-owner`, and `std.simd.u8x32` `$` marker scanning (`src/fw/insyde.blood`).
- **Flight Recorder (`src/flight.blood`):** `SysfsRead.Record` saves zstd-compressed `PRNT` trace bundles (`bind.Pack` + `std.compress.zstd`) for deterministic offline replay on `std.sys.Fs.Empty` via `SysfsRead.Replay`.
- **Capability-isolated MCP & Daemon:** `src/mcp.blood` statically restricts read-only tools to `SysfsRead` and gates write tools behind `--allow-write` + `dry_run: true`; `src/daemon.blood` serves a `0600` Unix socket with auto-expiring Tier-1 leases.

## Verified Live ESRT Target (Yoga Pro 9 16IMH9 / `83DN`)

- `entry3` `[SystemFirmware]`: `be248459-caf2-4b09-af02-69b6a49974c1`, current `0x72055032` (`NKCN32WW`) -> package `$ESRT` `0x72055035` (`NKCN35WW`), `min=0x52430000`, `flags=0x0` (wrapped with `0x00050000` `PERSIST_ACROSS_RESET | INITIATE_RESET`).

## Omarchy Integration (Strictly Opt-In)

- **Agent skill:** `ln -sfn "$PWD/skill" ~/.agents/skills/prana` (see [skill/SKILL.md](skill/SKILL.md) and [docs/agent-integration.md](docs/agent-integration.md)).
- **Hooks & display helper:** `hooks/battery-low-prana.sh` (`~/.config/omarchy/hooks/battery-low.d/prana.sh`) and `hooks/prana-display-ac.sh` (`~/.local/bin/prana-display-ac`); see [docs/omarchy-hooks.md](docs/omarchy-hooks.md).
- **udev rules:** minimal 7-attribute `90-prana-yoga-83dn.rules` and optional `91-prana-auto-power.rules`; see [docs/udev-rules.md](docs/udev-rules.md).
- **Bar widget:** [mark-groves/omarchy-prana](https://github.com/mark-groves/omarchy-prana) (`markgroves.prana`):
  ```sh
  omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
  omarchy bar put markgroves.prana --before omarchy.power
  ```

## Docs

- [docs/agent-integration.md](docs/agent-integration.md) — v2 JSON contract, exit codes, autonomy tiers, MCP/daemon, Blood safety architecture
- [docs/omarchy-hooks.md](docs/omarchy-hooks.md) — opt-in hooks, AC/battery `eDP-1` refresh/VRR helper, and widget notes
- [docs/udev-rules.md](docs/udev-rules.md) — minimal udev privilege boundary and revert steps
- [docs/phase2-no-arch-pkgs.md](docs/phase2-no-arch-pkgs.md) — zero-Arch-package firmware design note
- [skill/SKILL.md](skill/SKILL.md) — Omarchy-native agent skill

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
