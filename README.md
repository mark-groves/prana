# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**One tiny, ultra-fast tool that makes modern Linux laptops actually feel great to own — and gives AI agents safe eyes and hands on your hardware.**

Built in pure safe **[Blood](https://github.com/anomalyco/blood)** (`v0.0.28`) for modern Linux laptops and desktops — across AMD, Intel, NVIDIA, ThinkPad, Lenovo Yoga/Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework/ChromeOS EC, Tuxedo/Clevo, and Steam Deck hardware — with first-class [Omarchy](https://omarchy.org) integration and full end-to-end verification on the **Lenovo Yoga Pro 9 16IMH9 (`83DN`)**.

---

## What Is Prana?

If you've ever put Linux on a modern high-end laptop, you know the frustration:
- Your battery drains twice as fast as it should, and you have no idea why.
- The dedicated NVIDIA or AMD GPU wakes up in the background and silently chews through 20+ watts.
- Your laptop's smart-amp audio (`TAS2781`, Cirrus `CS35L41`/`CS35L56`, SOF/Realtek) sounds flat or drops out on Bluetooth HFP, or switching speaker presets cuts off your call.
- Power modes silently fight each other between the BIOS, CPU, and desktop daemons.
- Updating your BIOS means either installing heavy firmware daemons that don't support your laptop anyway, or keeping Windows around just to flash firmware.

Usually, solving those problems means juggling a dozen cryptic Linux utilities (`sensors`, `upower`, `nvidia-smi`, `fuser`, `dmidecode`, `efibootmgr`, `wpctl`, `pw-dump`, `hyprctl`, `powerprofilesctl`, and dozens of hidden `/sys` files) and guessing what connects to what.

**`prana` replaces all of that guesswork with a single 6.1 MiB native command:**

- **Instant clarity & interactive terminal cockpit:** Run `prana status` for a full-system hardware picture in milliseconds, or launch `prana watch` on a TTY for a **zero-FFI interactive cockpit** (live Unicode sparklines, Tier-1 preset/conservation/audio/explain/probe-burst/bundle hotkeys, Omarchy theme palette auto-sync, and `--daemon` history + live lease TTL countdowns).
- **Answers, forensics, and safe auto-fix:** Run `prana explain` to correlate root causes (*why* power is high, *what* woke the dGPU, or whether a kernel/BIOS upgrade caused a regression), `prana probe-burst` for active CPU idle/IRQ/wakeup/power-budget micro-experiments, `prana security` for a full platform-integrity audit (Secure Boot, TPM 2.0, IOMMU/DMA, kernel mitigations, ACPI WSMT/DMAR/IVRS/TPM2), and `prana fix` (dry-run by default; `--apply-safe` executes ONLY Tier-1 `autonomous_safe` remediations with CAS + `VerifyGuard` rollback).
- **Effortless everyday control, displays & composable scenes:** Switch power presets (`quiet` / `balanced` / `performance`), manage battery charge thresholds (`charge-start-threshold` / `charge-end-threshold`), control panel backlight brightness (`prana ctl brightness 60% | +10% | -10%`), inspect EDID/DisplayID 2.0 + Wayland compositors (`prana display status|ac-switch`), manage universal PipeWire EQ presets + Bluetooth codecs (`prana audio list|set|sinks|health|bt`), and compose reversible multi-knob scenes (`prana profile list|show|apply` with atomic LIFO journal rollback or auto-reverting `--ttl-ms` daemon leases).
- **Guided dry-run-first onboarding:** Run `prana setup` to audit all user and system components; `prana setup --apply` atomically installs ONLY user-owned Tier-1 files (`prana-daemon.service`, completions, skill symlink, optional Omarchy hook shim & speaker-tuning unit) while printing audited copy-paste commands for Tier-2 root udev rules — never modifying `/usr/share/omarchy/`.
- **Zero-`fwupd` BIOS & LVFS firmware lifecycle:** Supports both Lenovo's official catalog (verified end-to-end on Yoga `83DN`) and direct **LVFS (`firmware.xml.zst` + Jcat + OpenSSL/PKCS#7)** metadata/capsule downloads and generic FMP/MTM4 UEFI Capsule-on-Disk staging via crash-safe `AtomicFile.commit_durable_staged` — with zero extra Arch packages.
- **Hardware Time Machine & Passport:** Capture redacted zstd-compressed **PRNT v2** flight traces (`prana trace record|replay|inspect|audit|profile-draft`), compare traces or sysroots (`prana diff`), track longitudinal battery wear & boot/sleep history (`prana history`, `prana timeline record|list|regress|diff-last-good`), and generate shareable self-verified hardware passports (`prana passport --markdown`).
- **Built for AI-first Linux (MCP 2025-06-18 & User Daemon):** Every command speaks `schema_version: 2` JSON (`--json`). The built-in stdio MCP server exposes **20 statically isolated read-only tools** (27 with `--allow-write`), **5 subscribable resources**, and **5 diagnostic prompts**, backed by a multiplexed mode-`0600` Unix daemon with WAL-persisted auto-expiring leases, declarative policies, and live event streaming.

---

## See It in Action

```text
$ prana status
Model  : LENOVO 83DN (Yoga Pro 9 16IMH9) | BIOS: NKCN35WW
Power  : AC | BAT0 92% (Not charging, 0.00 W, health=93.8%) | charge=Long_Life | conserve=on
Thermal: pkg=48C | eff_pl1=80.00 W (nominal) | fans=2100 / 2300 RPM
Profile: preset=balanced (profile=balanced, epp=balance_performance) | ppd=balanced
dGPU   : suspended (control=auto) | clients=0
Audio  : mode=music | 4-amp | restart-free | ready=true
Summary: 20 ok, 0 warn, 0 fail, 4 needs_root
```

Everyday commands feel natural and predictable:

```sh
# Guided dry-run audit of user units, completions, hooks, and Tier-2 udev commands
prana setup

# Interactive zero-FFI terminal cockpit (sparklines, hotkeys, daemon lease TTLs)
prana watch --daemon

# Root-cause analysis + grouped Tier-1 safe / Tier-2 human-gated remediation plan
prana explain
prana fix

# Switch power preset, panel brightness, or a reversible multi-knob scene
prana ctl preset quiet
prana ctl brightness -10%
prana profile apply travel --dry-run

# Inspect displays (EDID/DisplayID + Hyprland/KDE/wlr-randr) and PipeWire/BT audio health
prana display status
prana audio health
prana audio bt

# Audit platform security or generate a privacy-verified Hardware Passport
prana security
prana passport --markdown
```

---

## Powered by Blood — And Why That Matters

`prana` is a real-world showcase of what the **[Blood](https://github.com/anomalyco/blood)** programming language makes possible for systems software.

### Tiny, Instant, Zero Bloat (Measured Live on Linux `x86_64`)

| Metric | Measured Result |
| --- | --- |
| **Single native binary** | **6.1 MiB** (`6,412,760` bytes) portable release build (`BLOOD_CPU=generic blood build --opt z --lto thin -o prana`) |
| **Runtime dependencies** | **`libc.so.6` only** — no Python, Node, JVM, `libssl`, `libzstd`, `libncurses`, or extra Arch packages |
| **Compile-time sandbox** | **Zero FFI** — `package.blood` (`v0.2.0`, `toolchain: "0.0.28"`) locks capabilities to `[.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]` |
| **Memory footprint** | **~4.3 MiB peak RSS** during full doctor/daemon benchmarks — ~3.2 MiB for binary table parsers |
| **Zero-alloc parser speed** | **~134 ns** EDID/DisplayID parse (`1.9 GB/s`), **~198 ns** SMBIOS parse (`1.5 GB/s`), **~1.5 µs** daemon RPC dispatch |
| **`unsafe` code & lint** | **Zero `unsafe`** across ~140,000 lines of Blood; strict `blood-lint.json` (`{"lexicon": true}`, zero `@allow` suppressions, `blood lint` = `0 warnings, 0 advice`, `blood lint --dead` = `0 dead`) |
| **Automated verification** | **750/750 tests** passing across `BLOOD_TEST_VM=1`, `--release`, `--guard`, `--asan`, and `--tsan` + **18/18 fuzz targets** (`--fuzz 100`) + **12/12 `blood bench` microbenchmarks** |

Want the full technical breakdown and benchmarks? Read **[Why Blood? Performance & Safety Architecture](docs/architecture-and-blood.md)**.

---

## Quick Start

### Prerequisites

- **[Blood](https://github.com/anomalyco/blood) `v0.0.28`** (the compiler used to build `prana`)
- Standard pre-installed Linux utilities (`clang`, `lld`, `curl`, `sha256sum`, `bsdtar`, `openssl`, `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`)
- **Zero extra Arch packages required** — `prana` never installs `fwupd`, `innoextract`, `cabextract`, or `7z`, and never touches `/usr/share/omarchy/`.

### Build & Install

```sh
# 1. Run checks, strict lint, tests, sanitizers, fuzzers, and microbenchmarks
blood check && blood lint && blood lint --dead
BLOOD_TEST_VM=1 blood test && blood test --release && blood test --fuzz 100

# 2. Build a compact, portable, self-contained binary
BLOOD_CPU=generic blood build --opt z --lto thin -o prana

# 3. Install onto your PATH (choose one)
install -Dm755 prana ~/.local/bin/prana                        # User install
sudo install -Dm755 -o root -g root prana /usr/local/bin/prana # System-wide (needed for auto-power udev rules)

# 4. Audit & install optional user-owned Tier-1 units/completions/hooks
prana setup
prana setup --apply
```

---

## Essential Commands

| What You Want to Do | Command |
| --- | --- |
| Full hardware snapshot | `prana status` |
| Guided dry-run setup & Tier-1 user install | `prana setup [--apply]` |
| Issues-only health check / dry-run fix plan | `prana doctor --only-issues [--fix]` |
| Root-cause causal chains / safe Tier-1 auto-fix | `prana explain` / `prana fix [--apply-safe]` |
| Active power, C-state, IRQ & wakeup micro-experiment | `prana probe-burst --seconds 3` |
| Interactive zero-FFI terminal cockpit (sparklines + hotkeys) | `prana watch [--daemon] [--plain]` |
| Display EDID/DisplayID + compositor status & AC/battery Hz/VRR | `prana display status` / `prana display ac-switch` |
| Power presets, panel brightness & charge thresholds | `prana ctl preset quiet` / `prana ctl brightness -10%` |
| Universal speaker EQ presets, PipeWire health & BT codecs | `prana audio list` / `prana audio health` / `prana audio bt` |
| Reversible multi-knob hardware scenes (LIFO rollback; `--ttl-ms` for sysfs-only scenes) | `prana profile list` / `prana profile apply travel` |
| Platform security & integrity audit | `prana security` |
| Shareable redacted Hardware Passport | `prana passport --markdown` |
| FlightRecorder traces, timeline bisect & longitudinal ledger | `prana trace record` / `prana timeline regress` / `prana history` |
| Zero-`fwupd` Lenovo & LVFS firmware lifecycle | `prana fw check` / `prana fw stage <FILE>` |
| Start the AI MCP server (20 RO tools, 5 resources, 5 prompts) | `prana mcp [--allow-write]` |
| User hardware daemon, policies, leases & event stream | `prana daemon` / `prana daemon lease list` / `prana daemon events` |

Every command supports `--json` (`-j`) for scripts and AI agents. See the **[Complete CLI Reference](docs/cli-reference.md)** for every subcommand, flag, and exit code.

---

## Documentation

| Guide | What's Inside |
| --- | --- |
| **[CLI Reference](docs/cli-reference.md)** | Every subcommand, flag, cockpit hotkey, display/audio/profile workflow, and exit code |
| **[Why Blood? Performance & Safety](docs/architecture-and-blood.md)** | Verified metrics, 12 benchmarks, zero-FFI capability sandbox, linear types, and crash simulation |
| **[Agent Integration & MCP](docs/agent-integration.md)** | `schema_version: 2` JSON contract, Tier 0/1/2 autonomy rules, MCP 2025-06-18 (20 RO tools / 5 resources / 5 prompts), and user daemon |
| **[Omarchy Hooks & Display Engine](docs/omarchy-hooks.md)** | Native `prana display` / `prana hook battery-low`, thin hook shims, `prana setup`, and bar widget setup |
| **[Minimal udev Rules](docs/udev-rules.md)** | Passwordless hardware controls (including `/sys/class/backlight`), AC/battery auto-power, and clean revert steps |
| **[Zero-`fwupd` Firmware Design](docs/phase2-no-arch-pkgs.md)** | How `prana` inspects and stages Lenovo & LVFS UEFI capsules safely without Arch packages |
| **[Omarchy Agent Skill](skill/SKILL.md)** | Ready-to-link agent skill instructions |
| **[Contributing](CONTRIBUTING.md)** & **[Security](SECURITY.md)** | Local CI gates, testing guidelines, threat model, and vulnerability reporting |

---

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
