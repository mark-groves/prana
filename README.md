# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**One tiny, ultra-fast tool that makes modern Linux laptops actually feel great to own — and gives AI agents safe eyes and hands on your hardware.**

Built in pure safe **[Blood](https://github.com/anomalyco/blood)** for the **Lenovo Yoga Pro 9 16IMH9 (`83DN`)** on [Omarchy](https://omarchy.org) Linux, with an architecture designed to unlock smooth, agent-assisted hardware support across the wider Linux laptop community.

---

## What Is Prana?

If you've ever put Linux on a modern high-end laptop, you know the frustration:
- Your battery drains twice as fast as it should, and you have no idea why.
- The dedicated NVIDIA GPU wakes up in the background and silently chews through 20+ watts.
- Your laptop's 6-speaker smart-amp audio sounds flat and tinny, or switching audio profiles cuts off your call.
- Power modes silently fight each other between the BIOS, CPU, and desktop daemons.
- Updating your BIOS means either installing heavy firmware daemons that don't support your laptop anyway, or keeping Windows around just to flash firmware.

Usually, solving those problems means juggling ten cryptic Linux utilities (`sensors`, `upower`, `nvidia-smi`, `fuser`, `dmidecode`, `efibootmgr`, `wpctl`, `powerprofilesctl`, and dozens of hidden `/sys` files) and guessing what connects to what.

**`prana` replaces all of that guesswork with a single 2.6 MB native command:**

- **Instant clarity:** Run `prana status` to see your laptop's entire hardware picture — battery draw and health, CPU temperature, fan speeds, power profile drift, whether your NVIDIA GPU is truly asleep, and speaker health — in under 40 milliseconds.
- **Answers, not just numbers:** Run `prana explain` to get plain-English root causes (*why* power is high or *what* woke up the GPU) with ranked, safety-checked fixes. Run `prana probe-burst` to catch sneaky intermittent spikes over a few seconds.
- **Effortless everyday control:** Switch between `quiet`, `balanced`, and `performance` presets with one command, protect your battery lifespan with conservation mode, toggle the camera killswitch or keyboard backlight, and switch Dolby speaker tuning (`music` ↔ `dynamic`) **without interrupting your music or calls**.
- **BIOS updates from Linux, no Windows or `fwupd` needed:** `prana` checks Lenovo's official catalog over HTTPS, verifies cryptographic checksums, checks 14 hardware safety gates, stages a UEFI Capsule-on-Disk update, and verifies everything came back healthy after reboot — **proven end-to-end on real hardware**.
- **Built for AI-first Linux (Omarchy & MCP):** Every command speaks clean, structured JSON (`--json`) with safety guardrails built in. Point an AI assistant at `prana` (via the built-in MCP server or Omarchy skill) and it can diagnose battery drain, test a reversible tweak, verify it worked, and automatically roll back if anything regresses — while **never** being allowed to touch high-risk actions like firmware flashing without your explicit approval.

---

## Why This Unlocks Broader Linux Laptop Adoption

Fixing Linux quirks on modern laptops has always had one huge bottleneck: **a developer normally has to physically own that exact laptop to debug it.**

`prana` is designed to break that bottleneck with **FlightRecorder** (`prana trace record` / `prana trace replay`) and redacted incident bundles (`prana bundle`):

1. Someone running Linux on a tricky laptop runs one command to capture a **privacy-redacted recording** of their machine's hardware state (all serial numbers and hardware UUIDs stripped automatically).
2. A maintainer — or an AI coding agent — replays that exact laptop's hardware snapshot offline on an empty filesystem, diagnoses the quirk, writes the fix, and tests it in CI **without ever needing physical access to the laptop**.

Right now, `prana` is proven end-to-end on one notoriously complex flagship laptop (Lenovo Yoga Pro 9 16IMH9). Combined with its expanding multi-vendor hardware auto-discovery (ThinkPad, Lenovo Yoga, ASUS, Dell, and generic Linux laptops), it lays the groundwork for community-verified laptop support that scales far beyond one machine.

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
| **Single native binary** | **2.6 MB** (includes CLI, binary parsers, causal engine, zstd FlightRecorder, MCP server, and background daemon) |
| **Runtime dependencies** | **`libc` only** — no Python, Node, JVM, `libssl`, `libzstd`, or extra Arch packages |
| **Memory footprint** | **~4.3 MB total RSS** while actively monitoring — only **~276 KB** private heap/stack |
| **Speed** | **< 1 ms** for fast probes (`tables`, `audio status`), **~4 ms** for hardware controls, **~38 ms** for a full-system `status` snapshot |
| **`unsafe` code** | **Zero** across ~37,400 lines of Blood (`222` tests total, including `9` property fuzzers) |

### Safety Guarantees You Don't Normally Get in Systems Tools

- **Read-only is enforced by the compiler:** Diagnostics and read-only AI tools are statically separated from write operations. If read-only code ever tries to modify hardware settings or `/boot`, **it won't even compile**.
- **Unforgeable firmware safety ("linear types"):** Blood's linear types make it a compile-time error to stage a BIOS capsule without passing every safety gate — or to forget to roll back a half-staged update if any step fails.
- **Built-in power-loss crash simulation:** During normal `blood test` runs, Blood simulates cutting power before and after every write, sync, and rename on a virtual disk — proving in milliseconds that a sudden power loss while staging a BIOS update cannot leave your system in a broken state.
- **Zero-allocation binary parsers + built-in fuzzing:** Raw firmware and hardware table parsers (SMBIOS, ACPI, EDID, Insyde BIOS) are compiler-verified to allocate zero heap memory and are continuously fuzz-tested in CI.

Want the full technical breakdown and benchmarks? Read **[Why Blood? Performance & Safety Architecture](docs/architecture-and-blood.md)**.

---

## Quick Start

### Prerequisites

- **[Blood](https://github.com/anomalyco/blood) `v0.0.26`** (the compiler used to build `prana`)
- Standard pre-installed Linux utilities (`clang`, `curl`, `sha256sum`, `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`)
- **Zero extra Arch packages required** — `prana` never installs `fwupd`, `innoextract`, `cabextract`, or `7z`, and never touches `/usr/share/omarchy/`.

### Build & Install

```sh
# 1. Run all checks, tests, and fuzzers
blood check && blood lint && blood test && blood test --fuzz 10

# 2. Build a compact, self-contained binary
blood build --opt z -o prana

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
| Start the AI MCP server (read-only by default) | `prana mcp` |

Every command supports `--json` for scripts and AI agents. See the **[Complete CLI Reference](docs/cli-reference.md)** for all commands, flags, firmware workflows, daemon options, and exit codes.

---

## Hardware Support

- **Verified End-to-End Today — Lenovo Yoga Pro 9 16IMH9 (`LENOVO` / `83DN`):**
  - **BIOS & EC Firmware:** Verified live end-to-end upgrading `NKCN32WW` → **`NKCN35WW`** and EC `1.29` → **`1.30`** via pure-Blood UEFI Capsule-on-Disk, with automatic post-reboot verification catching EC charge-mode drift.
  - **Audio:** Verified live with 4-woofer TI `TAS2781` smart-amps and restart-free Dolby **Music / Dynamic** speaker switching.
  - **Power & Controls:** Verified live with passwordless `wheel` udev rules, AC/battery auto-switching, conservation mode persistence, and live bar cockpit.
- **Expanding to More Laptops:**
  - Hardware writes fail-closed on unsupported models unless explicitly overridden.
  - Multi-vendor auto-discovery (`ideapad_acpi`, `thinkpad_acpi`, `asus-nb-wmi`, `dell-laptop`, generic ACPI `platform-profile`, PCI GPUs, backlights, and power supplies) is already built in, and `prana trace record` makes adding verified profiles for new laptops straightforward.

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
