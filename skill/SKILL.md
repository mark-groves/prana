---
name: prana
description: >
  Hardware diagnostics, telemetry, causal analysis, opt-in sysfs controls,
  speaker tuning, and firmware safety workflows for the Lenovo Yoga Pro 9
  16IMH9 (83DN) on Omarchy Linux via the `prana` CLI, MCP server, and user
  daemon. Use when investigating battery drain, dGPU wake-locks, thermal
  throttling, power-profile drift, S0ix sleep, TAS2781 Dolby speakers, or UEFI
  ESRT firmware readiness on this machine.
---

# `prana` — Lenovo Yoga Pro 9 16IMH9 (`83DN`) Hardware Companion

`prana` is a pure safe Blood hardware companion CLI (`zero unsafe`, zero Arch
package dependencies, never modifies `/usr/share/omarchy/`). Install this skill
as a user symlink so `omarchy-agent-skills-link` preserves it across updates:

```sh
ln -sfn /path/to/prana/skill ~/.agents/skills/prana
```

## Hard Invariants (Always Enforce)

- **Never modify `/usr/share/omarchy/`** and never invoke
  `omarchy-update-firmware` (it runs `omarchy-pkg-add fwupd`).
- **Never install Arch packages** (`pacman`, `yay`, `paru`, `fwupd`,
  `innoextract`, `cabextract`, `7z`).
- **Never write directly to** RAPL limits, `tcc_offset_degree_celsius`,
  `max_perf_pct`, PCI runtime PM (`power/control`), `VPC2004:00/fan_mode`,
  `driver_override`, `uevent`, or UEFI efivars outside `prana`'s gated
  commands.
- **Never auto-run Tier-2 mutations** (including `prana fw stage --apply` and
  `prana fw unstage --apply` — even inside post-reboot resume workflows).
- **Never pass `--force`** to bypass the `LENOVO / 83DN` DMI guard (enforced on
  IdeaPad ACPI toggles `conservation`, `camera`, `fn-lock`, `usb-charging` and
  `prana ctl charge-type`) without explicit user approval. Standard Linux knobs
  (`profile`, `epp`, `charge-start-threshold`, `charge-end-threshold`, `kbd`,
  `preset`, `auto-power`) work without `--force` on any Linux host.

## Read-Only-First Diagnostic Workflow (Tier 0)

Always gather compact structured state before proposing any change:

1. **Single atomic snapshot (~1–2 KB):**
   ```sh
   prana status --json
   ```
   Returns `schema_version: 2`, AC/battery/charge type, package temp, effective
   PL1, `thermald_clamp`, fan RPMs, `platform_profile`, CPU EPP, active preset,
   `ppd_profile`/`ppd_drift`, dGPU status/power control/client count/unreadable
   PIDs, audio status, `ctl_writable` flags, summary counts, and non-OK issues.

2. **Compact diagnostic findings with stable IDs:**
   ```sh
   prana doctor --json --only-issues
   ```
   Use full `prana doctor --json` only when deep subsystem telemetry (per-core
   temps, EDID, USB-PD, RAPL domains, sleep history) is needed.

3. **Hypothesis-driven causal chains & typed remediations:**
   ```sh
   prana explain --json
   ```
   Check `chains`, `confidence_pct`, `evidence`, `observability_gaps`, and each
   remediation's `tier` (`observe`, `autonomous_safe`, `human_gated`).

4. **Active micro-experiment for transient dGPU wakes or draw spikes:**
   ```sh
   prana probe-burst --seconds 3 --json
   ```
   Reports `mean_power_uw`, `p95_power_uw`, `dgpu_active_duty_pct`, new vs
   persistent GPU clients, and package temp delta.

5. **Targeted read-only probes:**
   ```sh
   prana gpu clients --json
   prana esrt --json
   prana audio status --json
   prana ctl status --json
   prana watch --count 3 --interval-ms 250 --ring 120 --json
   ```
   Note: unprivileged `gpu clients` reports `unreadable_pids` when other
   processes' `/proc/<pid>/fd` are inaccessible; treat missing visibility as an
   observability gap, not proof that no client exists.

## Exit Codes & Structured Error Envelope

Every command passed `--json` emits JSON on stdout — including on failure:

```json
{
  "schema_version": 2,
  "ok": false,
  "command": "ctl profile",
  "error": { "code": "...", "message": "...", "detail": "..." }
}
```

| Exit code | Meaning |
| --- | --- |
| `0` | Success, `warn`, `needs_root` (read-only probes), `dry_run_ready`, `nothing_staged` |
| `1` | Diagnostic `fail`, blocked gate, or I/O error |
| `2` | Invalid CLI argument, value, mode, preset, or out-of-range level |
| `3` | `needs_root` on a mutating command |
| `4` | Guard rejection (`NotTargetModel`) or optimistic concurrency `StateConflict` |

## Autonomy Tiers

### Tier 0 — `observe` (Autonomous)
Read-only probes (`status`, `doctor`, `explain`, `probe-burst`, `esrt`,
`gpu clients`, `audio status`, `ctl status`, `watch`), snapshots/diffs/bundles
(`snapshot`, `diff`, `bundle`), `fw check`, `fw inspect`, `fw stage` (without
`--apply`), `fw unstage` (without `--apply`), `ctl ... --dry-run`,
`audio set ... --dry-run`, and `notify --dry-run`.

### Tier 1 — `autonomous_safe` (Preview + CAS + Verify)
Reversible, wheel-writable sysfs controls and restart-free Dolby speaker mode
switching:
- `prana ctl preset <quiet|balanced|performance>` (works without `--force`)
- `prana ctl conservation|camera|fn-lock|usb-charging <on|off>` (IdeaPad ACPI; `LENOVO / 83DN` DMI-guarded unless `--force`)
- `prana ctl profile <VALUE>`, `prana ctl epp <VALUE>`, `prana ctl kbd <LEVEL>` (standard Linux knobs; work without `--force`)
- `prana ctl charge-start-threshold <0..=99>` and `prana ctl charge-end-threshold <1..=100>` (standard Linux `BAT*/charge_control_{start,end}_threshold`; work without `--force`, enforcing `start < end` cross-threshold validation in both `--dry-run` and live writes)
- `prana ctl charge-type <Fast|Standard|Long_Life>` (opt-in `BAT*/charge_types`; `LENOVO / 83DN` DMI-guarded via `set_charge_type_checked_cap` unless `--force`)
- `prana audio set <music|dynamic>` (prefer restart-free mode when configured)

Protocol for every Tier-1 write:
1. Preview first with `--dry-run --json`.
2. Pass `--expect-previous <VAL>` for compare-and-swap (exits `4` with
   `StateConflict` if state changed concurrently — re-read and abort rather
   than blindly retrying).
3. Pass `--verify-seconds <N>` when verifying a knob sticks against `thermald`
   or `power-profiles-daemon`.
4. Check `ppd_drift` in `prana status --json`; if `powerprofilesctl` is active,
   coordinate via `omarchy-powerprofiles-set` rather than fighting the daemon.

### Tier 2 — `human_gated` (NEVER Auto-Execute)
Always stop, explain risk/rollback, and obtain explicit human confirmation for:
- `prana fw stage <FILE> --apply` (writes ESP capsule & arms `OsIndications`)
- `prana fw unstage --apply` (removes staged capsules & clears `OsIndications`
  bit `0x04` — **stays strictly human-gated even during post-reboot checks!**)
- Installing dynamic device-scoped `/etc/udev/rules.d/90-prana.rules`
  (`prana ctl udev-rules`) or `91-prana-auto-power.rules`
- Installing root-owned `/usr/local/bin/prana`
- Any `/etc/modprobe.d/*`, kernel parameter, `thermald`, or PipeWire restart
- Any `--force` DMI override

## Incident Bundles, Diffs & Post-Reboot Verification

```sh
prana snapshot --out /tmp/prana-snap --json
prana diff /tmp/prana-base /tmp/prana-cur --json
prana bundle --out /tmp/prana-bundle --json
prana notify --bundle /tmp/prana-bundle --dry-run --json
prana reboot-verify --bundle /tmp/prana-bundle --json
```

`snapshot` and `bundle` redact serial numbers, GPU UUIDs, DMI serials/UUIDs,
and EDID serials. `prana notify` prefers `omarchy-notification-send` and falls
back cleanly to `notify-send --` (`--` option terminator, zero shell
interpolation) on non-Omarchy DEs. `reboot-verify` writes
`<bundle>/post-reboot.md` instructing `omarchy agent resume` to run **strictly
read-only** checks (`prana diff`, `prana esrt --json`, and dry-run
`prana fw unstage --json`). It must never auto-run `fw unstage --apply`.

## Headless Privilege (`pkexec` + `omarchy.polkit`)

Never spawn interactive `sudo` blindly inside a headless agent turn. When a
human explicitly approves a single privileged command (for example,
`sudo prana esrt --json` or `prana gpu clients --json` for full `/proc`
visibility), announce it to Omarchy's polkit agent first and run via `pkexec`:

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT and GPU clients"
pkexec /usr/local/bin/prana esrt --json
```

## MCP Server & User Daemon

- **`prana mcp`**: pure-`std` stdio JSON-RPC 2.0 server. **11** read-only tools
  are statically restricted to `prana.sysfs.Read` (+ `prana.sysfs.AccessProbe`)
  and exposed by default: `prana_status`, `prana_doctor`, `prana_explain`,
  `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`,
  `prana_thermal`, `prana_omarchy`, `prana_edid`, and `prana_tables`. Every tool
  emits `@derive(std.JsonSchema)` derived input schemas and MCP `annotations`
  with `openWorldHint: false`, enforces strict unknown-field rejection on all
  tools, and routes warnings/errors to `stderr` via `StderrWarnLog`. Write tools
  (`prana_ctl_set` — supporting `charge_control_start_threshold` /
  `charge_control_end_threshold` with `start < end` validation alongside other
  Tier-1 knobs — and `prana_audio_set`) are exposed **only** with
  `--allow-write`, still default to `dry_run: true`, support `expect_previous`,
  and refuse Tier-2 or `--force` mutations (returning a structured
  `ApprovalPlan`).
- **`prana daemon`**: user-level `0600` Unix socket daemon with fail-closed
  `std.sys.Unix.peer` UID verification (refusing startup if self UID cannot be
  probed and rejecting peers with missing credentials or mismatched non-root
  UID) and `StderrWarnLog` warnings/errors to `stderr`, maintaining a rolling
  telemetry / dGPU wake-burst ring buffer and time-bounded Tier-1 leases with
  automatic expiry rollback (`ping`, `status`, `ring`, `leases`,
  `lease_create`, `lease_extend`, `lease_revert`, `shutdown`).
