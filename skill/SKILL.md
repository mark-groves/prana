---
name: prana
description: >
  Hardware diagnostics, interactive cockpit, causal analysis, safe Tier-1 fixes,
  display/backlight/scene controls, universal PipeWire/BT audio, platform
  security auditing, FlightRecorder traces, and zero-fwupd LVFS/UEFI firmware
  workflows for heterogeneous Linux laptops and desktops via the `prana` CLI,
  MCP 2025-06-18 server, and user daemon. Use when investigating battery drain,
  dGPU wake-locks, thermal throttling, power-profile drift, S0ix sleep,
  SMBIOS/ACPI tables, Secure Boot/TPM/IOMMU posture, TAS2781/Cirrus/SOF/BT
  audio, display refresh/VRR, or UEFI/LVFS firmware readiness on Linux.
---

# `prana` — Linux Hardware Companion (Verified Flagship: Lenovo Yoga Pro 9 16IMH9 `83DN`)

`prana` is a pure safe Blood hardware companion CLI (`zero unsafe`, zero FFI,
`libc.so.6`-only, zero Arch package dependencies, never modifies
`/usr/share/omarchy/`) built for heterogeneous Linux laptops and desktops across
Intel, AMD, and NVIDIA hardware (15 OEM/EC platform backends + generic ACPI &
battery-less desktops), with end-to-end verified flagship coverage on the
**Lenovo Yoga Pro 9 16IMH9 (`83DN`)**. Install this skill via
`prana setup --apply --components skill` or manually as a user symlink so
`omarchy-agent-skills-link` preserves it across updates:

```sh
ln -sfn /path/to/prana/skill ~/.agents/skills/prana
```

## Hard Invariants (Always Enforce)

- **Never modify `/usr/share/omarchy/`** and never invoke
  `omarchy-update-firmware` (it runs `omarchy-pkg-add fwupd`).
- **Never install Arch packages** (`pacman`, `yay`, `paru`, `fwupd`,
  `innoextract`, `cabextract`, `7z`).
- **Never auto-run Tier-2 mutations** (including `prana fw stage --apply`,
  `prana fw unstage --apply`, `/etc/udev/rules.d/*`, root `/usr/local/bin/prana`,
  or `--force` DMI overrides — even inside post-reboot resume workflows).
- **Standard Linux knobs work without `--force`** on any Linux host:
  `profile`, `epp`, `brightness`, `charge-start-threshold`,
  `charge-end-threshold`, `kbd`, `preset`, `auto-power`. IdeaPad ACPI toggles
  (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `charge-type` stay
  `LENOVO / 83DN` DMI-guarded unless `--force` is explicitly approved.

## Read-Only-First Diagnostic Workflow (Tier 0)

Always gather compact structured state before proposing any change:

1. **Single atomic snapshot:** `prana status --json`
2. **Issues-only findings (or dry-run fix plan):** `prana doctor --only-issues --json` / `prana doctor --fix --json`
3. **Causal chains & grouped remediations:** `prana explain --json` / `prana fix --json`
4. **Active micro-experiment (power budget, C-states, `pmc_core`, top CPU/IRQ/wakeup deltas, dGPU duty):** `prana probe-burst --seconds 3 --json`
5. **Display, audio & security probes:**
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
6. **Time Machine (PRNT v2 traces, diffs, longitudinal ledger & timeline bisect):**
   ```sh
   prana trace record laptop.prana-trace --json
   prana trace replay laptop.prana-trace --json
   prana trace audit laptop.prana-trace --json
   prana trace profile-draft laptop.prana-trace --json
   prana diff base.prana-trace cur.prana-trace --json
   prana history --days 30 --json
   prana timeline regress --json
   ```
7. **Live monitoring:** `prana watch --plain -c 3 --interval-ms 250 -j` (agents) or `prana watch --daemon` (interactive zero-FFI TTY cockpit for humans).

## Exit Codes & Structured Error Envelope

Every command with `--json` (`-j`) emits `schema_version: 2` JSON on stdout (including errors):

| Exit code | Meaning |
| --- | --- |
| `0` | Success, `warn`, `needs_root` (read-only probes), `dry_run_ready`, `nothing_staged` |
| `1` | Diagnostic `fail`, unhealthy audio, verification rollback, refused explicit fix, blocked gate, or I/O error |
| `2` | Invalid CLI flag/value/component/preset/audio mode, unknown fix ID, or out-of-range level |
| `3` | `needs_root` on a mutating command |
| `4` | Guard rejection (`NotTargetModel`) or optimistic concurrency `StateConflict` |

## Autonomy Tiers

### Tier 0 — `observe` (Autonomous)
Read-only probes (`status`, `doctor`, `explain`, `probe-burst`, `security`, `passport`, `display status`, `audio list|status|sinks|health|bt`, `profile list|show`, `esrt`, `tables`, `gpu clients`, `history`, `timeline list|regress|diff-last-good`, `watch --plain`), dry-runs (`setup`, `fix`, `ctl ... --dry-run`, `profile apply --dry-run`, `display ac-switch --dry-run`, `hook battery-low --dry-run`, `fw stage`/`unstage` without `--apply`), `snapshot`, `diff`, `bundle`, `trace`, `completions`, and `prana_plan_tier2`.

### Tier 1 — `autonomous_safe` (Preview + CAS + Verify)
Reversible wheel-writable controls and user-scoped actions:
- `prana ctl preset <quiet|balanced|performance>`, `profile`, `epp`, `kbd`, `brightness <PCT%|RAW|+N%|-N%>`, `charge-start-threshold <0..=99>`, `charge-end-threshold <1..=100>`, IdeaPad toggles on `83DN`
- `prana fix --apply-safe [--id REM_...]` (executes ONLY `autonomous_safe` Tier-1 items with CAS + `VerifyGuard` rollback; strictly refuses `human_gated`)
- `prana setup --apply` (installs ONLY user-owned Tier-1 files; never touches `/usr/share/omarchy/` or `/etc/udev/rules.d/`)
- `prana audio set <music|dynamic|off|PRESET>` (restart-free unit) and `prana audio bt codec <CODEC>`
- `prana display ac-switch [auto|ac|battery]` and `prana hook battery-low <PCT>`
- `prana profile apply <SCENE> [--ttl-ms MS] [--verify-seconds N]` (atomic LIFO rollback; `--ttl-ms` creates auto-reverting composite daemon leases for sysfs-only scenes and fails closed on non-leased display/audio steps)

Protocol for every Tier-1 write: preview with `-n -j`, pass `--expect-previous` for CAS, and pass `--verify-seconds` when verifying against `thermald` / PPD.

### Tier 2 — `human_gated` (NEVER Auto-Execute)
Always stop, explain risk/rollback, and obtain explicit human confirmation for:
- `prana fw stage <FILE> [--expected-sha256 HEX] --apply` and `prana fw unstage --apply`
- Installing `/etc/udev/rules.d/90-prana.rules`, `91-prana-auto-power.rules`, or root `/usr/local/bin/prana`
- Any `/etc/modprobe.d/*`, kernel parameter, `thermald`, or full PipeWire restart
- Any `--force` DMI override

## Headless Privilege (`pkexec` + `omarchy.polkit`)

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT and GPU clients"
pkexec /usr/local/bin/prana esrt --json
```

## MCP 2025-06-18 Server & User Daemon

- **`prana mcp`**: pure-`std` stdio JSON-RPC 2.0 server exposing **20 read-only tools** by default (`prana_status`, `prana_doctor`, `prana_explain`, `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`, `prana_thermal`, `prana_omarchy`, `prana_edid`, `prana_tables`, `prana_plan_tier2`, `prana_probe_burst`, `prana_daemon_status`, `prana_daemon_ring`, `prana_daemon_leases`, `prana_policy_explain`, `prana_diff`, `prana_security`, `prana_history`), **5 subscribable resources** (`prana://status`, `prana://explain`, `prana://daemon/ring`, `prana://daemon/leases`, `prana://history/summary`), and **5 prompts** (`diagnose_battery_drain`, `triage_dgpu_wakelock`, `investigate_thermal_clamp`, `safe_bios_update_plan`, `post_reboot_firmware_verify`). Adding `--allow-write` exposes **7 Tier-1 write tools** (`27` total: `prana_ctl_set`, `prana_audio_set` [`"music"` or `"dynamic"` only; use CLI `prana audio set` for `"off"` or custom presets], `prana_lease_extend`, `prana_lease_revert`, `prana_lease_commit`, `prana_bundle`, `prana_reboot_verify`), all defaulting to `dry_run: true` and refusing Tier-2 / `--force`.
- **`prana daemon`**: user-level mode-`0600` Unix socket daemon with fail-closed peer UID checks, WAL-persisted auto-expiring leases, declarative `policies.json` engine, NDJSON event streaming (`daemon events`), and hardened `systemd --user` unit (`daemon unit`).
