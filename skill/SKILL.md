---
name: prana
description: >
  Hardware diagnostics, interactive dashboard, root-cause analysis, safe
  reversible fixes, display/backlight/profile controls, PipeWire and Bluetooth
  audio, platform security auditing, hardware traces, and UEFI/LVFS firmware
  workflows for Linux laptops and desktops via the `prana` CLI, MCP server, and
  user daemon. Use when investigating battery drain, discrete GPU wakeups,
  thermal throttling, power-profile drift, S0ix sleep, SMBIOS/ACPI tables,
  Secure Boot/TPM/IOMMU posture, audio issues, display refresh/VRR, or firmware
  updates on Linux.
---

# `prana` Linux Hardware Companion

`prana` is a single-binary Linux hardware companion written in safe Blood (zero `unsafe`, zero FFI, `libc.so.6` only, no Arch package dependencies, never modifies `/usr/share/omarchy/`). It supports Intel, AMD, and NVIDIA laptops and desktops across 15 platform drivers plus generic ACPI, with end-to-end verification on the Lenovo Yoga Pro 9 16IMH9 (`83DN`).

Install this skill with `prana setup --apply --components skill`, or link it manually so Omarchy updates preserve it:

```sh
ln -sfn /path/to/prana/skill ~/.agents/skills/prana
```

## Hard Rules (Always Enforce)

- Never modify `/usr/share/omarchy/` and never run `omarchy-update-firmware` (it installs `fwupd`).
- Never install Arch packages (`pacman`, `yay`, `paru`, `fwupd`, `innoextract`, `cabextract`, `7z`).
- Never auto-run Tier-2 changes (`prana fw stage --apply`, `prana fw unstage --apply`, `/etc/udev/rules.d/*`, root `/usr/local/bin/prana`, or `--force` model overrides), including during post-reboot resume workflows.
- Standard Linux controls (`profile`, `epp`, `brightness`, `charge-start-threshold`, `charge-end-threshold`, `kbd`, `preset`, `auto-power`) work without `--force` on any Linux host. Lenovo IdeaPad ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `charge-type` remain `LENOVO / 83DN` guarded unless `--force` is explicitly approved.

## Read-Only Diagnostic Workflow (Tier 0)

Always collect structured read-only state before suggesting any change:

1. Quick snapshot: `prana status --json`
2. Issues only or dry-run fix plan: `prana doctor --only-issues --json` / `prana doctor --fix --json`
3. Root causes and tiered remediations: `prana explain --json` / `prana fix --json`
4. Active 3-second measurement (power, C-states, `pmc_core`, top CPU/IRQ/wakeup deltas, discrete GPU duty): `prana probe-burst --seconds 3 --json`
5. Display, audio, security, and firmware tables:
   ```sh
   prana display status --json
   prana audio list --json
   prana audio health --json
   prana audio bt --json
   prana security --json
   prana passport --markdown
   prana tables --json
   prana esrt --json
   prana gpu clients --json
   ```
6. Traces, diffs, and history:
   ```sh
   prana trace record laptop.prana-trace --json
   prana trace replay laptop.prana-trace --json
   prana trace audit laptop.prana-trace --json
   prana trace profile-draft laptop.prana-trace --json
   prana diff base.prana-trace cur.prana-trace --json
   prana history --days 30 --json
   prana timeline regress --json
   ```
7. Live monitoring: `prana watch --plain -c 3 --interval-ms 250 -j` (for agents) or `prana watch --daemon` (interactive terminal dashboard for humans).

## Exit Codes and JSON Contract

Every command with `--json` (`-j`) emits `schema_version: 2` JSON on `stdout`, including errors:

| Exit code | Meaning |
| --- | --- |
| `0` | Success, `warn`, read-only `needs_root`, `dry_run_ready`, `nothing_staged` |
| `1` | Diagnostic failure, unhealthy audio, verification rollback, refused fix, blocked gate, or I/O error |
| `2` | Invalid flag, value, component, preset, audio mode, unknown fix ID, or out-of-range level |
| `3` | `needs_root` on a write command |
| `4` | Model guard rejection (`NotTargetModel`) or concurrency conflict (`StateConflict`) |

## Safety Tiers

### Tier 0: Observe (Autonomous)

Read-only probes (`status`, `doctor`, `explain`, `probe-burst`, `security`, `passport`, `display status`, `audio list|status|sinks|health|bt`, `profile list|show`, `esrt`, `tables`, `gpu clients`, `history`, `timeline list|regress|diff-last-good`, `watch --plain`), dry-runs (`setup`, `fix`, `ctl ... --dry-run`, `profile apply --dry-run`, `display ac-switch --dry-run`, `hook battery-low --dry-run`, `fw stage`/`unstage` without `--apply`), `snapshot`, `diff`, `bundle`, `trace`, `completions`, and `prana_plan_tier2`.

### Tier 1: Reversible Controls (Preview, Guard, Verify)

Reversible user-owned or `wheel`-writable actions:

- `prana ctl preset <quiet|balanced|performance>`, `profile`, `epp`, `kbd`, `brightness <PCT%|RAW|+N%|-N%>`, `charge-start-threshold <0..=99>`, `charge-end-threshold <1..=100>`, IdeaPad toggles on `83DN`
- `prana fix --apply-safe [--id REM_...]` (runs only `autonomous_safe` items with verification and automatic rollback; refuses `human_gated`)
- `prana setup --apply` (installs user-owned files only; never touches `/usr/share/omarchy/` or `/etc/udev/rules.d/`)
- `prana audio set <music|dynamic|off|PRESET>` (restart-free unit) and `prana audio bt codec <CODEC>`
- `prana display ac-switch [auto|ac|battery]` and `prana hook battery-low <PCT>`
- `prana profile apply <SCENE> [--ttl-ms MS] [--verify-seconds N]` (rolls back on error; `--ttl-ms` creates auto-reverting daemon leases for sysfs-only scenes and fails closed on display/audio steps)

For every Tier-1 write: preview with `-n -j`, pass `--expect-previous` to avoid races, and pass `--verify-seconds` when verifying against `thermald` or `power-profiles-daemon`.

### Tier 2: Human-Gated (Never Auto-Execute)

Always stop, explain the risk and rollback plan, and get explicit user approval before:

- `prana fw stage <FILE> [--expected-sha256 HEX] --apply` and `prana fw unstage --apply`
- Installing `/etc/udev/rules.d/90-prana.rules`, `91-prana-auto-power.rules`, or root `/usr/local/bin/prana`
- Any `/etc/modprobe.d/*`, kernel parameter, `thermald`, or full PipeWire restart
- Any `--force` model override

## Privileged Prompts (`pkexec` and `omarchy.polkit`)

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT and GPU clients"
pkexec /usr/local/bin/prana esrt --json
```

## MCP Server and User Daemon

- **`prana mcp`:** Local stdio JSON-RPC 2.0 MCP server (protocol `2025-06-18`) exposing 20 read-only tools by default (`prana_status`, `prana_doctor`, `prana_explain`, `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`, `prana_thermal`, `prana_omarchy`, `prana_edid`, `prana_tables`, `prana_plan_tier2`, `prana_probe_burst`, `prana_daemon_status`, `prana_daemon_ring`, `prana_daemon_leases`, `prana_policy_explain`, `prana_diff`, `prana_security`, `prana_history`), 5 subscribable resources (`prana://status`, `prana://explain`, `prana://daemon/ring`, `prana://daemon/leases`, `prana://history/summary`), and 5 prompts (`diagnose_battery_drain`, `triage_dgpu_wakelock`, `investigate_thermal_clamp`, `safe_bios_update_plan`, `post_reboot_firmware_verify`). Adding `--allow-write` exposes 7 reversible write tools (27 total: `prana_ctl_set`, `prana_audio_set` [`"music"` or `"dynamic"` only; use CLI `prana audio set` for `"off"` or custom presets], `prana_lease_extend`, `prana_lease_revert`, `prana_lease_commit`, `prana_bundle`, `prana_reboot_verify`), all defaulting to `dry_run: true` and refusing Tier-2 or `--force`.
- **`prana daemon`:** User-level mode-`0600` Unix socket daemon with peer UID checks, crash-recoverable timed leases, declarative `policies.json` rules, NDJSON event streaming (`daemon events`), and hardened `systemd --user` unit generation (`daemon unit`).
