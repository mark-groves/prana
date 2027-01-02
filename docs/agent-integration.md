# Agent Integration & Blood Safety Architecture

This document describes `prana` v2's machine-readable contracts, autonomy tiers, Omarchy skill installation, MCP 2025-06-18 server, user daemon, and Blood-native safety architecture.

## Hard Invariants

1. **Pure safe Blood (`v0.0.30`, `prana v0.3.0`):** zero `unsafe` blocks across ~142,600 lines, compile-time zero-FFI capability sandbox in `package.blood` (`caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]`), and strict `blood-lint.json` (`{"lexicon": true}`, zero `@allow` suppressions, `blood lint --offline` = `0 warnings, 0 advice`, `blood lint --dead --offline` = `0 dead`).
2. **Zero Arch package dependencies:** never installs or invokes `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, `cabextract`, or `7z`. Firmware transport, signature verification, and extraction reuse only pre-installed `curl`, `sha256sum`, `openssl`, `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, and `chattr`.
3. **Never modifies `/usr/share/omarchy/`** and never invokes `omarchy-update-firmware` (and falls back cleanly to standard Linux `notify-send --` with `--` option terminator on non-Omarchy desktop environments).
4. **Fail-closed hardware safety across heterogeneous Linux hosts:** standard Linux knobs (`platform_profile`, `cpu_epp`, `backlight_brightness`, `charge_control_{start,end}_threshold` with `start < end` cross-threshold validation, `*:kbd_backlight`, `preset`, `auto-power`) work without `--force` on any Linux host, while IdeaPad-specific ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `charge-type` enforce the `LENOVO / 83DN` DMI guard unless `--force` is passed. `fw stage`/`unstage` default to dry-run (`--apply` is strictly Tier-2 human-gated).
5. **Minimal privilege boundaries:** `needs_root` reporting without crashing, dynamic device-scoped `90-prana.rules` (strict `[A-Za-z0-9._:-]+` allowlist + `--`), `prana setup --apply` restricted strictly to user-owned Tier-1 files (with realpath/parent-symlink containment), `prana fix --apply-safe` restricted strictly to `autonomous_safe` Tier-1 remediations, and a mode-`0600` Unix daemon socket with fail-closed `std.sys.Unix.peer` UID verification.

## Versioned JSON Contract (`schema_version: 2`)

Every command supports `--json` (`-j`) and emits valid JSON on **stdout** — including on errors:

```json
{
  "schema_version": 2,
  "ok": false,
  "command": "prana ctl preset",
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
| `1` | Diagnostic `fail`, unhealthy audio check, verification rollback, refused explicit fix, blocked gate, or I/O error |
| `2` | Invalid CLI flag, value, component, preset, audio mode, unknown fix ID, or out-of-range level |
| `3` | `needs_root` on mutating command |
| `4` | Guard rejection (`NotTargetModel`) or CAS `StateConflict` (`--expect-previous`) |

## Key Agent-Ready Commands

| Command | Purpose |
| --- | --- |
| `prana status --json` | Single atomic hardware, power, thermal, dGPU, audio, control, daemon, and issue snapshot |
| `prana doctor [--only-issues] [--fix] --json` | Full or issues-only diagnostic report (`--fix` emits dry-run grouped remediation plan) |
| `prana explain --json` | Causal chains (thermal/BDPROCHOT, underpowered charger, PPD drift, CPU cluster divergence, dGPU wake-locks, S0ix/PCIe PM, TAS2781/Cirrus/SOF audio, rapid charge, longitudinal kernel/BIOS regressions) + tiered remediations |
| `prana fix [--apply-safe] [--id REM_...] --json` | Grouped `[Tier 1 safe]` / `[Tier 2 human-gated]` / `[Observe]` plan; `--apply-safe` runs ONLY `autonomous_safe` items with CAS + `VerifyGuard` rollback |
| `prana probe-burst [--seconds N] --json` | Active `1..=10s` micro-experiment with power budget, C-state/`pmc_core` deltas, top CPU/context-switch processes, IRQ/wakeup deltas, and dGPU duty |
| `prana security --json` | Full hardware/platform security posture (Secure Boot, TPM 2.0, IOMMU/DMA, kernel mitigations, ACPI WSMT/DMAR/IVRS/TPM2, privacy) |
| `prana passport [--markdown \| --json] [--trend]` | Shareable, self-verified, privacy-redacted hardware passport report card |
| `prana display status \| ac-switch --json` | EDID/DisplayID 2.0, backlight, compositor modes (Hyprland/KDE/wlr-randr), and AC/battery Hz/VRR switching |
| `prana audio list \| status \| set \| sinks \| health \| bt --json` | Generic & Dolby restart-free EQ presets (`off` bypass), PipeWire runtime health (Dummy Output/xruns), and Bluetooth codec inspection/switching |
| `prana profile list \| show \| apply --json` | Reversible multi-knob Tier-1 scenes with atomic LIFO journal rollback or composite `--ttl-ms` daemon leases |
| `prana setup [--apply] --json` | Dry-run-first host audit; `--apply` installs ONLY user-owned Tier-1 files and emits audited Tier-2 root commands |
| `prana trace record \| replay \| inspect \| audit \| profile-draft --json` | Redacted zstd-compressed **PRNT v2** flight-recorder lifecycle (zero host access on replay) |
| `prana diff <BASE> <CUR> --json` | Direct comparison of snapshots, sysroots, or `.prana-trace` archives |
| `prana history \| timeline list\|record\|regress\|diff-last-good --json` | Longitudinal hardware ledger and regression bisection |
| `prana bundle --out DIR --json` | Complete redacted incident package (includes `trace.prana-trace` and opportunistic `daemon_context.json`) |

## Autonomy Tiers & Polkit

- **Tier 0 (`observe`):** read-only probes (`status`, `doctor`, `explain`, `probe-burst`, `security`, `passport`, `display status`, `audio list|status|sinks|health|bt`, `profile list|show`, `tables`, `esrt`, `gpu clients`, `history`, `timeline list|regress|diff-last-good`), dry-runs (`setup`, `fix`, `ctl ... --dry-run`, `profile apply --dry-run`, `fw stage` / `fw unstage` without `--apply`), `snapshot`, `diff`, `bundle`, `trace`, and `prana_plan_tier2`.
- **Tier 1 (`autonomous_safe`):** reversible wheel-writable `ctl` knobs (`preset`, `profile`, `epp`, `kbd`, `brightness`, `charge-start-threshold`, `charge-end-threshold`, IdeaPad toggles on `83DN`), restart-free `audio set <mode|off>`, `audio bt codec`, `display ac-switch`, `profile apply`, `fix --apply-safe`, `setup --apply` (user-owned files only), and daemon leases (`--ttl-ms`). Always preview with `--dry-run`, guard with `--expect-previous`, and verify with `--verify-seconds`.
- **Tier 2 (`human_gated`):** `fw stage --apply`, **`fw unstage --apply`**, `/etc/udev/rules.d/*`, root-owned `/usr/local/bin/prana`, modprobe/kernel changes, full PipeWire restarts, and `--force` DMI overrides. Never auto-executed by `prana mcp`, `prana daemon`, `prana setup --apply`, or `prana fix --apply-safe`.

When a user approves a privileged headless action, announce it via `omarchy.polkit` before invoking `pkexec`:

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT and GPU clients"
pkexec /usr/local/bin/prana esrt --json
```

## Install the Omarchy Agent Skill (Opt-In)

`prana setup --apply --components skill` (or `ln -sfn "$PWD/skill" ~/.agents/skills/prana`) installs a user-owned symlink that `omarchy-agent-skills-link` preserves across updates without modifying `/usr/share/omarchy/`.

## MCP 2025-06-18 Server (`prana mcp`)

Pure-`std` stdio JSON-RPC 2.0 server (`src/mcp.blood`) negotiating protocol versions `2024-11-05`, `2025-03-26`, and `2025-06-18` (default `2025-06-18`), with `@derive(std.JsonSchema)` input schemas across all tools (and `outputSchema` on 7 core tools under `2025-06-18`), tool `annotations` (`openWorldHint: false`), strict unknown-field rejection, and `StderrWarnLog` to `stderr`:

- **20 read-only tools (default, statically isolated from hardware writes):**
  `prana_status`, `prana_doctor`, `prana_explain`, `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`, `prana_thermal`, `prana_omarchy`, `prana_edid`, `prana_tables`, `prana_plan_tier2`, `prana_probe_burst`, `prana_daemon_status`, `prana_daemon_ring`, `prana_daemon_leases`, `prana_policy_explain`, `prana_diff`, `prana_security`, and `prana_history`.
- **+7 opt-in Tier-1 write tools (`--allow-write`, 27 total; default `dry_run: true`, refuse Tier-2/`--force`):**
  `prana_ctl_set` (covers all 11 canonical `prana.ctl.Knob` controls including `backlight_brightness` plus `preset`), `prana_audio_set` (accepts `"music"` or `"dynamic"` only; use CLI `prana audio set` for `"off"` or custom user presets), `prana_lease_extend`, `prana_lease_revert`, `prana_lease_commit`, `prana_bundle`, and `prana_reboot_verify`.
- **5 subscribable resources (`resources/list`, `resources/read`, `resources/subscribe`, live `notifications/resources/updated` relayed from daemon):**
  `prana://status`, `prana://explain`, `prana://daemon/ring`, `prana://daemon/leases`, and `prana://history/summary`.
- **5 guided prompts (`prompts/list`, `prompts/get`):**
  `diagnose_battery_drain`, `triage_dgpu_wakelock`, `investigate_thermal_clamp`, `safe_bios_update_plan`, and `post_reboot_firmware_verify`.

## User Hardware Daemon (`prana daemon`)

Listens on a mode-`0600` Unix domain socket (`$XDG_RUNTIME_DIR/prana.sock`) with multiplexed `Poll` + `TimerHeap` client handling and fail-closed `std.sys.Unix.peer` UID verification:
- Rolling telemetry & dGPU wake-burst ring buffer (directly consumed by `prana watch --daemon`, `prana bundle`, and `prana mcp`).
- WAL-persisted time-bounded Tier-1 leases (`create`, `extend`, `revert`, `commit`) with crash recovery and automatic LIFO expiry rollback.
- Declarative `$XDG_CONFIG_HOME/prana/policies.json` policy engine (`status`, `dry-run`, `history`, `reload`) with hysteresis, cooldowns, and human/manual-lease priority yielding.
- Live NDJSON event streaming (`prana daemon events [--filter TYPES]`) and hardened user unit generation (`prana daemon unit`: `UMask=0077`, `NoNewPrivileges=yes`, `PrivateTmp=yes`, `KillSignal=SIGTERM`).
