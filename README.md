# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

**One tiny, ultra-fast tool that makes modern Linux laptops actually feel great to own — and gives AI agents safe eyes and hands on your hardware.**

Built in pure safe **[Blood](https://github.com/anomalyco/blood)** (`v0.0.30`, zero `unsafe`, zero FFI, `libc.so.6`-only) for modern Linux laptops and desktops across AMD, Intel, and NVIDIA hardware — supporting **15 OEM/EC platform backends** (ThinkPad, Lenovo Yoga/Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC, Steam Deck) plus generic ACPI and battery-less desktops — with first-class [Omarchy](https://omarchy.org) integration and full end-to-end verification on the **Lenovo Yoga Pro 9 16IMH9 (`83DN`)**.

---

## What Is Prana?

If you've ever put Linux on a modern high-end laptop, you know the frustration:
- Your battery drains twice as fast as it should, and you have no idea why.
- The dedicated NVIDIA or AMD GPU wakes up in the background and silently chews through 20+ watts.
- Your laptop's smart-amp audio (`TAS2781`, Cirrus `CS35L41`/`CS35L56`, SOF/Realtek) sounds flat or gets stuck in Bluetooth HFP, or switching speaker presets cuts off your call.
- Power modes silently fight each other between the BIOS, CPU, and desktop daemons.
- Updating your BIOS means either installing heavy firmware daemons that don't support your laptop anyway, or keeping Windows around just to flash firmware.

Usually, solving those problems means juggling a dozen cryptic Linux utilities (`sensors`, `upower`, `nvidia-smi`, `fuser`, `dmidecode`, `efibootmgr`, `wpctl`, `pw-dump`, `hyprctl`, `powerprofilesctl`, and dozens of hidden `/sys` files) and guessing what connects to what.

**`prana` replaces all of that guesswork with a single 5.1 MiB native command:**

- **Instant clarity & interactive terminal cockpit:** Run `prana status` for a full-system hardware picture in milliseconds, or launch `prana watch` on a TTY for a **zero-FFI interactive cockpit** (live Unicode sparklines, Tier-1 preset/conservation/audio/explain/probe-burst/bundle hotkeys, Omarchy theme palette auto-sync, and `--daemon` history + live lease TTL countdowns).
- **Answers, forensics, and safe auto-fix:** Run `prana explain` to correlate root causes (*why* power is high, *what* woke the dGPU, or whether a kernel/BIOS upgrade caused a regression), `prana probe-burst` for active CPU idle/IRQ/wakeup/power-budget micro-experiments, `prana security` for a full platform-integrity audit (Secure Boot, TPM 2.0, IOMMU/DMA, kernel mitigations, ACPI WSMT/DMAR/IVRS/TPM2), and `prana fix` (dry-run by default; `--apply-safe` executes ONLY Tier-1 `autonomous_safe` remediations with CAS + `VerifyGuard` rollback).
- **Effortless everyday control, displays & composable scenes:** Switch power presets (`quiet` / `balanced` / `performance`), manage battery charge thresholds (`charge-start-threshold` / `charge-end-threshold`), control panel backlight brightness (`prana ctl brightness 60% | +10% | -10%`), inspect EDID/DisplayID 2.0 + Wayland compositors (`prana display status|ac-switch`), manage universal PipeWire EQ presets + Bluetooth codecs (`prana audio list|set|sinks|health|bt`), and compose reversible multi-knob scenes (`prana profile list|show|apply` with atomic LIFO journal rollback or auto-reverting `--ttl-ms` daemon leases).
- **Guided dry-run-first onboarding:** Run `prana setup` to audit all user and system components; `prana setup --apply` atomically installs ONLY user-owned Tier-1 files (`prana-daemon.service`, completions, skill symlink, optional Omarchy hook shim & speaker-tuning unit) while printing audited copy-paste commands for Tier-2 root udev rules — never modifying `/usr/share/omarchy/`.
- **Zero-`fwupd` BIOS & LVFS firmware lifecycle:** Supports both direct **LVFS (`firmware.xml.zst` + Jcat + OpenSSL PKCS#7)** metadata/capsule downloads and generic UEFI FMP Capsule-on-Disk staging, plus Lenovo's official `<MTM4>_Win11.xml` catalog and Insyde `isFlashApp` staging (verified end-to-end on Yoga `83DN`) via crash-safe `AtomicFile.commit_durable_staged` — with zero extra package dependencies.
- **Hardware Time Machine & Passport:** Capture redacted zstd-compressed **PRNT v2** flight traces (`prana trace record|replay|inspect|audit|profile-draft`), compare traces or sysroots (`prana diff`), track longitudinal battery wear & boot/sleep history (`prana history`, `prana timeline record|list|regress|diff-last-good`), and generate shareable self-verified hardware passports (`prana passport --markdown`).
- **Built for AI-first Linux (MCP 2025-06-18 & User Daemon):** Every command speaks `schema_version: 2` JSON (`--json`). The built-in stdio MCP server exposes **20 statically isolated read-only tools** (27 with `--allow-write`), **5 subscribable resources**, and **5 diagnostic prompts**, backed by a multiplexed mode-`0600` Unix daemon with WAL-persisted auto-expiring leases, declarative policies, and live event streaming.

---

## Works Everywhere vs. Vendor-Specific

| Scope | What Works | Hardware / Distro Requirements |
| --- | --- | --- |
| **Universal Linux (Laptops & Desktops)** | `status`, `doctor`, `explain`, `probe-burst`, `watch` cockpit, `security`, `passport`, `tables`, `esrt`, `gpu clients`, `trace`, `diff`, `history`, `timeline`, `display status\|ac-switch`, `audio list\|sinks\|health\|bt`, `profile`, `setup`, `fix`, `mcp`, `daemon`, standard `ctl` knobs (`preset`, `profile`, `epp`, `brightness`, `kbd`, `charge-start-threshold`, `charge-end-threshold`) | Any `x86_64` Linux distro (Arch, Fedora, Ubuntu, Debian, NixOS, Omarchy, etc.). Desktops without batteries degrade cleanly. |
| **OEM Platform Backends** | Automatic sysfs discovery across 15 OEM/EC drivers (ThinkPad, IdeaPad/Yoga, Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC, Steam Deck) + `GenericAcpi`; IdeaPad ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `charge-type` carry a `LENOVO / 83DN` DMI safety guard (overridable with `--force`) | Any host exposing standard kernel platform/EC drivers; Lenovo Yoga `83DN`-specific quirks are strictly isolated to `83DN`. |
| **Firmware Updates (`prana fw`)** | Direct **LVFS** (`firmware.xml.zst` + Jcat PKCS#7) & generic UEFI FMP Capsule-on-Disk staging for ESRT-backed hosts; plus Lenovo official `<MTM4>_Win11.xml` catalog & Insyde `isFlashApp` staging (live-verified on Yoga `83DN`) | UEFI system with ESRT + `OsIndicationsSupported` capsule delivery; pre-installed `curl`, `sha256sum`, `openssl`, `bsdtar`. |
| **Optional Omarchy Extras** | `colors.toml` 24-bit cockpit palette sync, read-only `monitors/settings` preservation, `battery-low` hook shim, `omarchy-notification-send`, `omarchy.polkit`, and companion `omarchy-prana` bar widget | Completely optional — cleanly skipped on GNOME, KDE, wlroots, or headless Linux hosts. |

---

## See It in Action

```text
$ prana status
Model  : ThinkPad T14 Gen 4 (AMD) | BIOS: R23ET78W
Power  : Battery | BAT0 74% (Discharging, 7.82 W, health=96.4%) | thresholds=40..80%
Thermal: pkg=44C | eff_pl1=25.00 W (nominal) | fans=1800 RPM
Profile: preset=balanced (profile=balanced, epp=balance_performance) | ppd=balanced
dGPU   : none (integrated AMD RDNA3)
Audio  : PipeWire ready (48kHz / 1024) | BT: WH-1000XM5 (ldac)
Summary: 19 ok, 0 warn, 0 fail, 3 needs_root
```

```text
$ prana watch --daemon
┌─ prana watch ── 1.0s ── daemon: connected (leases: 1 active, 24s left) ────────┐
│ Battery  7.82 W  ▂▃▃▂▁▁▂▃  │ CPU RAPL  4.10 W  ▁▂▃▂▁▁▂▁  │ Pkg Temp 44C  ▂▃▃▂ │
│ Fan RPM   1800   ▁▁▁▂▂▂▁▁  │ dGPU Duty    0%   ▁▁▁▁▁▁▁▁  │ Profile: balanced   │
├────────────────────────────────────────────────────────────────────────────────┤
│ Keys: [1]quiet [2]balanced [3]perf [c]conserve [a]audio [e]explain [b]burst   │
│       [s]bundle [Space]pause [q]quit                                           │
└────────────────────────────────────────────────────────────────────────────────┘
```

```mermaid
flowchart LR
    subgraph T0["Tier 0 · Read-Only (Compile-Time Isolated)"]
        CLI["CLI & prana watch Cockpit"]
        PROBES["Parallel SysfsRead Probes\nstatus · doctor · explain · security · tables · probe-burst"]
        TM["Time Machine\nPRNT v2 traces · diff · timeline · passport"]
    end

    subgraph T1["Tier 1 · Reversible User / Wheel Controls"]
        CTL["prana ctl / profile / fix --apply-safe\nCAS + Write.Journal LIFO + VerifyGuard"]
        UX["display · audio · setup --apply"]
        DAEMON["prana daemon (0600 Unix Socket)\nPeer-UID Auth · WAL Leases · Policies"]
        MCP["prana mcp (MCP 2025-06-18)\n20 RO Tools (+7 Tier-1 w/ --allow-write)"]
    end

    subgraph T2["Tier 2 · Human-Gated Only (Never Auto-Run)"]
        FW["prana fw stage --apply\nLinear Permit -> AtomicFile -> OsIndications"]
        ROOT["Manual Root Commands\n90-prana.rules · /usr/local/bin/prana"]
    end

    CLI --> PROBES
    CLI --> TM
    CLI --> CTL
    CLI --> UX
    MCP --> PROBES
    MCP --> DAEMON
    MCP -. "--allow-write (dry_run default)" .-> CTL
    DAEMON --> CTL
    CLI -. "explicit --apply + human review" .-> FW
    UX -. "prints commands only" .-> ROOT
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

## Quick Start

Prebuilt release binaries target **`x86_64-linux`** (`glibc` only — zero runtime interpreters or extra system packages).

### 1. Prebuilt Binary Release (Recommended — No Compiler Needed)

Download the latest release tarball (`v0.3.0`) and verify its SHA-256 checksum:

```sh
VER="v0.3.0"
curl -fsSLO "https://github.com/mark-groves/prana/releases/download/${VER}/prana-linux-x86_64.tar.gz"
curl -fsSLO "https://github.com/mark-groves/prana/releases/download/${VER}/SHA256SUMS.txt"
sha256sum -c SHA256SUMS.txt

mkdir -p prana-release && tar -xzf prana-linux-x86_64.tar.gz -C prana-release
install -Dm755 prana-release/prana ~/.local/bin/prana
install -Dm644 prana-release/skill/SKILL.md ~/.local/share/prana/skill/SKILL.md

# Audit & install optional user-owned Tier-1 units, completions, and skill symlink
prana setup
prana setup --apply
```

> For automatic AC/battery udev switching (`91-prana-auto-power.rules`), install `prana` as a root-owned binary at `/usr/local/bin/prana`:
> `sudo install -Dm755 -o root -g root prana-release/prana /usr/local/bin/prana`

### 2. Arch Linux (AUR) & Nix

- **AUR (`prana-bin`):** See [packaging/aur/PKGBUILD](packaging/aur/PKGBUILD) (installs `prana`, man page, bash/zsh/fish completions, `skill/SKILL.md`, and `hooks/`).
- **Nix (`x86_64-linux`):**
  ```sh
  nix run github:mark-groves/prana -- status
  nix develop github:mark-groves/prana   # Dev shell with clang, lld, jq, curl, openssl, libarchive
  ```

### 3. Build from Source (Blood `v0.0.30`)

Requires **[Blood](https://github.com/anomalyco/blood) `v0.0.30`** and standard host tools (`clang`, `lld`, `curl`, `sha256sum`, `bsdtar`, `openssl`, `jq`):

```sh
# 1. Verify checks, strict lint, tests, and fuzzers
blood check && blood lint --offline && blood lint --dead --offline
BLOOD_TEST_VM=1 blood test && blood test --release && blood test --fuzz 100

# 2. Build a compact, portable, self-contained binary
BLOOD_CPU=generic blood build --opt z --lto thin -o prana

# 3. Install onto your PATH & run guided setup
install -Dm755 prana ~/.local/bin/prana
prana setup && prana setup --apply
```

---

## Safety & Risk Model

> [!WARNING]
> Read these boundaries before enabling privileged or mutating features:
> - **UEFI / LVFS firmware staging (`prana fw stage --apply`):** Flashing BIOS/UEFI firmware carries inherent bricking risk on power loss or defective OEM firmware — even with preflight gates, SHA-256/Jcat verification, and dry-run defaults. Always verify AC power, adequate battery charge, backups, and firmware release notes before passing `--apply`.
> - **Optional `wheel` udev rules (`90-prana.rules`):** Grants all members of the `wheel` group passwordless write access to the explicitly scoped hardware sysfs knobs (`platform_profile`, CPU EPP, backlight, keyboard backlight, battery charge thresholds, and IdeaPad ACPI toggles). Review `prana ctl udev-rules` before installing.
> - **Opt-in MCP write mode (`prana mcp --allow-write`):** Authorizes connected AI agents to invoke reversible Tier-1 controls (defaulting to `dry_run: true`, strictly refusing Tier-2 / `--force`). Default `prana mcp` is strictly read-only.
> - **Local user daemon (`prana daemon`):** The mode-`0600` Unix socket checks peer UID via `SO_PEERCRED`, trusting processes running under your own Linux user account.
> - **PipeWire audio (`prana audio set`):** Manages symlinks under `~/.config/pipewire/` and `~/.config/wireplumber/`; use `--no-restart` or the dedicated restart-free `prana-speaker-tuning.service` unit to avoid interrupting active calls.

See [SECURITY.md](SECURITY.md) for the complete threat model, trust roots, and vulnerability disclosure process.

---

## Powered by Blood — And Why That Matters

`prana` is a real-world showcase of what the **[Blood](https://github.com/anomalyco/blood)** programming language makes possible for systems software.

### Tiny, Instant, Zero Bloat (Measured Live on Linux `x86_64`)

| Metric | Measured Result |
| --- | --- |
| **Single native binary** | **5.1 MiB** (`5,351,896` bytes) portable release build (`BLOOD_CPU=generic blood build --opt z --lto thin -o prana`) |
| **Runtime dependencies** | **`libc.so.6` only** — no Python, Node, JVM, `libssl`, `libzstd`, `libncurses`, or extra system packages |
| **Compile-time sandbox** | **Zero FFI** — `package.blood` (`v0.3.0`, `toolchain: "0.0.30"`) locks capabilities to `[.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]` |
| **Memory footprint** | **3.0 – 4.1 MiB peak RSS** across all 12 microbenchmarks (full doctor, daemon RPC, and binary table parsers) |
| **Zero-alloc parser speed** | **~145 ns** EDID/DisplayID parse (`1.8 GB/s`), **~210 ns** SMBIOS parse (`1.4 GB/s`), **~1.4 µs** daemon RPC dispatch |
| **`unsafe` code & lint** | **Zero `unsafe`** across ~142,600 lines of Blood; strict `blood-lint.json` (`{"lexicon": true}`, zero `@allow` suppressions, `blood lint --offline` = `0 warnings, 0 advice`, `blood lint --dead --offline` = `0 dead`) |
| **Automated verification** | **762/762 tests** passing across `BLOOD_TEST_VM=1`, `--release`, `--guard`, `--asan`, and `--tsan` (including **18/18 fuzz targets** under `--fuzz 100`) + **12/12 `blood bench` microbenchmarks** |

Want the full technical breakdown and benchmarks? Read **[Why Blood? Performance & Safety Architecture](docs/architecture-and-blood.md)**.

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
| **[Zero-`fwupd` Firmware Architecture](docs/firmware-architecture.md)** | How `prana` inspects, verifies, and stages LVFS & Lenovo UEFI capsules safely without `fwupd` |
| **[Omarchy Agent Skill](skill/SKILL.md)** | Ready-to-link agent skill instructions |
| **[Changelog](CHANGELOG.md)** | Release history (`v0.1.0` → `v0.3.0`) |
| **[Contributing](CONTRIBUTING.md)**, **[Security](SECURITY.md)** & **[Code of Conduct](CODE_OF_CONDUCT.md)** | Local CI gates, testing guidelines, threat model, vulnerability reporting, and community standards |

---

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
