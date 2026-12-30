# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**A fast, single-binary Linux hardware companion, causal diagnostics engine, firmware manager, and AI-agent hardware plane — written in pure safe [Blood](https://github.com/anomalyco/blood).**

Built first for the **Lenovo Yoga Pro 9 16IMH9 (`LENOVO` / `83DN`)** running [Omarchy](https://omarchy.org) Linux, with an expanding multi-vendor hardware discovery layer and deterministic offline trace replay designed to grow across modern Linux laptops.

---

## What Is Prana?

Modern hybrid-GPU Linux laptops are notoriously finicky. Battery drain spikes for no obvious reason, an NVIDIA dGPU wakes up silently and refuses to enter `D3cold`, `thermald` clamps package power limits, `power-profiles-daemon` drifts out of sync with CPU EPP, smart-amp speakers sound tinny, and updating the BIOS normally means installing `fwupd` or dual-booting Windows.

**`prana` turns all of that opaque kernel, ACPI, PCI, audio, and UEFI state into one fast, trustworthy, scriptable, and agent-ready tool:**

- **Instant visibility, zero guesswork:** One command (`prana status`) gives you a live snapshot of power draw, battery health, `thermald` PL1 clamping, fan RPMs, profile/EPP drift, NVIDIA `D3cold` state and wake-locking PIDs, 4-amp Dolby speaker readiness, and hardware control writability.
- **Root-cause analysis, not just raw dumps:** `prana explain` correlates signals across subsystems into ranked causal chains (with confidence scores, observability gaps, and safety-tiered remediations), while `prana probe-burst` runs a 1–10 second micro-experiment to catch transient dGPU wakes and wattage spikes.
- **Safe, zero-bloat UEFI BIOS updates:** `prana fw` checks Lenovo's official catalog over HTTPS, inspects 7z-SFX `.exe` / `.cab` / Insyde `.fd` / `.cap` images using zero-copy `mmap`, cross-checks your live UEFI ESRT table, stages verified UEFI Capsule-on-Disk updates onto the ESP, and registers a read-only post-reboot verification check — **without `fwupd`, `innoextract`, `cabextract`, `7z`, or Windows**.
- **One-command power, hardware & audio control:** Switch unified power presets (`quiet` / `balanced` / `performance`), toggle battery conservation, camera killswitch, Fn-Lock, always-on USB, keyboard backlight, and charge type with `--dry-run`, `--expect-previous` compare-and-swap, and `--verify-seconds` auto-rollback — plus restart-free Lenovo Dolby PipeWire speaker switching (`music` / `dynamic`) that won't drop calls or streams.
- **AI-first by design:** Every command speaks a versioned `schema_version: 2` JSON contract with normalized exit codes (`0`–`4`) and structured stdout error envelopes. Ships with a pure-`std` stdio **MCP server** (`prana mcp`), a `0600` Unix-socket **user daemon** (`prana daemon`) with expiring Tier-1 leases, redacted **incident bundles** (`prana bundle`), and an Omarchy **agent skill** (`skill/SKILL.md`).
- **Offline hardware debugging via FlightRecorder:** `prana trace record` captures a compressed `.prana-trace` of a laptop's sysfs session so anyone (or any agent) can run `prana trace replay` deterministically on an empty filesystem — making it possible to diagnose bugs and add new laptop profiles without physical access to the machine.

---

## See It in Action

```text
$ prana status
Model  : LENOVO 83DN (Yoga Pro 9 16IMH9) | BIOS: NKCN35WW
Power  : AC | BAT0 94% (Not charging, 0.00 W, health=93.8%) | charge=Long_Life | conserve=on
Thermal: pkg=48C | eff_pl1=80.00 W (nominal) | fans=2100 / 2300 RPM
Profile: preset=balanced (profile=balanced, epp=balance_performance) | ppd=balanced
dGPU   : suspended (control=auto) | clients=0
Audio  : mode=music | 4-amp | restart-free | ready=true
Summary: 15 ok, 0 warn, 0 fail, 3 needs_root
```

Need to hunt down why your laptop is pulling 25 W on battery?

```sh
# 1. Get causal root-cause chains + ranked remediations
prana explain

# 2. Catch intermittent dGPU wake-locks and p95 wattage spikes over 5 seconds
prana probe-burst --seconds 5

# 3. Watch live power draw, fans, thermal preset, and active dGPU PIDs in real time
sudo prana watch

# 4. Package a redacted incident bundle (no serials or GPU UUIDs) for an AI agent or bug report
prana bundle --out ~/prana-incident
```

---

## Quick Start

### Prerequisites

- **Blood compiler:** `v0.0.26` (see [blood](https://github.com/anomalyco/blood); on Omarchy, keep it current with a `post-update.d` hook — see [docs/omarchy-hooks.md](docs/omarchy-hooks.md)).
- **Standard Linux host tools (already pre-installed):** `clang`, `curl`, `sha256sum`, `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`.
- **Zero Arch package dependencies:** `prana` never installs or invokes `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, `cabextract`, or `7z`, and never modifies `/usr/share/omarchy/`.

### Build & Install

```sh
# Verify toolchain, lints, unit tests, and property fuzzers
blood check && blood lint && blood test && blood test --fuzz 10

# Build a size-optimized single binary
blood build --opt z -o prana

# Option A: Install for your user on PATH
install -Dm755 prana ~/.local/bin/prana

# Option B: Install system-wide (required if you enable root udev auto-power rules)
sudo install -Dm755 -o root -g root prana /usr/local/bin/prana
```

Verify your install:

```sh
prana --version
prana status
prana doctor --only-issues
```

> [!TIP]
> Read-only probes work immediately without `sudo` and cleanly report root-only paths (ESRT attributes, Intel RAPL energy counters, `pmc_core` debugfs, full `/proc` PID scans) as `needs_root` instead of crashing. Run `sudo prana doctor` or `sudo prana watch` whenever you want complete privileged telemetry.

---

## Command Reference

All commands assume `prana` is on your `PATH`, support `--json` (`schema_version: 2`, including structured stdout JSON error envelopes), and accept `--sysroot DIR` where applicable for deterministic snapshot/testing runs.

### Diagnostics, Telemetry & Causal Analysis (Read-Only)

| Command | Description |
| --- | --- |
| `prana status [--json]` | Single atomic v2 snapshot: power, thermals, `thermald` clamp, PPD drift, dGPU, audio, controls, and active issues |
| `prana doctor [--only-issues] [--json]` | Full hardware health report or compact issue-only view with stable finding IDs |
| `prana explain [--json]` | Hypothesis-driven causal chains, confidence scores, observability gaps, and tiered remediations |
| `prana probe-burst [--seconds N] [--json]` | Active `1..10s` micro-experiment measuring mean/p95 draw, dGPU active duty %, new vs persistent GPU clients, and temp delta |
| `prana watch [--interval-ms 1000] [--count N] [--ring N] [--no-clear] [--json]` | Deadline-paced live monitor (battery/RAPL watts, fans, dGPU `D3cold` deltas, clients) with optional anomaly ring buffer and NDJSON streaming |
| `prana gpu clients [--json]` | List processes holding open file descriptors on dGPU DRM or NVIDIA nodes |
| `prana esrt [--json]` | Inspect UEFI ESRT firmware table entries (`sudo` for full GUID/version attributes) |
| `prana tables [--json]` | Zero-alloc pure-Blood SMBIOS (Types 0/1/4/17, serials redacted) & ACPI (`FACP`/`BGRT`) parser |

### Incident Bundles, Diffs, Post-Reboot & Offline Replay

| Command | Description |
| --- | --- |
| `prana snapshot --out DIR [--json]` | Capture a sanitized `--sysroot`-shaped snapshot (omits GPU UUIDs & DMI/battery/EDID serials) + redaction attestation |
| `prana diff <BASE_DIR> <CUR_DIR> [--json]` | Structured delta of issues, BIOS, ESRT, profile, thermals, dGPU, audio, and S0ix between two snapshots or live `/` |
| `prana bundle --out DIR [--json]` | Write a complete redacted incident package (`status`, `doctor_issues`, `explain`, `snapshot`, `remediation_plan`, `redaction`) |
| `prana notify --bundle DIR [--dry-run] [--json]` | Strict-argv `omarchy-notification-send` dispatcher (up to 3 safe actions, zero shell interpolation) |
| `prana reboot-verify --bundle DIR [--register] [--json]` | Save a pre-reboot snapshot and generate a strictly read-only `post-reboot.md` for `omarchy agent resume` |
| `prana trace record <FILE> [--json]` | Record a `doctor` session into a zstd-compressed `.prana-trace` flight-recorder bundle |
| `prana trace replay <FILE> [--json]` | Deterministically replay a `.prana-trace` on an empty filesystem with zero host access |

### UEFI Firmware Lifecycle (Dry-Run by Default)

```sh
prana fw check [--json]              # Check Lenovo's official catalog over HTTPS + SHA-256
prana fw inspect <FILE> [--json]     # Read-only mmap inspect .exe (7z-SFX), .cab, .fd, or .cap
prana fw download [--out DIR]        # Download & SHA-256-verify package (default: $XDG_CACHE_HOME/prana/fw)
prana fw stage <FILE>                # Dry-run: verify all 14 hard gates & show capsule plan (default --esp /boot)
sudo prana fw stage <FILE> --apply   # Tier-2 human-gated: write ESP capsule, verify SHA-256 read-back & arm OsIndications
prana fw unstage                     # Dry-run: inspect staged prana-*.cap files and OsIndications state
sudo prana fw unstage --apply        # Tier-2 human-gated: disarm OsIndications & remove prana-*.cap files
```

> [!IMPORTANT]
> `prana` **never** writes SPI flash directly. `fw stage --apply` stages Lenovo's unmodified Authenticode-signed image wrapped in a standard `EFI_CAPSULE_HEADER` onto the ESP and arms UEFI `OsIndications` (`0x04`). On reboot, UEFI itself verifies the cryptographic signature before flashing — and before reboot, `sudo prana fw unstage --apply` reverts it cleanly.

### Hardware Controls (Opt-In Sysfs Writes)

All mutating `prana ctl` commands support `--dry-run`, `--expect-previous <VAL>` (compare-and-swap, exits `4` on conflict), `--verify-seconds <N>` (verify persistence & auto-rollback on battery-draw regression), `--force`, `--json`, and `--sysroot DIR`.

```sh
prana ctl status [--json]                             # Show all knobs, active preset, and write-access status
prana ctl preset <quiet|balanced|performance>         # Set platform_profile + all-CPU EPP atomically (fail-closed)
prana ctl auto-power [--ac PRESET] [--battery PRESET] # Apply AC or battery preset from live power supply state
prana ctl conservation <on|off>                       # Battery conservation mode (also accepts 1|0|true|false)
prana ctl camera <on|off>                             # Camera power killswitch
prana ctl fn-lock <on|off>                            # Fn-Lock toggle
prana ctl usb-charging <on|off>                       # Always-on USB charging
prana ctl profile <VALUE>                             # ACPI platform_profile (validated against live choices)
prana ctl epp <VALUE>                                 # CPU energy_performance_preference (all CPUs; string or 0..=255)
prana ctl kbd <LEVEL>                                 # Keyboard backlight brightness (0..=max_brightness)
prana ctl charge-type <Fast|Standard|Long_Life>       # Battery charge type (opt-in BAT0/charge_types)
prana ctl udev-rules                                  # Print minimal 90-prana-yoga-83dn.rules to stdout
prana ctl auto-power-rules [--ac balanced] [--battery quiet]
                                                      # Print 91-prana-auto-power.rules for AC/battery auto-switching
```

### Speaker Tuning (Lenovo Dolby PipeWire Profiles)

```sh
prana audio status [--json]                           # Show active Dolby profile, available modes & 4-amp status
prana audio set <music|dynamic> [--dry-run] [--no-restart] [--json]
                                                      # Switch Dolby speaker filter (restart-free unit supported)
prana audio unit                                      # Print restart-free pipewire -c speaker-tuning systemd user unit
```

### AI Agent & Daemon Runtime

```sh
prana mcp [--allow-write]                             # Pure-std stdio JSON-RPC 2.0 MCP server (read-only by default)
prana daemon [--socket PATH] [--interval-ms 2000] [--ring 120]
                                                      # 0600 Unix socket daemon with rolling ring buffer & expiring Tier-1 leases
```

### Exit Codes

| Exit Code | Meaning |
| --- | --- |
| `0` | Success (`ok`, `warn`, `needs_root` on read-only probes, `dry_run_ready`, `staged`, `unstaged`, `nothing_staged`) |
| `1` | Diagnostic `fail`, blocked firmware gate, or command/I/O error |
| `2` | Invalid CLI argument, flag, value, preset, audio mode, or out-of-range level |
| `3` | `needs_root` on a mutating command |
| `4` | Hardware guard rejection (`NotTargetModel`) or optimistic concurrency conflict (`StateConflict` via `--expect-previous`) |

---

## Hardware Support & Live Verification

### Verified End-to-End Target: Lenovo Yoga Pro 9 16IMH9 (`LENOVO` / `83DN`)

- **UEFI Capsule-on-Disk BIOS Update (Verified Live):** Successfully flashed `NKCN32WW` (`0x72055032`) → **`NKCN35WW`** (`0x72055035`) and EC `1.29` → **`1.30`** on `entry3` (`be248459-caf2-4b09-af02-69b6a49974c1`) using `prana fw download` → `prana reboot-verify --register` → `sudo prana fw stage --apply`, with `Capsule0000` reporting `status_code=0` (`Success`) and automatic post-reboot verification catching EC `charge_type` reset drift.
- **Audio:** Verified live with 4-woofer TI `TAS2781` smart-amp initialization and restart-free Dolby **Music / Dynamic** switching via `prana-speaker-tuning.service`.
- **Power & Controls:** Verified live with wheel-writable `udev` permissions, AC/battery auto-preset switching, conservation mode persistence, and `omarchy-prana` bar integration.

### Path to Multi-Laptop Support

While mutating controls and firmware staging currently guard fail-closed on `LENOVO / 83DN`, `prana`'s discovery layer (`src/hw/discovery.blood`) already auto-discovers PCI iGPU/dGPU devices, system power supplies, backlights, PCI audio controllers, and platform backends (`ideapad_acpi`, `thinkpad_acpi`, `asus-nb-wmi`, `dell-laptop`, generic `platform-profile`). Combined with `prana trace record` / `replay`, adding verified profiles for other Linux laptops doesn't require physical access to the hardware.

---

## Why Pure Safe Blood?

`prana` is built to showcase what Blood's compile-time safety and simulation primitives make possible for real Linux systems tooling — with **zero `unsafe` blocks** across the entire codebase:

- **Compile-time capability separation (`src/sysfs.blood`):** `SysfsRead`, `SysfsWrite`, and `AccessProbe` statically separate observation from mutation. Read-only probes and read-only MCP tools cannot invoke write operations — attempting to do so is a compile error. Forwarding middleware layers (`SysfsWrite.DryRun`, `SysfsWrite.Journal` with LIFO `rollback()`, `SysfsRead.Audit`, and `SysfsRead.Record`) compose cleanly in a single `provide`.
- **Linear firmware permits (`src/fw/stage.blood`):** Namespace-sealed `linear struct StagePermit` can only be minted after all hard safety gates pass, and `linear struct StagedCapsule` must be explicitly consumed by `commit_armed(move s)` or `rollback(move s)` on every control-flow path — enforced by the compiler, not programmer discipline.
- **Exhaustive power-loss crash testing (`src/fw/stage_tests.blood`):** Runs the real `stage_firmware` flow inside `std.sim.SimDisk` + `std.sys.SimFs` + `std.sim.sim_fs_cut_sweep()` with fault injection (`eio_at`, `short_write_at`, `space`), proving fail-closed invariants across every write/sync/rename barrier during `blood test`.
- **Zero-alloc & SIMD binary parsers:** `@budget(max_heap_allocs: 0)` parsers with `std.Tape` property fuzz tests for EDID 1.4/CEA-861 (`src/hw/edid.blood`) and SMBIOS/ACPI (`src/hw/tables.blood`), zero-copy `mmap_ro_os` firmware inspection (`src/fw/inspect.blood`), single-pass `bsdtar -tvf --numeric-owner`, and `std.simd.u8x32` `$` marker scanning (`src/fw/insyde.blood`).
- **Deterministic FlightRecorder (`src/flight.blood`):** Serializes real sysfs probes with `bind.Pack` + `std.compress.zstd` into `.prana-trace` bundles that replay deterministically against `std.sys.Fs.Empty`.
- **Audited external trust boundaries:** Firmware HTTPS downloads and SHA-256 verification delegate to host `curl --proto =https --tlsv1.2` and `sha256sum` — never unaudited Blood TLS or crypto.

---

## Omarchy Ecosystem Integration (Strictly Opt-In)

Everything integrates cleanly under user-owned paths without touching `/usr/share/omarchy/`:

- **Bar Widget ([mark-groves/omarchy-prana](https://github.com/mark-groves/omarchy-prana)):** Live Omarchy shell bar indicator & popup cockpit powered by a single atomic `prana status --json` call:
  ```sh
  omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
  omarchy bar put markgroves.prana --before omarchy.power
  ```
- **Omarchy Agent Skill:** Symlink [skill/](skill/SKILL.md) so AI agents automatically know `prana`'s read-only-first workflow, JSON schemas, and Tier 0/1/2 safety boundaries:
  ```sh
  ln -sfn "$PWD/skill" ~/.agents/skills/prana
  ```
- **Hooks & Display Helper:** Low-battery drop-in (`hooks/battery-low-prana.sh`) and AC/battery `60Hz`/`165Hz` + VRR helper (`hooks/prana-display-ac.sh`) — see [docs/omarchy-hooks.md](docs/omarchy-hooks.md).
- **Minimal udev Rules:** Grant `wheel` write access to only the 7 managed sysfs knobs (plus optional AC/battery auto-power switching) — see [docs/udev-rules.md](docs/udev-rules.md).

---

## Documentation

| Document | Contents |
| --- | --- |
| [docs/agent-integration.md](docs/agent-integration.md) | `schema_version: 2` JSON contract, exit codes, autonomy tiers, MCP server, user daemon, and Blood safety architecture |
| [docs/omarchy-hooks.md](docs/omarchy-hooks.md) | Opt-in low-battery hook, AC/battery `eDP-1` refresh/VRR helper, Blood update hook, and bar widget integration |
| [docs/udev-rules.md](docs/udev-rules.md) | Minimal 7-attribute udev privilege boundary, auto-power rules, and revert steps |
| [docs/phase2-no-arch-pkgs.md](docs/phase2-no-arch-pkgs.md) | Zero-Arch-package UEFI Capsule-on-Disk architecture and live `NKCN32WW` → `NKCN35WW` verification record |
| [skill/SKILL.md](skill/SKILL.md) | Ready-to-link Omarchy agent skill specification |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Local verification gates, deterministic testing guidelines, and PR workflow |
| [SECURITY.md](SECURITY.md) | Security boundaries, threat model, and private vulnerability reporting |

---

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
