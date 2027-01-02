# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)
[![Latest Release](https://img.shields.io/github/v/release/mark-groves/prana)](https://github.com/mark-groves/prana/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

`prana` is a fast, single-binary hardware companion that gives Linux laptop and desktop users instant visibility into battery drain, thermals, and GPUs, everyday hardware controls, UEFI firmware updates without `fwupd`, security audits, and safe AI agent access. It runs across Intel, AMD, and NVIDIA systems with built-in support for 15 OEM platform drivers, generic ACPI fallbacks, and optional [Omarchy](https://omarchy.org) integration.

## What it unlocks

- **Instant answers on power, heat, and GPUs:** See battery draw, thermal limits, fan speeds, and dedicated GPU clients at a glance with `prana status`, trace root causes with `prana explain`, or open a live terminal dashboard with `prana watch`.
- **Everyday hardware controls in one tool:** Switch power presets, tune brightness and keyboard backlights, set battery charge thresholds, apply multi-setting profiles, switch Bluetooth audio codecs, and change display refresh rates on Hyprland.
- **BIOS and UEFI updates without `fwupd`:** Check, download, inspect, and stage firmware capsules from LVFS or Lenovo's catalog with signature verification, preflight checks, and crash-safe staging.
- **Security checks and offline traces:** Audit Secure Boot, TPM, kernel hardening, and privacy switches with `prana security`, generate shareable hardware passports, diff snapshots across updates, and record redacted `.prana-trace` files for offline replay.
- **Safe AI agent and script integration:** Consume structured JSON or connect an MCP client to a read-only-by-default local server, backed by an optional user daemon with policies and auto-reverting timed leases.
- **Zero-bloat native binary:** Written in Blood and linked only against `glibc`, so it starts instantly and runs without Python, Node, or a background daemon.

## See it in action

Example output on a dual-GPU laptop:

```text
$ prana status
Model  : Lenovo Yoga Pro 9 16IMH9 | BIOS: NKCN35WW
Power  : Battery | BAT0 78% (Discharging, 8.4 W, health=96.2%) | conservation=on
Thermal: pkg=46C | eff_pl1=28.0 W (nominal) | fans=0 RPM
Profile: preset=quiet (profile=low-power, epp=power) | ppd=power-saver
dGPU   : suspended (control=auto) | clients=0 (unreadable=0)
Audio  : PipeWire ready (48kHz / 1024) | speaker=dynamic
Summary: 19 ok, 0 warn, 0 fail, 0 needs_root
```

Run `prana explain` whenever battery draw spikes or fans ramp up to see the likely cause (such as a monitor plugged into a dGPU-wired port or a thermal power clamp) alongside concrete evidence and next steps. For live trends, `prana watch` opens an interactive terminal cockpit with real-time sparklines, or pass `--plain` / `--json` for read-only streaming.

## Quick start

Download and verify the prebuilt Linux `x86_64` release (`v0.3.0`, requires only `glibc`):

```bash
url=https://github.com/mark-groves/prana/releases/download/v0.3.0
curl -fsSLO "$url/prana-linux-x86_64.tar.gz"
curl -fsSLO "$url/SHA256SUMS.txt"
sha256sum -c SHA256SUMS.txt
tar -xzf prana-linux-x86_64.tar.gz
install -Dm755 prana "$HOME/.local/bin/prana"
```

Make sure `$HOME/.local/bin` is on your `PATH`, then run your first read-only checks (no `sudo` or background daemon required):

```sh
export PATH="$HOME/.local/bin:$PATH"
prana status
prana explain
```

Preview suggested fixes with `prana fix`, or check which optional user integrations apply to your machine (shell completions, user daemon unit, agent skill, or Omarchy hooks):

```sh
prana setup
prana setup --apply
```

<details>
<summary>Arch Linux (AUR), Nix, and building from source</summary>

- **Arch Linux:** Build and install `prana-bin` from [packaging/aur/PKGBUILD](https://github.com/mark-groves/prana/blob/main/packaging/aur/PKGBUILD) to get the binary, man page, shell completions, hooks, and agent skill.
- **Nix:** Try it directly without installing:
  ```sh
  nix run github:mark-groves/prana -- status
  ```
- **From source:** Install Blood `v0.0.30` and the build prerequisites in [CONTRIBUTING.md](CONTRIBUTING.md), then compile:
  ```sh
  BLOOD_CPU=generic blood build --opt z --lto thin -o prana
  ./prana status
  ```

</details>

## Common commands

| Goal | Command |
| --- | --- |
| [Diagnose unexpected battery drain](docs/troubleshooting.md#battery-drain) | `prana explain` |
| List processes holding the dedicated GPU awake | `prana gpu clients` |
| [Check thermal clamping and subsystem issues](docs/troubleshooting.md#heat-and-slowdowns) | `prana doctor --only-issues` |
| [Fix muffled Bluetooth headphones after a call](docs/troubleshooting.md#bluetooth-audio) | `prana audio bt` |
| Inspect writable hardware controls on your machine | `prana ctl status` |
| [Preview a battery charge limit at 80%](docs/troubleshooting.md#stop-charging-at-80) | `prana ctl charge-end-threshold 80 --dry-run` |
| [Preview a multi-setting scene profile](docs/cli-reference.md#profiles) | `prana profile apply travel --dry-run` |
| [Stream live power and thermal readings](docs/cli-reference.md#live-dashboard) | `prana watch --plain` |
| [Audit firmware and platform security posture](docs/cli-reference.md#diagnostics) | `prana security` |
| [Compare hardware state before and after an update](docs/troubleshooting.md#compare-settings-across-an-update) | `prana snapshot --out ~/before && prana diff ~/before /` |

Browse every command, flag, and exit code in the [CLI Reference](docs/cli-reference.md), or start from a symptom in [Troubleshooting](docs/troubleshooting.md).

## Safety at a glance

- **Read-only inspection:** `status`, `doctor`, `explain`, `probe-burst`, `security`, `esrt`, `tables`, `passport`, and `prana watch --plain` / `prana watch --json` never modify hardware. Interactive `prana watch` includes immediate keyboard shortcuts (`1`/`2`/`3` for power presets, `c` for conservation mode, and `a` for audio mode on supported writable controls).
- **Reversible controls with guardrails:** Hardware control commands (`ctl`, `profile`, `audio`, `display`) support `--dry-run` previews, `--expect-previous` compare-and-swap checks, `--verify-seconds` rollback monitoring, and timed daemon leases that automatically revert when they expire or the daemon exits.
- **Human-gated system and firmware changes:** Staging UEFI firmware capsules (`fw stage --apply`), installing `udev` rules for passwordless control, and enabling MCP write tools (`prana mcp --allow-write`) all require explicit opt-in and human review.

See [SECURITY.md](SECURITY.md) for the full trust model and [docs/udev-rules.md](docs/udev-rules.md) for optional passwordless control setup.

## Documentation

| Guide | What it covers |
| --- | --- |
| [Troubleshooting](docs/troubleshooting.md) | Symptom-first fixes for drain, heat, Bluetooth audio, charge limits, and quirk reports |
| [CLI Reference](docs/cli-reference.md) | Every command, subcommand, flag, default, hotkey, and exit code |
| [Passwordless Controls (udev)](docs/udev-rules.md) | Optional `udev` rules for `wheel` users and automatic AC/battery switching |
| [Firmware Architecture](docs/firmware-architecture.md) | Checking, verifying, staging, and rolling back UEFI firmware without `fwupd` |
| [Omarchy Integration](docs/omarchy-hooks.md) | Optional low-battery hooks, Hyprland display switching, and theme colors |
| [Agent & Automation Guide](docs/agent-integration.md) | Versioned JSON, local MCP server, user daemon leases/policies, and agent skill |
| [Architecture & Blood](docs/architecture-and-blood.md) | Compile-time read/write isolation, crash-tested firmware staging, and 15 OEM drivers |
| [Security Policy](SECURITY.md) | Trust boundaries, redaction guarantees, and vulnerability reporting |
| [Contributing](CONTRIBUTING.md) | Submitting hardware traces, building from source, and running local CI |
| [Changelog](CHANGELOG.md) | Release history and highlights |

## License

`prana` is released under the [MIT License](LICENSE).
