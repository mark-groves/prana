---
name: prana
description: >
  Hardware diagnostics, telemetry, causal analysis, opt-in sysfs controls,
  speaker tuning, and firmware safety workflows for heterogeneous Linux laptops
  and desktops (Intel, AMD, NVIDIA; ThinkPad, ASUS, Dell, Framework, generic
  ACPI/desktops, with Lenovo Yoga Pro 9 16IMH9 / 83DN as the verified flagship)
  via the `prana` CLI, MCP server, and user daemon. Use when investigating
  battery drain, dGPU wake-locks, thermal throttling, power-profile drift, S0ix
  sleep, SMBIOS/ACPI tables, TAS2781 Dolby speakers, or UEFI ESRT firmware
  readiness on Linux.
---

# `prana` — Linux Hardware Companion (Verified Flagship: Lenovo Yoga Pro 9 16IMH9 `83DN`)

`prana` is a pure safe Blood hardware companion CLI (`zero unsafe`, zero FFI,
zero Arch package dependencies, never modifies `/usr/share/omarchy/`) built for
heterogeneous Linux laptops and desktops across Intel, AMD, and NVIDIA hardware
(ThinkPad, ASUS, Dell, Framework/ChromeOS EC, generic ACPI hosts, and
battery-less desktops), with end-to-end verified flagship coverage on the
**Lenovo Yoga Pro 9 16IMH9 (`83DN`)**. Install this skill as a user symlink so
`omarchy-agent-skills-link` preserves it across updates:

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

## CLI Ergonomics, Color & Completions

- **Semantic ANSI color (`--color auto|always|never`):** defaults to `auto`
  (enabled only on a TTY when `NO_COLOR` is unset/empty and `TERM != dumb`).
  `--json` output is always plain JSON with zero ANSI escape sequences.
- **Short flags:** `-j` (`--json`), `-n` (`--dry-run`), `-i` (`--only-issues`
  on `doctor`), `-o` (`--out`), `-s` (`--seconds` on `probe-burst`), `-c`
  (`--count` on `watch`), `-r` (`--ring` on `watch`/`daemon`).
- **Shell completions:**
  ```sh
  prana completions bash
  prana completions zsh
  prana completions fish
  ```

## Read-Only-First Diagnostic Workflow (Tier 0)

Always gather compact structured state before proposing any change:

1. **Single atomic snapshot (~1–2 KB):**
   ```sh
   prana status --json
   ```
   Returns `schema_version: 2`, AC/battery/charge type (including dual & µAh
   batteries or battery-less desktops), package temp (Intel `coretemp` / AMD
   `k10temp`), effective PL1, `thermald_clamp`, fan RPMs, `platform_profile`,
   CPU EPP, active preset, `ppd_profile`/`ppd_drift`, dGPU status/power
   control/client count/unreadable PIDs (NVIDIA/AMD/Intel), audio status,
   `ctl_writable` flags, summary counts, and non-OK issues.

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

5. **Targeted read-only probes & firmware/SMBIOS tables:**
   ```sh
   prana gpu clients --json
   prana esrt --json
   prana tables --json
   prana audio status --json
   prana ctl status --json
   prana watch -c 3 --interval-ms 250 -r 120 -j
   ```
   - `prana tables --json` parses raw SMBIOS (Types 0/1/4/17, omitting serial
     numbers and UUIDs) and ACPI (`FACP` / `BGRT`) tables in zero-allocation
     pure Blood.
   - Unprivileged `gpu clients` reports `unreadable_pids` when other processes'
     `/proc/<pid>/fd` are inaccessible; treat missing visibility as an
     observability gap, not proof that no client exists.

6. **Offline FlightRecorder traces (zero host access on replay):**
   ```sh
   prana trace record laptop.prana-trace --json
   prana trace replay laptop.prana-trace --json
   ```
   Captures a privacy-redacted zstd-compressed `.prana-trace` session of a
   `doctor` run and replays it deterministically on an empty virtual filesystem
   so any laptop or desktop quirk can be debugged offline.

## Exit Codes & Structured Error Envelope

Every command passed `--json` (`-j`) emits JSON on stdout — including on failure:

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
`tables`, `gpu clients`, `audio status`, `ctl status`, `watch`),
snapshots/diffs/bundles/traces (`snapshot`, `diff`, `bundle`, `trace record`,
`trace replay`), `completions`, `fw check`, `fw inspect`, `fw stage` (without
`--apply`), `fw unstage` (without `--apply`), `ctl udev-rules` /
`ctl auto-power-rules`, `ctl ... --dry-run`, `audio set ... --dry-run`,
`notify --dry-run`, and `daemon ping|status|ring|lease list`.

### Tier 1 — `autonomous_safe` (Preview + CAS + Verify)
Reversible, wheel-writable sysfs controls and restart-free Dolby speaker mode
switching:
- `prana ctl preset <quiet|balanced|performance>` (works without `--force` on any Linux host)
- `prana ctl profile <VALUE>`, `prana ctl epp <VALUE>`, `prana ctl kbd <LEVEL>` (standard Linux knobs; work without `--force`)
- `prana ctl charge-start-threshold <0..=99>` and `prana ctl charge-end-threshold <1..=100>` (standard Linux `BAT*/charge_control_{start,end}_threshold`; work without `--force`, enforcing `start < end` cross-threshold validation in both `--dry-run` and live writes)
- `prana ctl conservation|camera|fn-lock|usb-charging <on|off>` (IdeaPad ACPI; `LENOVO / 83DN` DMI-guarded unless `--force`)
- `prana ctl charge-type <Fast|Standard|Long_Life>` (opt-in `BAT*/charge_types`; `LENOVO / 83DN` DMI-guarded via `set_charge_type_checked_cap` unless `--force`)
- `prana audio set <music|dynamic>` (prefer restart-free mode when configured)

Protocol for every Tier-1 write:
1. Preview first with `--dry-run --json` (`-n -j`).
2. Pass `--expect-previous <VAL>` for compare-and-swap (exits `4` with
   `StateConflict` if state changed concurrently — re-read and abort rather
   than blindly retrying).
3. Pass `--verify-seconds <N>` when verifying a knob sticks against `thermald`
   or `power-profiles-daemon`.
4. Check `ppd_drift` in `prana status --json`; if `powerprofilesctl` is active,
   coordinate via `omarchy-powerprofiles-set` rather than fighting the daemon.

### Tier 2 — `human_gated` (NEVER Auto-Execute)
Always stop, explain risk/rollback, and obtain explicit human confirmation for:
- `prana fw stage <FILE> --expected-sha256 <HEX> --apply` (verifies SHA-256
  against `--expected-sha256` when supplied, writes ESP capsule & arms
  `OsIndications`; dry-run `prana fw stage <FILE> --expected-sha256 <HEX>` is
  Tier 0)
- `prana fw unstage --apply` (removes staged capsules & clears `OsIndications`
  bit `0x04` — **stays strictly human-gated even during post-reboot checks!**)
- Installing dynamic device-scoped `/etc/udev/rules.d/90-prana.rules`
  (`prana ctl udev-rules --sysroot DIR --json`) or `91-prana-auto-power.rules`
  (`prana ctl auto-power-rules --sysroot DIR --json`)
- Installing root-owned `/usr/local/bin/prana`
- Any `/etc/modprobe.d/*`, kernel parameter, `thermald`, or PipeWire restart
- Any `--force` DMI override

## Incident Bundles, Diffs & Post-Reboot Verification

```sh
prana snapshot -o /tmp/prana-snap -j
prana diff /tmp/prana-base /tmp/prana-cur -j
prana bundle -o /tmp/prana-bundle -j
prana notify --bundle /tmp/prana-bundle -n -j
prana reboot-verify --bundle /tmp/prana-bundle -j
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

- **`prana mcp`**: pure-`std` stdio JSON-RPC 2.0 server. **12** read-only tools
  are statically restricted to `prana.sysfs.Read` (+ `prana.sysfs.AccessProbe`)
  and exposed by default: `prana_status`, `prana_doctor` (supports
  `only_issues: true` for compact issue-only findings), `prana_explain`,
  `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`,
  `prana_thermal`, `prana_omarchy`, `prana_edid`, `prana_tables`, and
  `prana_plan_tier2` (generates non-executing structured Tier-2 approval plans
  with exact commands and rollback steps). Every tool emits
  `@derive(std.JsonSchema)` derived input schemas and MCP `annotations` with
  `openWorldHint: false`, enforces strict unknown-field rejection on all tools,
  returns structured `ErrorEnvelope` JSON payloads when `isError: true`, and
  routes warnings/errors to `stderr` via `StderrWarnLog`. Write tools
  (`prana_ctl_set` — supporting `charge_control_start_threshold` /
  `charge_control_end_threshold` with `start < end` validation alongside other
  Tier-1 knobs — and `prana_audio_set`) are exposed **only** with
  `--allow-write`, still default to `dry_run: true`, and support
  `expect_previous`. `prana_ctl_set` rejects Tier-2 actions and `--force` with
  a structured `ErrorEnvelope` directing callers to `prana_plan_tier2`, while
  `prana_audio_set` returns a Tier-2 `ApprovalPlan` if a full PipeWire restart
  is required.
- **`prana daemon`**: user-level `0600` Unix socket daemon with fail-closed
  `std.sys.Unix.peer` UID verification (refusing startup if self UID cannot be
  probed and rejecting peers with missing credentials or mismatched non-root
  UID) and `StderrWarnLog` warnings/errors to `stderr`, maintaining a rolling
  telemetry / dGPU wake-burst ring buffer and time-bounded Tier-1 leases with
  automatic expiry rollback. Client subcommands talk directly over the socket
  without manually crafting JSON:
  ```sh
  prana daemon ping [--socket PATH] [-j]
  prana daemon status [--socket PATH] [-j]
  prana daemon ring [--limit N] [--socket PATH] [-j]
  prana daemon lease list [--socket PATH] [-j]
  prana daemon lease create <KNOB> <VALUE> [--ttl-ms 30000] [--expect-previous VAL] [--socket PATH] [-j]
  prana daemon lease extend <ID> [--ttl-ms 30000] [--socket PATH] [-j]
  prana daemon lease revert <ID> [--socket PATH] [-j]
  prana daemon shutdown [--socket PATH] [-j]
  ```
