# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**One tiny, ultra-fast tool that makes modern Linux laptops actually feel great to own — and gives AI agents safe eyes and hands on your hardware.**

Built in pure safe **[Blood](https://github.com/anomalyco/blood)** (`v0.0.28`) for modern Linux laptops and desktops — across AMD, Intel, NVIDIA, ThinkPad, Lenovo Yoga, ASUS, Dell, and Framework/ChromeOS EC hardware — with first-class [Omarchy](https://omarchy.org) integration and full end-to-end verification on the **Lenovo Yoga Pro 9 16IMH9 (`83DN`)**.

---

## What Is Prana?

If you've ever put Linux on a modern high-end laptop, you know the frustration:
- Your battery drains twice as fast as it should, and you have no idea why.
- The dedicated NVIDIA GPU wakes up in the background and silently chews through 20+ watts.
- Your laptop's 6-speaker smart-amp audio sounds flat and tinny, or switching audio profiles cuts off your call.
- Power modes silently fight each other between the BIOS, CPU, and desktop daemons.
- Updating your BIOS means either installing heavy firmware daemons that don't support your laptop anyway, or keeping Windows around just to flash firmware.

Usually, solving those problems means juggling ten cryptic Linux utilities (`sensors`, `upower`, `nvidia-smi`, `fuser`, `dmidecode`, `efibootmgr`, `wpctl`, `powerprofilesctl`, and dozens of hidden `/sys` files) and guessing what connects to what.

**`prana` replaces all of that guesswork with a single ~2.88 MB native command:**

- **Instant clarity:** Run `prana status` to see your machine's entire hardware picture — battery draw and health (including dual & µAh batteries, or battery-less desktops), CPU temperature (Intel & AMD `k10temp`), fan speeds, power profile drift, whether your discrete GPU is truly asleep (NVIDIA multi-GPU, AMD `amdgpu`, Intel `i915`/`xe`), and speaker health — in under 40 milliseconds.
- **Answers, not just numbers:** Run `prana explain` to get plain-English root causes (*why* power is high or *what* woke up the dGPU) with ranked, safety-checked fixes. Run `prana probe-burst` to catch sneaky intermittent spikes over a few seconds.
- **Effortless everyday control:** Switch between `quiet`, `balanced`, and `performance` presets with one command, manage standard Linux battery charge thresholds (`charge_control_{start,end}_threshold`) or conservation mode, toggle keyboard backlights (`*:kbd_backlight`), and switch Dolby speaker tuning (`music` ↔ `dynamic`) **without interrupting your music or calls**. Standard Linux knobs work out of the box on any Linux host without `--force`.
- **BIOS updates from Linux, no Windows or `fwupd` needed:** On supported Lenovo Yoga `83DN` hardware, `prana` checks Lenovo's official catalog over HTTPS, verifies cryptographic checksums, checks 14 hardware safety gates, stages a UEFI Capsule-on-Disk update via crash-safe `AtomicFile.commit_durable_staged`, and verifies everything came back healthy after reboot — **proven end-to-end on real hardware**. On other Linux machines, `prana fw check` inspects live UEFI ESRT/capsule readiness and provides LVFS and local-capsule guidance.
- **Built for AI-first Linux (Omarchy, standard DEs & MCP):** Every command speaks clean, structured JSON (`--json`, including structured JSON flag-parse errors) with safety guardrails built in. Desktop notifications prefer `omarchy-notification-send` and fall back cleanly to standard `notify-send --` (strict argv with `--` option terminator) on non-Omarchy DEs. Point an AI assistant at `prana` (via the built-in MCP server with 11 read-only tools or the Omarchy skill) and it can diagnose battery drain, test a reversible tweak, verify it worked, and automatically roll back if anything regresses — while **never** being allowed to touch high-risk actions like firmware flashing without your explicit approval.

---

## Why This Unlocks Broader Linux Laptop Adoption

Fixing Linux quirks on modern laptops has always had one huge bottleneck: **a developer normally has to physically own that exact laptop to debug it.**

`prana` is designed to break that bottleneck with **FlightRecorder** (`prana trace record` / `prana trace replay`) and redacted incident bundles (`prana bundle`):

1. Someone running Linux on a tricky laptop runs one command to capture a **privacy-redacted recording** of their machine's hardware state (all serial numbers and hardware UUIDs stripped automatically).
2. A maintainer — or an AI coding agent — replays that exact laptop's hardware snapshot offline on an empty filesystem, diagnoses the quirk, writes the fix, and tests it in CI **without ever needing physical access to the laptop**.

`prana` combines single-pass hardware discovery (`SysfsInventory` in `src/hw/discovery.blood`) with a declarative quirk table (`src/hw/quirks.blood`) that keeps Lenovo Yoga Pro 9 16IMH9 (`83DN`) specifics cleanly isolated from generic Linux support — making multi-vendor laptop and desktop support straightforward to extend and verify in CI.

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

Everyday commands feel natural and predictable:

```sh
# Find out WHY battery drain or heat is elevated
prana explain

# Watch live watts, fans, power mode, and what's waking your NVIDIA GPU
sudo prana watch

# Switch power preset (updates motherboard thermal profile + CPU efficiency together)
prana ctl preset quiet

# Switch speaker tuning without restarting PipeWire or dropping audio
prana audio set dynamic

# Check if Lenovo has a newer BIOS for your laptop
prana fw check
```

---

## Powered by Blood — And Why That Matters

`prana` isn't just a Linux utility — it's a real-world showcase of what the **[Blood](https://github.com/anomalyco/blood)** programming language makes possible for systems software.

### Tiny, Instant, Zero Bloat (Measured Live on Linux `x86_64`)

| Metric | Measured Result |
| --- | --- |
| **Single native binary** | **~2.88 MB** portable release build (`BLOOD_CPU=generic blood build --opt z`; includes CLI, binary parsers, causal engine, zstd FlightRecorder, MCP server, and multiplexed Unix daemon) |
| **Runtime dependencies** | **`libc.so.6` only** — no Python, Node, JVM, `libssl`, `libzstd`, or extra Arch packages |
| **Compile-time sandbox** | **Zero FFI** — `package.blood` (`v0.2.0`, `toolchain: "0.0.28"`) locks capabilities to `[.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler]` |
| **Memory footprint** | **~4.3 MB total RSS** while actively monitoring — only **~276 KB** private heap/stack |
| **Speed** | **< 1 ms** for fast probes (`tables`, `audio status`), **~4 ms** for hardware controls, **~38 ms** for a full-system `status` snapshot (with parallel `doctor` probing via `std.tasks.PoolTasks`) |
| **`unsafe` code & lint** | **Zero `unsafe`** across ~47,000+ lines of Blood; strict `blood-lint.json` (`{"lexicon": true}`, zero `allow` suppressions, `blood lint` = `0 warnings, 0 advice`, `blood lint --dead` = `0 dead`) |
| **Automated verification** | **362 tests** (`--dev`, `--release`, `--guard`, `--asan`, `--ubsan`, `--fuzz 100`) + **4 `blood bench` microbenchmarks** in `src/bench.blood` |

### Safety Guarantees You Don't Normally Get in Systems Tools

- **Read-only is enforced by the compiler:** Diagnostics and read-only AI tools are statically separated from write operations. If read-only code ever tries to modify hardware settings or `/boot`, **it won't even compile**.
- **Unforgeable firmware safety ("linear types"):** Blood's linear types make it a compile-time error to stage a BIOS capsule without passing every safety gate — or to forget to roll back a half-staged update if any step fails.
- **Built-in power-loss crash simulation:** During normal `blood test` runs, Blood simulates cutting power before and after every write, sync, and rename on a virtual disk — proving in milliseconds that a sudden power loss while staging a BIOS update cannot leave your system in a broken state.
- **Zero-allocation binary parsers + built-in fuzzing:** Raw firmware and hardware table parsers (SMBIOS, ACPI, EDID, Insyde BIOS) are compiler-verified to allocate zero heap memory and are continuously fuzz-tested in CI.

Want the full technical breakdown and benchmarks? Read **[Why Blood? Performance & Safety Architecture](docs/architecture-and-blood.md)**.

---

## Quick Start

### Prerequisites

- **[Blood](https://github.com/anomalyco/blood) `v0.0.28`** (the compiler used to build `prana`)
- Standard pre-installed Linux utilities (`clang`, `curl`, `sha256sum`, `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`)
- **Zero extra Arch packages required** — `prana` never installs `fwupd`, `innoextract`, `cabextract`, or `7z`, and never touches `/usr/share/omarchy/`.

### Build & Install

```sh
# 1. Run checks, strict lint, tests, fuzzers, and microbenchmarks
blood check && blood lint && blood lint --dead && blood test && blood test --fuzz 100

# 2. Build a compact, portable, self-contained binary
BLOOD_CPU=generic blood build --opt z -o prana

# 3. Install onto your PATH (choose one)
install -Dm755 prana ~/.local/bin/prana                      # User install
sudo install -Dm755 -o root -g root prana /usr/local/bin/prana  # System-wide (needed for auto-power udev rules)
```

### Try It Safely (100% Read-Only)

```sh
prana status                 # Instant hardware overview
prana doctor --only-issues   # Show only warnings or failures
prana explain                # Root-cause analysis & suggested fixes
prana watch                  # Live dashboard (Ctrl+C to exit)
```

> [!TIP]
> `prana` runs cleanly without `sudo` and clearly labels root-only sensors (Intel RAPL watts, UEFI ESRT details, full system PID visibility) as `needs_root` rather than failing. Use `sudo prana doctor` or `sudo prana watch` whenever you want complete privileged visibility.

---

## Essential Commands

| What You Want to Do | Command |
| --- | --- |
| Get a full hardware snapshot | `prana status` |
| See only warnings & problems | `prana doctor --only-issues` |
| Understand *why* something is wrong | `prana explain` |
| Catch intermittent battery/GPU spikes | `prana probe-burst --seconds 5` |
| Watch live watts, fans & GPU sleep | `sudo prana watch` |
| Switch power preset (`quiet` / `balanced` / `performance`) | `prana ctl preset quiet` |
| Protect battery health (~80% cap on AC) | `prana ctl conservation on` |
| Switch Dolby speaker mode (`music` / `dynamic`) | `prana audio set music` |
| Check for official BIOS updates | `prana fw check` |
| Dry-run a BIOS capsule update check | `prana fw stage <FILE>` |
| Package a redacted report for an AI agent | `prana bundle --out ~/prana-report` |
| Record an offline hardware trace | `prana trace record laptop.prana-trace` |
| Start the AI MCP server (11 read-only tools by default) | `prana mcp` |
| Query or manage the user hardware daemon & leases | `prana daemon status` / `prana daemon lease list` |

Every command supports `--json` for scripts and AI agents. See the **[Complete CLI Reference](docs/cli-reference.md)** for all commands, flags, firmware workflows, daemon options, and exit codes.

---

## Hardware Support

- **Heterogeneous Linux Hardware (Laptops & Desktops):**
  - **CPUs, Thermals & GPUs:** Supports AMD (`amd-pstate-epp`, `k10temp`, `amdgpu`), Intel (`i915`, `xe`), NVIDIA (including multi-GPU hosts), dual & µAh batteries, and battery-less desktops via single-pass `SysfsInventory` discovery (`src/hw/discovery.blood`).
  - **Platform EC Backends:** Auto-discovers `thinkpad_acpi`, `asus-nb-wmi`, `dell-laptop`, `cros_ec`, `ideapad_acpi`, and generic ACPI `platform_profile`.
  - **Standard Controls Without `--force`:** Standard Linux knobs (`platform_profile`, `cpu_epp`, `charge_control_{start,end}_threshold` via `charge-start-threshold` `0..=99` and `charge-end-threshold` `1..=100` with `start < end` cross-threshold validation, `*:kbd_backlight`, `preset`, `auto-power`) work directly on any Linux host without `--force`. `prana ctl udev-rules` generates dynamic, device-scoped `90-prana.rules` tailored to the hardware discovered on your machine.
  - **Desktop & Firmware Flexibility:** `prana notify` uses `omarchy-notification-send` when available and falls back cleanly to standard Linux `notify-send --` (strict argv with `--` option terminator, zero shell interpolation) on non-Omarchy DEs; `prana fw check` provides LVFS and local-capsule guidance on non-Lenovo hosts.
- **Verified End-to-End Flagship — Lenovo Yoga Pro 9 16IMH9 (`LENOVO` / `83DN`):**
  - Model-specific quirks are isolated in a declarative quirk table (`src/hw/quirks.blood`) so generic Linux hosts never inherit Yoga-only assumptions.
  - **BIOS & EC Firmware:** Verified live end-to-end upgrading `NKCN32WW` → **`NKCN35WW`** and EC `1.29` → **`1.30`** via pure-Blood UEFI Capsule-on-Disk, with automatic post-reboot verification catching EC charge-mode drift.
  - **Audio:** Verified live with 4-woofer TI `TAS2781` smart-amps and restart-free Dolby **Music / Dynamic** speaker switching.
  - **Power & Controls:** Verified live with passwordless `wheel` udev rules, AC/battery auto-switching, conservation mode persistence, and live bar cockpit.
  - IdeaPad-specific ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `prana ctl charge-type` (`BAT*/charge_types`, `set_charge_type_checked_cap`) remain fail-closed outside `LENOVO / 83DN` unless `--force` is passed.

---

## Omarchy Ecosystem Integration (Opt-In)

Everything lives under your own user config and **never modifies `/usr/share/omarchy/`**:

- **Live Bar Widget ([mark-groves/omarchy-prana](https://github.com/mark-groves/omarchy-prana)):** Glanceable GPU/health icon and interactive popup card for power presets, speakers, fans, and active GPU apps:
  ```sh
  omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
  omarchy bar put markgroves.prana --before omarchy.power
  ```
- **AI Agent Skill:** Let Omarchy agents automatically discover `prana`'s read-only-first workflow and safety rules:
  ```sh
  ln -sfn "$PWD/skill" ~/.agents/skills/prana
  ```
- **Passwordless Controls, Auto-Power & Hooks:** Set up minimal `udev` rules for `wheel` access, automatic AC/battery power presets, 60Hz/165Hz display refresh switching, and low-battery automation — see [docs/udev-rules.md](docs/udev-rules.md) and [docs/omarchy-hooks.md](docs/omarchy-hooks.md).

---

## Documentation

| Guide | What's Inside |
| --- | --- |
| **[CLI Reference](docs/cli-reference.md)** | Every subcommand, flag, control option, firmware workflow, and exit code |
| **[Why Blood? Performance & Safety](docs/architecture-and-blood.md)** | Live benchmarks, binary/memory footprint, capability safety, linear types, and crash simulation |
| **[Agent Integration & MCP](docs/agent-integration.md)** | `schema_version: 2` JSON contract, Tier 0/1/2 autonomy rules, MCP server, and user daemon |
| **[Omarchy Hooks & Display Helper](docs/omarchy-hooks.md)** | Low-battery automation, 60Hz/165Hz VRR switching, Blood update hook, and bar widget setup |
| **[Minimal udev Rules](docs/udev-rules.md)** | Passwordless hardware controls, AC/battery auto-power, and clean revert steps |
| **[Zero-`fwupd` Firmware Design](docs/phase2-no-arch-pkgs.md)** | How `prana` inspects and stages UEFI capsules safely without Arch packages + live flash record |
| **[Omarchy Agent Skill](skill/SKILL.md)** | Ready-to-link agent skill instructions |
| **[Contributing](CONTRIBUTING.md)** & **[Security](SECURITY.md)** | Local CI gates, testing guidelines, threat model, and vulnerability reporting |

---

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
