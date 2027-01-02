# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A fast, single-binary hardware companion for Linux laptops and desktops.

`prana` helps you understand what your hardware is doing, diagnose battery drain or thermal throttling, control everyday settings (power modes, brightness, battery charge limits, displays, audio), and stage UEFI firmware updates without `fwupd`. It also gives AI agents safe, structured access to your system over JSON and MCP.

It works across Intel, AMD, and NVIDIA Linux systems (including desktops without batteries), supports 15 laptop platform drivers out of the box, and includes optional [Omarchy](https://omarchy.org) integration.

## What It Does

- **Hardware diagnostics and live monitor:** Run `prana status` for a quick system summary, `prana explain` to find out why your battery is draining or fans are spinning, or `prana watch` for an interactive terminal dashboard.
- **Everyday hardware controls:** Switch power presets (`quiet`, `balanced`, `performance`), adjust screen and keyboard brightness, set battery charge thresholds, manage display refresh rates and VRR, tune PipeWire speaker presets and Bluetooth codecs, or apply multi-setting profiles (`travel`, `docked`, `studio`, `gaming`).
- **Guided setup and safe fixes:** Run `prana setup` to see what user services, shell completions, and optional udev rules apply to your machine. Run `prana fix` to review recommended fixes and optionally apply safe, reversible ones.
- **Firmware updates without `fwupd`:** Check, verify, download, and stage BIOS/UEFI updates directly from LVFS or Lenovo's official catalog with dry-run defaults and safety checks.
- **Security audit and hardware history:** Check Secure Boot, TPM 2.0, IOMMU, and kernel protections (`prana security`), record redacted hardware traces for debugging (`prana trace`), track battery health over time (`prana history`), and generate a shareable hardware summary (`prana passport --markdown`).
- **Built for scripts and AI agents:** Every command supports `--json`, and `prana mcp` runs a local MCP server (read-only by default) backed by an optional user daemon.

## Quick Look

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

## Getting Started

### Option 1: Prebuilt Linux binary (recommended)

Prebuilt `x86_64` Linux binaries have no runtime dependencies beyond `glibc`.

```sh
VER="v0.3.0"
curl -fsSLO "https://github.com/mark-groves/prana/releases/download/${VER}/prana-linux-x86_64.tar.gz"
curl -fsSLO "https://github.com/mark-groves/prana/releases/download/${VER}/SHA256SUMS.txt"
sha256sum -c SHA256SUMS.txt

mkdir -p prana-release && tar -xzf prana-linux-x86_64.tar.gz -C prana-release
install -Dm755 prana-release/prana ~/.local/bin/prana
install -Dm644 prana-release/skill/SKILL.md ~/.local/share/prana/skill/SKILL.md
```

Then preview and install optional user-level components (background daemon unit, shell completions, and agent skill):

```sh
prana setup          # preview only
prana setup --apply  # installs user-owned files; prints root udev commands if needed
```

### Option 2: Arch Linux (AUR) or Nix

- **AUR:** See [packaging/aur/PKGBUILD](packaging/aur/PKGBUILD) (`prana-bin`).
- **Nix:** Run directly with `nix run github:mark-groves/prana -- status`, or open a dev shell with `nix develop github:mark-groves/prana`.

### Option 3: Build from source

Requires [Blood](https://github.com/anomalyco/blood) `v0.0.30` and standard build tools (`clang`, `lld`). See [CONTRIBUTING.md](CONTRIBUTING.md) for the full test suite.

```sh
BLOOD_CPU=generic blood build --opt z --lto thin -o prana
install -Dm755 prana ~/.local/bin/prana
prana setup
```

## Common Commands

| Task | Command |
| --- | --- |
| Quick hardware summary | `prana status` |
| Interactive terminal dashboard | `prana watch` |
| Check for hardware issues | `prana doctor --only-issues` |
| Diagnose root causes and suggested fixes | `prana explain` / `prana fix` |
| Switch power preset or screen brightness | `prana ctl preset quiet` / `prana ctl brightness -10%` |
| Apply a multi-setting profile | `prana profile apply travel --dry-run` |
| Check display and audio health | `prana display status` / `prana audio health` |
| Audit platform security | `prana security` |
| Check for BIOS/UEFI updates | `prana fw check` |
| Start the read-only MCP server | `prana mcp` |

Every command accepts `--json` (`-j`). See the [CLI Reference](docs/cli-reference.md) for every subcommand, flag, and exit code.

## Safety Model

`prana` separates actions into three clear levels:

- **Read-only by default:** Diagnostic commands (`status`, `doctor`, `explain`, `security`, `watch`) and `prana mcp` cannot modify hardware settings.
- **Reversible controls:** Settings like power presets, brightness, charge thresholds, audio presets, and profiles support `--dry-run`, verify that changes take effect, and roll back on failure. Passwordless access requires opt-in [udev rules](docs/udev-rules.md).
- **Human-gated changes:** Firmware staging (`prana fw stage --apply`) and system udev rules never run automatically. Always review release notes, plug into AC power, and back up important data before flashing firmware.

See [SECURITY.md](SECURITY.md) for the full risk model and security boundaries.

## Documentation

| Guide | Description |
| --- | --- |
| [CLI Reference](docs/cli-reference.md) | Every command, flag, dashboard shortcut, and exit code |
| [udev Rules](docs/udev-rules.md) | Passwordless hardware controls and automatic AC/battery switching |
| [Firmware Updates](docs/firmware-architecture.md) | How `prana` checks, verifies, and stages LVFS and Lenovo UEFI updates |
| [Omarchy Integration](docs/omarchy-hooks.md) | Low-battery hook, display switching, theme sync, and bar widget |
| [Agent Integration & MCP](docs/agent-integration.md) | JSON output format, safety tiers, MCP server, and background daemon |
| [Architecture & Blood](docs/architecture-and-blood.md) | Why `prana` is written in Blood, benchmarks, and safety design |
| [Security Policy](SECURITY.md) | Threat model, user risk notes, and reporting vulnerabilities |
| [Contributing](CONTRIBUTING.md) | Building from source, running checks, and submitting PRs |
| [Changelog](CHANGELOG.md) | Release history |

## License

[MIT](LICENSE), Copyright (c) 2026 Mark Groves.
