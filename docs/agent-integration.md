# Agent Integration & Blood Safety Architecture

This document describes `prana` v2's machine-readable contracts, autonomy tiers,
Omarchy skill installation, MCP server, user daemon, and Blood-native safety
architecture.

## Hard Invariants

1. **Pure safe Blood (`v0.0.27`):** zero `unsafe` blocks across the codebase.
2. **Zero Arch package dependencies:** never installs or invokes `pacman`,
   `yay`, `paru`, `fwupd`, `innoextract`, `cabextract`, or `7z`. Firmware
   transport and extraction reuse only pre-installed `curl`, `sha256sum`,
   `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, and `chattr`.
3. **Never modifies `/usr/share/omarchy/`** and never invokes
   `omarchy-update-firmware`.
4. **Fail-closed hardware safety:** dry-run defaults on `fw stage`/`unstage`,
   DMI `LENOVO / 83DN` guard (no silent fallback when `product_name` is empty),
   live ESRT cross-check, post-rename FAT32 `sha256sum` read-back, and Tier-2
   human gating on every firmware flash or unstage mutation.
5. **Minimal privilege boundaries:** `needs_root` reporting without crashing,
   7-attribute `90-prana-yoga-83dn.rules`, and `0600` Unix daemon socket.

## Versioned JSON Contract (`schema_version: 2`)

Every command supports `--json` and emits valid JSON on **stdout** — including
on errors:

```json
{
  "schema_version": 2,
  "ok": false,
  "command": "ctl preset",
  "error": {
    "code": "STATE_CONFLICT",
    "message": "Previous value did not match expected state",
    "detail": "expected=balanced actual=performance",
    "privilege": null
  }
}
```

### Normalized Exit Codes

| Code | Meaning |
| --- | --- |
| `0` | Success, `warn`, `needs_root` on read-only probes, `dry_run_ready`, `nothing_staged` |
| `1` | Diagnostic `fail`, blocked gate, or I/O error |
| `2` | Invalid CLI flag, value, preset, audio mode, or out-of-range level |
| `3` | `needs_root` on mutating command |
| `4` | Guard rejection (`NotTargetModel`) or CAS `StateConflict` (`--expect-previous`) |

### Atomic Status Snapshot (`prana status --json`)

Designed as a single fast probe for both agents and the `markgroves.prana`
Omarchy bar widget (replacing the legacy 4-subprocess fan-out):

- Power: `ac_online`, `battery_pct`, `battery_status`, `battery_power_uw`,
  `battery_health_pct_x10`, `charge_type`, `conservation_mode`
- Thermals & fans: `pkg_temp_mc`, `effective_pl1_uw`, `thermald_clamp`,
  `fan1_rpm`, `fan2_rpm`
- Profile & drift: `platform_profile`, `cpu_epp`, `active_preset`,
  `ppd_profile`, `ppd_drift`
- dGPU: `dgpu_status`, `dgpu_power_control`, `dgpu_client_count`,
  `dgpu_unreadable_pids`
- Audio: `audio_mode`, `audio_available_modes`, `audio_quad_amp_ready`,
  `audio_restart_free`, `audio_ready`
- Controls: `ctl_writable` (`conservation`, `camera`, `fn_lock`,
  `usb_charging`, `profile`, `epp`, `kbd`, `charge_type`) and `ctl_values`
  (`camera`, `fn_lock`, `usb_charging`, `kbd_level`, `kbd_max`)
- Diagnostics: `summary` (`ok`, `warn`, `fail`, `needs_root`) and `issues`
  (`id`, `severity`, `category`, `title`, `detail`, `hint`)

## Diagnostic, Causal & Incident Commands

| Command | Purpose |
| --- | --- |
| `prana status [--json]` | Single atomic hardware + control + drift snapshot |
| `prana doctor [--json] [--only-issues]` | Full report or compact issue-only view with stable finding IDs |
| `prana explain [--json]` | Causal chains (`THERMAL_PL1_CLAMP`, `PWR_POWERPROFILESD_CONFLICT`, `HIGH_IDLE_DRAW`, `GPU_WAKE_LOCK`, `SLEEP_S0IX_REGRESSION`, `AUDIO_AMP_OR_I2C_PM`, `BAT_RAPID_CHARGE`), confidence, observability gaps, and tiered remediations |
| `prana probe-burst [--seconds N] [--json]` | Active micro-experiment (`1..=10s`, default `3s`) measuring mean/p95 draw, dGPU active duty %, new vs persistent GPU clients, and package temp delta |
| `prana snapshot --out DIR [--json]` | Sanitized `--sysroot`-shaped snapshot (omits GPU UUID, battery/DMI/EDID serials) + `meta.json` redaction attestation |
| `prana diff <BASE_DIR> <CUR_DIR> [--json]` | Structured diff of issues, BIOS, ESRT, profile, thermal clamp, dGPU, audio, and S0ix delta |
| `prana bundle --out DIR [--json]` | Redacted incident directory (`status.json`, `doctor_issues.json`, `explain.json`, `snapshot/`, `remediation_plan.json`, `redaction.json`) |
| `prana notify --bundle DIR [--dry-run] [--json]` | Strict-argv `omarchy-notification-send` command (up to 3 safe `--action` buttons, zero shell interpolation) |
| `prana reboot-verify --bundle DIR [--register] [--json]` | Captures pre-reboot snapshot and writes `<bundle>/post-reboot.md` for strictly read-only `omarchy agent resume` checks (`fw unstage --apply` stays human-gated!) |
| `prana tables [--json]` | Zero-alloc pure-Blood SMBIOS (Types 0/1/4/17, omitting serial/UUID) & ACPI (`FACP`/`FADT` `low_power_s0_idle_capable`, `BGRT`) reader |
| `prana trace record <FILE> [--json]` | Capture a `doctor` probe session into a zstd-compressed `.prana-trace` flight-recorder bundle |
| `prana trace replay <FILE> [--json]` | Deterministically replay a `.prana-trace` bundle on `std.sys.Fs.Empty` with zero host access |

## Control Safety Flags

All mutating `prana ctl` verbs (`conservation`, `camera`, `fn-lock`,
`usb-charging`, `profile`, `epp`, `kbd`, `preset`, `auto-power`,
`charge-type`) support:

- `--dry-run`: validate and print planned change without writing sysfs.
- `--expect-previous <VAL>`: optimistic concurrency compare-and-swap; returns
  exit `4` (`STATE_CONFLICT`) if live state changed.
- `--verify-seconds <N>`: re-read after `N` seconds to confirm persistence.
- `--json`: emit structured result or error envelope on stdout.

## Autonomy Tiers & Polkit

- **Tier 0 (`observe`):** read-only probes, dry runs, `snapshot`, `diff`,
  `bundle`, `fw check`/`inspect`.
- **Tier 1 (`autonomous_safe`):** reversible wheel-writable `ctl` knobs and
  restart-free `audio set music|dynamic` (use `--dry-run`, `--expect-previous`,
  and `--verify-seconds`).
- **Tier 2 (`human_gated`):** `fw stage --apply`, **`fw unstage --apply`**,
  udev rules, root-owned `/usr/local/bin/prana`, modprobe/kernel changes,
  PipeWire restarts, and `--force` DMI overrides.

When a user approves a privileged headless action, announce it via
`omarchy.polkit` before invoking `pkexec`:

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT and GPU clients"
pkexec /usr/local/bin/prana esrt --json
```

## Install the Omarchy Agent Skill (Opt-In)

`omarchy-agent-skills-link` explicitly preserves user symlinks outside
`default/agents/skills/`, so no files under `/usr/share/omarchy/` are touched:

```sh
ln -sfn "$PWD/skill" ~/.agents/skills/prana
```

## MCP Server (`prana mcp`) & User Daemon (`prana daemon`)

- **MCP server (`src/mcp.blood`):** pure-`std` stdio JSON-RPC 2.0 server
  implementing `initialize`, `notifications/initialized`, `ping`, `tools/list`,
  and `tools/call`. Read-only tools are statically typed with
  `needs { prana.sysfs.SysfsRead }` so they cannot mutate `/sys` or `/boot`.
  Write tools (`prana_ctl_set`, `prana_audio_set`) are hidden and rejected
  unless `--allow-write` is explicitly passed, default to `dry_run: true`,
  support `expect_previous`, and return an `ApprovalPlan` instead of executing
  Tier-2 mutations.
- **User daemon (`src/daemon.blood`):** listens on a `0600` Unix domain socket
  via `std.sys.Unix.listen_with_mode`, tracks rolling `WatchState.with_ring`
  telemetry & dGPU wake bursts, manages time-bounded Tier-1 `LeaseRecord`
  entries with automatic expiry rollback, and serves the JSON line protocol
  (`ping`, `status`, `ring`, `leases`, `lease_create`, `lease_revert`).

## Blood Safety & Performance Architecture

- **Capability services (`src/sysfs.blood`):** separates `SysfsRead`,
  `SysfsWrite`, and `AccessProbe` with composable forwarding middleware
  (`SysfsWrite.DryRun`, `SysfsWrite.Journal` with `rollback()`, and
  `SysfsRead.Audit`).
- **Linear firmware typestate (`src/fw/stage.blood`):** namespace-sealed
  `linear struct StagePermit` (minted only after all 10 hard gates pass) and
  `linear struct StagedCapsule` (must be consumed via `commit_armed(move s)` or
  `rollback(move s)` on every path), plus preserved post-rename FAT32
  `sha256sum` read-back.
- **Exhaustive crash testing (`src/fw/stage_tests.blood`):** exercises the real
  `stage_firmware` flow under `std.sim.SimDisk` + `std.sys.SimFs` +
  `std.sim.sim_fs_cut_sweep()` and `SimFsFaults` (`eio_at`, `short_write_at`,
  `space`).
- **Zero-copy & zero-alloc binary parsers:** `std.sys.Fs.mmap_ro_os` in
  `src/fw/inspect.blood` (with single-pass `bsdtar -tvf --numeric-owner`),
  SIMD `$` marker scanning in `src/fw/insyde.blood` (`std.simd.u8x32`), and
  `@budget(max_heap_allocs: 0)` parsers with `std.Tape` property tests in
  `src/hw/edid.blood` and `src/hw/tables.blood`.
- **Flight Recorder (`src/flight.blood`):** `SysfsRead.Record` captures real
  sysfs sessions into zstd-compressed `PRNT` trace bundles (`bind.Pack` +
  `std.compress.zstd`) that replay deterministically on `std.sys.Fs.Empty` via
  `SysfsRead.Replay`.
- **Release build optimization:** `blood build --opt z -o prana` produces a compact, self-contained release binary without requiring `ld.lld`.
