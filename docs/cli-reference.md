# CLI Reference

Every `prana` command assumes the binary is installed on your `PATH` (for example `~/.local/bin/prana` or `/usr/local/bin/prana`), supports `--json` (`-j`, `schema_version: 2`, including structured stdout JSON error envelopes and `cli.ErrorStyle.Json` flag-parse errors via `@derive(cli.Command)`), global `--color <auto|always|never>`, `-h`/`--help`, `-V`/`--version`, and `--sysroot DIR` where applicable for snapshot/offline testing.

---

## Diagnostics, Forensics & Telemetry (Tier 0, Read-Only)

| Command | Description |
| --- | --- |
| `prana status [--assets-dir DIR] [--config-dir DIR] [--sysroot DIR] [--json]` | Single atomic `schema_version: 2` snapshot: power, battery health, thermals, dual-RAPL PL1 clamp, PPD drift, dGPU state, speaker readiness, controls, daemon liveness, and active issues |
| `prana doctor [--only-issues] [--fix] [--sysroot DIR] [--json]` | Parallel hardware health diagnostics with stable finding IDs (`--only-issues` omits passing checks; `--fix` appends/emits a dry-run Tier-1/Tier-2 remediation plan without mutating hardware) |
| `prana explain [--sysroot DIR] [--json]` | Hypothesis-driven causal chains (thermal/BDPROCHOT, underpowered charger, PPD drift, CPU cluster divergence, dGPU wake-locks, S0ix/PCIe PM, TAS2781/Cirrus/SOF audio, rapid charge, longitudinal kernel/BIOS regressions), confidence scores, and safety-tiered remediations |
| `prana probe-burst [--seconds N] [--sysroot DIR] [--json]` | Active `1..10s` micro-experiment (default `3s`) measuring mean/p95 battery & RAPL draw, dGPU active duty %, new vs persistent GPU clients, CPU idle C-state & `pmc_core` PC2..PC10 deltas, top CPU/context-switch processes, `/proc/interrupts` & `/sys/class/wakeup` deltas, and package temp delta |
| `prana watch [--interval-ms 1000] [--count N] [--ring N] [--plain] [--daemon] [--socket PATH] [--no-clear] [--assets-dir DIR] [--config-dir DIR] [--sysroot DIR] [--json]` | Zero-FFI interactive `std.sys.Tty` cockpit on TTY sessions (Unicode sparklines for Battery W, RAPL CPU W, Pkg Temp, Fan RPM, dGPU duty %; Tier-1 hotkeys `1`/`2`/`3` presets, `c` conservation, `a` restart-free audio, `e` explain drawer, `b` 3s probe-burst overlay, `s` redacted bundle, `Space` pause, `q`/Ctrl+C exit; Omarchy `colors.toml` 24-bit palette sync; `--daemon` ring/wake-burst/lease TTL hydration). Automatically preserves classic/NDJSON output for `--plain`, `--json`, `--no-clear`, `--count`, `TERM=dumb`, or non-TTY streams |
| `prana security [--sysroot DIR] [--json]` | Read-only hardware & platform integrity audit: UEFI Secure Boot / PK / KEK / db / dbx / MOR, TPM 2.0 PCR bank & event log, IOMMU / Thunderbolt DMA protection, kernel lockdown / LSMs / microcode / CPU mitigations, ACPI `WSMT`/`DMAR`/`IVRS`/`TPM2`, and rfkill / camera / V4L privacy posture |
| `prana passport [--markdown \| --json] [--trend] [--ledger PATH] [--sysroot DIR]` | Generate a shareable, self-verified, privacy-redacted hardware passport report card (fails closed if redaction self-check ever detects serials/UUIDs/MACs/usernames) |
| `prana gpu clients [--sysroot DIR] [--json]` | List processes holding open file descriptors on discrete GPU DRM or NVIDIA nodes |
| `prana esrt [--sysroot DIR] [--json]` | Inspect UEFI ESRT firmware table entries (`sudo` for full GUID and version attributes) |
| `prana tables [--sysroot DIR] [--json]` | Zero-alloc pure-Blood SMBIOS (Types 0/1/4/17, serials redacted) and ACPI (`FACP`/`BGRT`/`WSMT`/`DMAR`/`IVRS`/`TPM2`) parser |

---

## Time Machine: Traces, Diffs, Timeline, History & Bundles

| Command | Description |
| --- | --- |
| `prana trace record <FILE> [--mode doctor\|status\|explain\|probe-burst\|watch] [--seconds N] [--count N] [--sysroot DIR] [--json]` | Record a privacy-redacted hardware session into a zstd-compressed **PRNT v2** `.prana-trace` archive |
| `prana trace replay <FILE> [--view doctor\|status\|explain\|probe-burst\|tables\|edid\|security] [--sysroot DIR] [--json]` | Deterministically replay a `.prana-trace` archive on an empty virtual filesystem (zero host access) |
| `prana trace inspect <FILE> [--json]` | Inspect PRNT version, capture mode, model, kernel, event counts, and redaction metadata |
| `prana trace audit <FILE> [--json]` | Audit a `.prana-trace` archive for unredacted serials, UUIDs, MACs, usernames, or secrets |
| `prana trace profile-draft <FILE> [--json]` | Generate a hardware quirk profile draft and `90-prana.rules` preview offline from a `.prana-trace` |
| `prana diff <BASE> <CUR> [--json]` | Compare any combination of snapshots, sysroots (`/`), or `.prana-trace` files across BIOS, ESRT, kernel, thermal, dGPU, sleep, PCIe PM, security, audio, and finding deltas |
| `prana history [--days 30] [--ledger PATH] [--json]` | Summarize longitudinal hardware ledger trends (boots, sleep cycles, battery wear, version regressions) |
| `prana timeline list \| record \| regress \| diff-last-good [--dir DIR] [--sysroot DIR] [--json]` | Manage a bounded `.prana-trace` snapshot ring and bisect exact `(last-good, first-bad)` regressions (`--sysroot` applies to `record` and `diff-last-good`) |
| `prana snapshot [--out DIR] [--sysroot DIR] [--json]` | Capture a sanitized `--sysroot`-shaped snapshot + redaction attestation |
| `prana bundle [--out DIR] [--assets-dir DIR] [--config-dir DIR] [--sysroot DIR] [--json]` | Write a complete redacted incident bundle (`status`, `doctor_issues`, `explain`, `snapshot`, `remediation_plan`, `redaction`, `trace.prana-trace`, and opportunistic `daemon_context`) |
| `prana notify [--bundle DIR] [--dry-run] [--json]` | Strict-argv notification dispatcher preferring `omarchy-notification-send` (up to 3 safe actions) with `notify-send --` fallback |
| `prana reboot-verify [--bundle DIR] [--register] [--dry-run] [--sysroot DIR] [--json]` | Save pre-reboot snapshot and generate strictly read-only `post-reboot.md` for `omarchy agent resume` |

---

## Display, Backlight & Native Event Hooks

```sh
prana display status [--json] [--sysroot DIR]
  # Combines zero-alloc EDID/DisplayID 2.0 capabilities, /sys/class/backlight/* percentages,
  # and live compositor modes (Hyprland `hyprctl monitors -j`, KDE `kscreen-doctor -j`,
  # wlroots `wlr-randr --json`, or clean headless fallback)

prana display ac-switch [auto|ac|battery] \
  [--output AUTO|eDP-1] [--ac-hz AUTO|N] [--battery-hz 60] \
  [--vrr-ac 2] [--vrr-battery 0] [--dry-run] [--json] [--sysroot DIR]
  # Pure-Blood refresh-rate & VRR switcher reading $XDG_STATE_HOME/omarchy/monitors/settings
  # read-only (zero jq/awk); auto-selects highest native Hz on AC when --ac-hz auto

prana hook battery-low [PCT|unknown] [--output AUTO|eDP-1] [--bundle-root DIR] [--dry-run] [--json] [--sysroot DIR]
  # Pure-Blood replacement for hooks/battery-low-prana.sh: quiet preset (respecting PPD),
  # 60Hz + VRR 0, redacted prana bundle, and strict-argv desktop notification
```

---

## Guided Setup & Safe Remediation

```sh
prana setup [--apply] [--components LIST] [--shell bash|zsh|fish] [--json] [--sysroot DIR]
  # Dry-run by default: audits daemon-unit, completions, skill, omarchy-hooks, audio-unit,
  # udev-rules, auto-power-rules, and mcp-config (skipping Omarchy/Dolby items when inapplicable).
  # --apply atomically installs ONLY user-owned Tier-1 files (never modifies /usr/share/omarchy/
  # or /etc/udev/rules.d/; prints audited copy-paste Tier-2 root commands instead).

prana fix [--apply-safe] [--id REM_ID[,REM_ID...]] [-y|--yes] [--json] [--sysroot DIR]
  # Reads `prana explain` remediations and groups [Tier 1 safe] vs [Tier 2 human-gated] vs [Observe].
  # --apply-safe executes ONLY `autonomous_safe` Tier-1 remediations via prana.ctl with CAS
  # (--expect-previous) + VerifyGuard rollback, strictly refusing all human_gated items.
```

---

## Hardware Controls (Opt-In Sysfs Writes)

Standard Linux knobs (`platform_profile`, `cpu_epp`, `backlight_brightness`, `charge_control_{start,end}_threshold`, `*:kbd_backlight`, `preset`, `auto-power`) work **without `--force`** on any Linux host. `--force` is required only to override the `LENOVO / 83DN` DMI guard on IdeaPad-specific ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `prana ctl charge-type`.

All mutating `prana ctl` commands share flattened safety flags: `--dry-run` (`-n`), `--expect-previous <VAL>`, `--verify-seconds <N>`, `--force`, `--json` (`-j`), `--sysroot DIR`.

```sh
prana ctl status [--sysroot DIR] [--json]
prana ctl preset <quiet|balanced|performance>
prana ctl auto-power [--ac PRESET] [--battery PRESET]
prana ctl brightness <PCT%|RAW|+N%|-N%>            # Panel backlight (e.g. 60%, 500, +10%, -10%; works without --force)
prana ctl profile <VALUE>                          # ACPI platform_profile
prana ctl epp <VALUE>                              # CPU energy_performance_preference (all CPUs)
prana ctl kbd <LEVEL>                              # Discovered *:kbd_backlight brightness
prana ctl charge-start-threshold <0..=99>          # BAT*/charge_control_start_threshold (< end)
prana ctl charge-end-threshold <1..=100>           # BAT*/charge_control_end_threshold (> start)
prana ctl conservation|camera|fn-lock|usb-charging <on|off>
prana ctl charge-type <Fast|Standard|Long_Life>
prana ctl udev-rules [--sysroot DIR] [--json]      # Dynamic scoped 90-prana.rules (incl. /sys/class/backlight/*)
prana ctl auto-power-rules [--ac balanced] [--battery quiet] [--sysroot DIR] [--json]
```

---

## Universal Linux Audio & Bluetooth Codecs

```sh
prana audio status [--assets-dir DIR] [--config-dir DIR] [--sysroot DIR] [--json]
                                                   # Active tuning mode, backend & Cirrus/TAS2781/SOF status
prana audio list [--assets-dir DIR] [--config-dir DIR] [--sysroot DIR] [--json]
                                                   # List Dolby profiles, user presets ($XDG_DATA_HOME/prana/audio/presets/*.conf), and 'off'
prana audio set <music|dynamic|off|NAME> [--assets-dir DIR] [--config-dir DIR] [--dry-run] [--no-restart] [--json]
                                                   # Restart-free filter-chain switching (or clean 'off' bypass)
prana audio unit                                   # Print restart-free pipewire -c speaker-tuning user unit
prana audio sinks [--json]                         # Live PipeWire sinks/sources, sample rate, quantum, xruns (pure-Blood pw-dump)
prana audio health [--json]                        # Live health check (Dummy Output, xruns/errors, clock, stuck BT HFP)
prana audio bt [status] [--json]                   # Connected BlueZ devices, active/available profiles & codecs
prana audio bt codec <ldac|aptx|aptx-hd|aac|sbc|sbc-xq|lc3|a2dp> [--device ID] [--dry-run] [--json]
```

---

## Composable Hardware Profiles ("Scenes")

User-defined `$XDG_CONFIG_HOME/prana/profiles.json` (strict `deny_unknown_fields: true` JSON schema) composing strictly Tier-1 primitives (`preset`, `display_hz`, `vrr`, `brightness_pct`, `kbd_level`, `audio_mode`, `conservation`, `charge_start_threshold`, `charge_end_threshold`), with built-in defaults (`travel`, `docked`, `studio`, `gaming`):

```sh
prana profile list [--config FILE] [--json]
prana profile show <NAME> [--config FILE] [--json]
prana profile apply <NAME> [--config FILE] [--dry-run] [--ttl-ms MS] [--verify-seconds N] [--socket PATH] [--sysroot DIR] [--json]
  # Direct mode: atomic SysfsWrite.Journal + LIFO rollback across sysfs, brightness & display.
  # Lease mode (--ttl-ms): composite auto-reverting daemon leases for sysfs-only scenes (fails closed on display/audio steps) with atomic LIFO cleanup on error.
```

---

## UEFI Firmware Lifecycle (Lenovo & Zero-`fwupd` LVFS)

> **Caution:** Flashing UEFI/BIOS firmware carries inherent hardware risk on power loss or buggy OEM firmware. `fw stage` and `fw unstage` default to dry-run; verify AC power, battery charge, backups, and release notes before passing `--apply`.

```sh
prana fw check [--sysroot DIR] [--json]            # Lenovo catalog + direct LVFS ESRT matching
prana fw inspect <FILE> [--sysroot DIR] [--json]   # Read-only mmap inspect .exe (7z-SFX), .cab, .fd, or .cap
prana fw download [--component GUID] [--out DIR] [--sysroot DIR] [--json]
                                                   # Download & SHA-256/Jcat-verify Lenovo or LVFS package
prana fw stage <FILE> [--expected-sha256 HEX] [--esp DIR] [--dry-run | --apply] [--sysroot DIR] [--json]
prana fw unstage [--esp DIR] [--dry-run | --apply] [--sysroot DIR] [--json]
```

---

## AI MCP Server, User Daemon & Completions

```sh
# Pure-std stdio MCP server (protocol 2025-06-18; 20 RO tools, 5 subscribable resources,
# 5 prompts; +7 Tier-1 write tools when --allow-write is set)
prana mcp [--allow-write] [--socket PATH] [--sysroot DIR] [--assets-dir DIR] [--config-dir DIR]

# User hardware daemon (mode-0600 Unix socket, fail-closed peer UID checks, WAL leases, policies)
prana daemon [--socket PATH] [--interval-ms 2000] [--ring 120] [--notify-alerts] [--policy-file FILE] [--max-ticks N] [--sysroot DIR] [--json]
prana daemon unit
prana daemon ping | status | shutdown [--socket PATH] [--json]
prana daemon ring [--limit N] [--socket PATH] [--json]
prana daemon events [--filter TYPES] [--count N] [--socket PATH] [--json]
prana daemon lease list [--socket PATH] [--json]
prana daemon lease create <KNOB> <VALUE> [--ttl-ms 30000] [--expect-previous VAL] [--socket PATH] [--json]
prana daemon lease extend <ID> [--ttl-ms 30000] [--socket PATH] [--json]
prana daemon lease revert | commit <ID> [--socket PATH] [--json]
prana daemon policy status | dry-run | history | reload [--socket PATH] [--json]

# Shell completions
prana completions <bash|zsh|fish>
```

---

## Normalized Exit Codes

| Exit Code | Meaning |
| --- | --- |
| `0` | Success (`ok`, `warn`, `needs_root` on read-only probes, `dry_run_ready`, `staged`, `unstaged`, `nothing_staged`) |
| `1` | Diagnostic `fail`, unhealthy audio check, verification rollback, refused explicit fix, blocked firmware gate, or command/I/O error |
| `2` | Invalid CLI argument, flag, value, component, preset, audio mode, unknown remediation ID, or out-of-range level |
| `3` | `needs_root` on a mutating command |
| `4` | Hardware guard rejection (`NotTargetModel`) or optimistic concurrency conflict (`StateConflict` via `--expect-previous`) |
