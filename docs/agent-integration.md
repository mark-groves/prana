# Agent Integration & Blood Safety Architecture

This document describes `prana` v2's machine-readable contracts, autonomy tiers,
Omarchy skill installation, MCP server, user daemon, and Blood-native safety
architecture.

## Hard Invariants

1. **Pure safe Blood (`v0.0.28`, `prana v0.2.0`):** zero `unsafe` blocks across the codebase, compile-time zero-FFI capability sandbox in `package.blood` (`caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler]`), and strict `blood-lint.json` (`{"lexicon": true}`, zero `allow` suppressions, `blood lint` = `0 warnings, 0 advice`, `blood lint --dead` = `0 dead`).
2. **Zero Arch package dependencies:** never installs or invokes `pacman`,
   `yay`, `paru`, `fwupd`, `innoextract`, `cabextract`, or `7z`. Firmware
   transport and extraction reuse only pre-installed `curl`, `sha256sum`,
   `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, and `chattr`.
3. **Never modifies `/usr/share/omarchy/`** and never invokes
   `omarchy-update-firmware` (and falls back cleanly to standard Linux
   `notify-send --` with `--` option terminator on non-Omarchy desktop
   environments).
4. **Fail-closed hardware safety across heterogeneous Linux hosts:** standard
   Linux knobs (`platform_profile`, `cpu_epp`,
   `charge_control_{start,end}_threshold` via `charge-start-threshold` `0..=99`
   and `charge-end-threshold` `1..=100` with `start < end` cross-threshold
   validation, `*:kbd_backlight`, `preset`, `auto-power`) work without `--force`
   on any Linux host, while IdeaPad-specific ACPI toggles (`conservation`,
   `camera`, `fn-lock`, `usb-charging`), `prana ctl charge-type`
   (`BAT*/charge_types`, `set_charge_type_checked_cap`), and Lenovo firmware
   staging remain strictly gated (`LENOVO / 83DN` DMI guard, dry-run defaults on
   `fw stage`/`unstage`, live ESRT cross-check, crash-safe
   `AtomicFile.commit_durable_staged`, post-rename FAT32 `sha256sum` read-back,
   and Tier-2 human gating on every firmware flash or unstage mutation).
5. **Minimal privilege boundaries:** `needs_root` reporting without crashing,
   dynamic device-scoped `90-prana.rules` tailored to discovered hardware, and
   a mode-`0600` Unix daemon socket with fail-closed `std.sys.Unix.peer` UID
   verification (refusing startup if self UID cannot be probed via `Unix.peer`
   and rejecting peers with missing credentials or mismatched non-root UID).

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
  `usb_charging`, `profile`, `epp`, `kbd`, `charge_type`,
  `charge_start_threshold`, `charge_end_threshold`) and `ctl_values`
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
| `prana notify --bundle DIR [--dry-run] [--json]` | Strict-argv notification dispatcher preferring `omarchy-notification-send` (up to 3 safe `--action` buttons) and falling back to standard Linux `notify-send --` (`--` option terminator before title/body, zero shell interpolation) on non-Omarchy DEs |
| `prana reboot-verify --bundle DIR [--register] [--json]` | Captures pre-reboot snapshot and writes `<bundle>/post-reboot.md` for strictly read-only `omarchy agent resume` checks (`fw unstage --apply` stays human-gated!) |
| `prana tables [--json]` | Zero-alloc pure-Blood SMBIOS (Types 0/1/4/17, omitting serial/UUID) & ACPI (`FACP`/`FADT` `low_power_s0_idle_capable`, `BGRT`) reader |
| `prana trace record <FILE> [--json]` | Capture a `doctor` probe session into a zstd-compressed `.prana-trace` flight-recorder bundle |
| `prana trace replay <FILE> [--json]` | Deterministically replay a `.prana-trace` bundle on `std.sys.Fs.Empty` with zero host access |

## Control Safety Flags

All mutating `prana ctl` verbs (`conservation`, `camera`, `fn-lock`,
`usb-charging`, `profile`, `epp`, `kbd`, `preset`, `auto-power`,
`charge-type`, `charge-start-threshold`, `charge-end-threshold`) support:

- `--dry-run`: validate and print planned change without writing sysfs.
- `--expect-previous <VAL>`: optimistic concurrency compare-and-swap; returns
  exit `4` (`STATE_CONFLICT`) if live state changed.
- `--verify-seconds <N>`: re-read after `N` seconds to confirm persistence.
- `--force`: override the `LENOVO / 83DN` DMI guard on IdeaPad-specific ACPI
  toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and
  `charge-type` (`set_charge_type_checked_cap`) only (Tier-2 human-gated).
  Standard Linux knobs (`profile`, `epp`, `charge-start-threshold`,
  `charge-end-threshold`, `kbd`, `preset`, `auto-power`) work without `--force`
  on any Linux host.
- `--json`: emit structured result or error envelope on stdout.

`charge-start-threshold` (`0..=99`) and `charge-end-threshold` (`1..=100`)
enforce `start < end` cross-threshold validation against the companion sysfs
threshold on the same battery in both `--dry-run` and live writes (returning
exit `2` / `INVALID_VALUE` on violation).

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

- **MCP server (`src/mcp.blood`):** pure-`std` stdio JSON-RPC 2.0 server built
  on `std.json.{Cursor, Writer}` and `std.io.{StdinLineReader, StdoutWriter}`,
  implementing `initialize`, `notifications/initialized`, `ping`, `tools/list`,
  and `tools/call`:
  - **Protocol negotiation:** negotiates MCP protocol versions `2024-11-05`,
    `2025-03-26`, and `2025-06-18` (defaulting to `2025-06-18`).
  - **Derived schemas, annotations, strict validation & stderr logging:** emits
    `@derive(std.JsonSchema)` input schemas and MCP tool `annotations`
    (`readOnlyHint`, `destructiveHint`, `idempotentHint`,
    `openWorldHint: false`) on every tool definition, enforces strict
    unknown-field rejection on **all** tools (refusing unknown arguments with
    JSON-RPC `-32602` and rejecting client-supplied `assets_dir`/`config_dir`),
    and installs `StderrWarnLog` to emit only `Warn`/`Error` records to `stderr`
    so `stdout` JSON-RPC framing stays clean.
  - **11 statically isolated read-only tools** (typed strictly with
    `needs { prana.sysfs.Read, prana.sysfs.AccessProbe }` so they cannot
    mutate `/sys` or `/boot`, spawn subprocesses, or perform network I/O):
    `prana_status`, `prana_doctor`, `prana_explain`, `prana_esrt`,
    `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`,
    `prana_thermal`, `prana_omarchy`, `prana_edid`, and `prana_tables`
    (adding `prana_status`, `prana_explain`, and `prana_esrt` alongside the
    subsystem probes).
  - **Opt-in Tier-1 write tools:** `prana_ctl_set` (supporting
    `charge_control_start_threshold` / `charge_control_end_threshold` with
    `start < end` validation alongside other Tier-1 knobs) and `prana_audio_set`
    are hidden and rejected unless `--allow-write` is explicitly passed, default
    to `dry_run: true`, support `expect_previous`, and return an `ApprovalPlan`
    instead of executing Tier-2 or `force: true` mutations.
- **User daemon (`src/daemon.blood`):** listens on a mode-`0600` Unix domain
  socket via `std.sys.Unix.listen_with_mode` with multiplexed non-blocking
  `Poll` + `TimerHeap` client handling, **fail-closed `std.sys.Unix.peer` UID
  verification** (probing daemon self UID via `Unix.pair` + `Unix.peer` at
  startup and refusing to start if unavailable, rejecting any peer with missing
  credentials or a non-matching non-root UID), and `StderrWarnLog` routing
  `Warn`/`Error` logs strictly to `stderr`:
  - Tracks rolling `prana.watch.State.with_ring` telemetry & dGPU wake bursts and
    manages time-bounded Tier-1 leases with automatic LIFO expiry rollback.
  - Serves the JSON line protocol verbs: `ping`, `status`, `ring`, `leases`,
    `lease_create`, `lease_extend`, `lease_revert`, and `shutdown`.
  - Exposes matching CLI client subcommands directly under `prana daemon`:
    `prana daemon ping`, `prana daemon status`, `prana daemon ring`,
    `prana daemon lease list|create|extend|revert`, and
    `prana daemon shutdown` (while bare `prana daemon` runs the server).

## Blood Safety & Performance Architecture

- **Compile-time sandbox & strict lint:** `package.blood` pins `version: "0.2.0"`,
  `toolchain: "0.0.28"`, and `caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler]`
  (zero FFI). `blood-lint.json` enforces `{"lexicon": true}` with zero `allow`
  suppressions (`blood lint` = `0 warnings, 0 advice`, `blood lint --dead` = `0 dead`).
- **Capability services & parallel probing (`src/sysfs.blood`, `src/doctor.blood`):**
  separates `shareable service prana.sysfs.Read` (with batched `read_text_batch`),
  `prana.sysfs.Write`, and `shareable service AccessProbe` with composable middleware:
  write-proof `prana.sysfs.Write.DryRun` (requires no `prana.sysfs.Write` dependency),
  `prana.sysfs.Write.Journal` with LIFO `rollback()`, O(1) `Map`-indexed
  `prana.sysfs.Read.Replay`, test-only instrumentation layers (`Read.Audit` and
  `AccessProbe.Record`/`Replay` in `src/sysfs_tests.blood`), and concurrent
  `doctor` probing via `std.tasks.PoolTasks`.
- **Linear firmware typestate & crash-safe staging (`src/fw/stage.blood`):**
  namespace-sealed `linear struct Permit` and `linear struct StagedCapsule`
  (must be consumed via `commit_armed(move s)` or `rollback(move s)` on every
  path), durable `std.sys.AtomicFile.commit_durable_staged`, and post-rename
  FAT32 `sha256sum` read-back.
- **Exhaustive crash testing & sanitizers (`src/fw/stage_tests.blood`):**
  exercises the real `stage_firmware` flow under `std.sim.SimDisk` +
  `std.sys.SimFs` + `std.sim.sim_fs_cut_sweep()` and `SimFsFaults` (`eio_at`,
  `short_write_at`, `space`), across a **363-test** suite run in CI under
  `--dev`, `--release`, `--guard`, `--asan`, `--ubsan`, and `--fuzz 100`.
- **Zero-copy, zero-alloc parsers & microbenchmarks:** `std.sys.Fs.mmap_ro_os`
  in `src/fw/inspect.blood`, SIMD `$` marker scanning in `src/fw/insyde.blood`
  (`std.simd.u8x32`), `@budget(max_heap_allocs: 0)` parsers with `std.Tape`
  property tests in `src/hw/edid.blood` and `src/hw/tables.blood`, plus **4
  `blood bench` microbenchmarks** in `src/bench.blood`.
- **Typed CLI (`src/cli.blood`):** `@derive(cli.Command)` with struct
  flattening, `conflicts:` enforcement, and `cli.ErrorStyle.Json`.
- **Multi-device discovery & quirk isolation (`src/hw/discovery.blood`, `src/hw/quirks.blood`):**
  single-pass `SysfsInventory` and a declarative quirk table isolating Lenovo
  Yoga Pro 9 `83DN` specifics cleanly from heterogeneous Linux hosts.
- **Flight Recorder (`src/flight.blood`):** `prana.sysfs.Read.Record` captures real
  sysfs sessions into zstd-compressed `PRNT` trace bundles (`bind.Pack` +
  `std.compress.zstd`) that replay deterministically on `std.sys.Fs.Empty` via
  O(1) `Map`-indexed `prana.sysfs.Read.Replay`.
- **Portable release build:** `BLOOD_CPU=generic blood build --opt z -o prana`
  produces a ~3.22 MB self-contained native binary depending only on `libc.so.6`.
