# CLI Reference

This guide covers every `prana` subcommand, its main flags, and exit codes.

## Global Options

Every command assumes `prana` is on your `PATH` (for example `~/.local/bin/prana` or `/usr/local/bin/prana`) and supports:

- `-j`, `--json`: Output structured JSON (`schema_version: 2`) on stdout, including on errors.
- `--color <auto|always|never>`: Control terminal colors (defaults to `auto`, honoring `NO_COLOR` and `TERM=dumb`).
- `--sysroot DIR`: Read hardware state from a saved snapshot directory instead of the live system (supported on hardware commands).
- `-h`, `--help` and `-V`, `--version`: Show usage or version information.

## Diagnostics and Live Monitoring (Read-Only)

These commands never modify hardware settings.

| Command | What it does |
| --- | --- |
| `prana status` | Quick summary of power, battery health, temperatures, fans, power profile, discrete GPU state, audio, controls, daemon status, and active issues. Accepts `--assets-dir`, `--config-dir`, `--sysroot`, `--json`. |
| `prana doctor` | Full hardware health check with stable issue IDs. Use `--only-issues` (`-i`) to hide passing checks, or `--fix` to print a dry-run remediation plan. |
| `prana explain` | Correlates sensor readings and history into likely root causes (battery drain, throttling, discrete GPU wakeups, audio issues, kernel/BIOS regressions) with suggested fixes. |
| `prana probe-burst` | Runs a short active measurement (`--seconds 1..10`, default `3`) tracking battery and CPU power draw, GPU activity, CPU sleep states, top CPU processes, interrupts, and wakeup sources. |
| `prana watch` | Interactive terminal dashboard with live sparklines and keyboard shortcuts. Falls back to plain text or NDJSON with `--plain`, `--json`, `--no-clear`, `--count N`, or non-TTY output. Also supports `--interval-ms`, `--ring N`, `--daemon`, and `--socket PATH`. |
| `prana security` | Audits Secure Boot keys and revocation lists, TPM 2.0, IOMMU and Thunderbolt DMA protection, kernel lockdown and CPU mitigations, security ACPI tables, and camera/radio switches. |
| `prana passport` | Generates a shareable, privacy-redacted hardware report card (`--markdown` or `--json`, plus optional `--trend` and `--ledger PATH`). Fails if any sensitive identifier is detected. |
| `prana gpu clients` | Lists processes currently holding open handles on a discrete GPU. |
| `prana esrt` | Inspects UEFI firmware table entries (run with `sudo` to see full GUIDs and versions). |
| `prana tables` | Parses SMBIOS hardware info (serial numbers stripped) and ACPI firmware tables (`FACP`, `BGRT`, `WSMT`, `DMAR`, `IVRS`, `TPM2`). |

### Dashboard Shortcuts (`prana watch`)

When running in an interactive terminal, `prana watch` supports these keys:

- `1` / `2` / `3`: Switch power preset (`quiet` / `balanced` / `performance`)
- `c`: Toggle battery conservation mode (on supported Lenovo laptops)
- `a`: Cycle restart-free audio mode
- `e`: Open the `explain` summary overlay
- `b`: Run a 3-second `probe-burst` overlay
- `s`: Save a redacted incident bundle
- `Space`: Pause or resume updates
- `q` or `Ctrl+C`: Quit

## Traces, Diffs, History, and Incident Bundles

Record hardware state for offline debugging, compare changes across reboots, or track battery wear over time.

| Command | What it does |
| --- | --- |
| `prana trace record <FILE>` | Save a redacted, compressed `.prana-trace` archive (`--mode doctor\|status\|explain\|probe-burst\|watch`, `--seconds N`, `--count N`). |
| `prana trace replay <FILE>` | Replay a `.prana-trace` archive offline without touching live hardware (`--view doctor\|status\|explain\|probe-burst\|tables\|edid\|security`). |
| `prana trace inspect <FILE>` | Show trace format version, hardware model, kernel version, event count, and redaction metadata. |
| `prana trace audit <FILE>` | Scan a `.prana-trace` file to confirm zero serial numbers, UUIDs, MAC addresses, usernames, or secrets remain. |
| `prana trace profile-draft <FILE>` | Generate a starter hardware quirk profile and `90-prana.rules` preview from a trace. |
| `prana diff <BASE> <CUR>` | Compare any pair of snapshots, sysroots (`/`), or `.prana-trace` files across BIOS, kernel, thermals, GPU, sleep, security, audio, and issues. |
| `prana history` | Summarize battery wear, boots, sleep cycles, and version regressions from the local ledger (`--days 30`, `--ledger PATH`). |
| `prana timeline <SUB>` | Manage a rolling ring of traces and locate regressions: `list`, `record`, `regress`, or `diff-last-good` (`--dir DIR`, `--sysroot DIR` for `record` and `diff-last-good`). |
| `prana snapshot` | Save a redacted sysroot-shaped snapshot directory (`--out DIR`). |
| `prana bundle` | Save a complete redacted incident bundle including status, issues, explain output, snapshot, trace, and daemon context (`--out DIR`). |
| `prana notify` | Send a desktop notification (`--bundle DIR`, `--dry-run`), preferring `omarchy-notification-send` and falling back to `notify-send`. |
| `prana reboot-verify` | Save a pre-reboot snapshot and generate a read-only post-reboot check file (`--bundle DIR`, `--register`, `--dry-run`). |

## Guided Setup and Safe Fixes

Both commands default to dry-run so you can review every action first.

```sh
# Audit user services, completions, skill symlink, hooks, and udev rules
prana setup [--components LIST] [--shell bash|zsh|fish]

# Install user-owned files only; prints copy-paste commands for root udev rules
prana setup --apply [--components LIST] [--shell bash|zsh|fish]

# Review grouped safe fixes vs. manual fixes from `prana explain`
prana fix [--id REM_ID[,REM_ID...]]

# Apply only safe, reversible fixes (verifies each change and rolls back on failure)
prana fix --apply-safe [--id REM_ID[,REM_ID...]] [-y|--yes]
```

## Hardware Controls (`prana ctl`)

Standard Linux controls (`preset`, `auto-power`, `brightness`, `profile`, `epp`, `kbd`, `charge-start-threshold`, `charge-end-threshold`) work on any Linux laptop without `--force`. Lenovo IdeaPad ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `charge-type` check for a matching Lenovo model unless `--force` is passed.

All write commands share these safety flags:

- `-n`, `--dry-run`: Preview the change without writing anything.
- `--expect-previous <VAL>`: Abort if the current value does not match what you expect.
- `--verify-seconds <N>`: Re-check the setting after `N` seconds and roll back if another daemon overwrote it.
- `--force`: Override the Lenovo model guard on IdeaPad-specific toggles.

```sh
prana ctl status
prana ctl preset <quiet|balanced|performance>
prana ctl auto-power [--ac PRESET] [--battery PRESET]
prana ctl brightness <PCT%|RAW|+N%|-N%>          # e.g. 60%, 500, +10%, -10%
prana ctl profile <VALUE>                        # ACPI platform_profile
prana ctl epp <VALUE>                            # CPU energy_performance_preference (all CPUs)
prana ctl kbd <LEVEL>                            # Keyboard backlight brightness
prana ctl charge-start-threshold <0..=99>        # Must be lower than end threshold
prana ctl charge-end-threshold <1..=100>         # Must be higher than start threshold
prana ctl conservation|camera|fn-lock|usb-charging <on|off>
prana ctl charge-type <Fast|Standard|Long_Life>
prana ctl udev-rules                             # Print scoped 90-prana.rules for this host
prana ctl auto-power-rules [--ac balanced] [--battery quiet]
```

See [udev Rules](udev-rules.md) to allow non-root users in the `wheel` group to run these controls without `sudo`.

## Displays and Low-Battery Hook

```sh
# Show EDID/DisplayID capabilities, backlight level, and live compositor modes
# (supports Hyprland, KDE Plasma, wlroots, and headless systems)
prana display status

# Switch refresh rate and VRR based on AC or battery power
prana display ac-switch [auto|ac|battery] \
  [--output AUTO|eDP-1] [--ac-hz AUTO|N] [--battery-hz 60] \
  [--vrr-ac 2] [--vrr-battery 0] [--dry-run]

# Low-battery automation: quiet preset, 60Hz + VRR off, redacted bundle, notification
prana hook battery-low [PCT|unknown] [--output AUTO|eDP-1] [--bundle-root DIR] [--dry-run]
```

See [Omarchy Integration](omarchy-hooks.md) for hook setup and monitor setting preservation.

## Audio and Bluetooth Codecs

```sh
prana audio status [--assets-dir DIR] [--config-dir DIR]
prana audio list [--assets-dir DIR] [--config-dir DIR]
prana audio set <music|dynamic|off|NAME> [--assets-dir DIR] [--config-dir DIR] [--dry-run] [--no-restart]
prana audio unit                                 # Print restart-free PipeWire speaker-tuning unit
prana audio sinks                                # Live PipeWire sinks, sources, sample rate, xruns
prana audio health                               # Check for Dummy Output, xruns, clock issues, stuck BT HFP
prana audio bt [status]                          # Connected Bluetooth devices, profiles, and codecs
prana audio bt codec <ldac|aptx|aptx-hd|aac|sbc|sbc-xq|lc3|a2dp> [--device ID] [--dry-run]
```

Custom user EQ presets live in `$XDG_DATA_HOME/prana/audio/presets/*.conf`.

## Multi-Setting Profiles (`prana profile`)

Profiles let you switch multiple reversible settings (power preset, display refresh rate, VRR, screen/keyboard brightness, audio mode, battery limits) in one command. Built-in profiles are `travel`, `docked`, `studio`, and `gaming`, and you can customize them in `$XDG_CONFIG_HOME/prana/profiles.json`.

```sh
prana profile list [--config FILE]
prana profile show <NAME> [--config FILE]
prana profile apply <NAME> [--config FILE] [--dry-run] [--ttl-ms MS] [--verify-seconds N] [--socket PATH]
```

If any step fails during `profile apply`, previous steps roll back automatically. Passing `--ttl-ms` creates an auto-reverting daemon lease (supported for sysfs-only profiles; profiles with display or audio steps fail closed rather than partially leasing).

## Firmware Updates (`prana fw`)

> [!WARNING]
> Updating BIOS/UEFI firmware can brick your system if power is lost or the vendor firmware is defective. `fw stage` and `fw unstage` default to dry-run. Check AC power, battery level, backups, and release notes before passing `--apply`.

```sh
prana fw check                                   # Check Lenovo catalog and LVFS against UEFI ESRT
prana fw inspect <FILE>                          # Read-only inspect .exe (7z-SFX), .cab, .fd, or .cap
prana fw download [--component GUID] [--out DIR] # Download and verify SHA-256 / Jcat signature
prana fw stage <FILE> [--expected-sha256 HEX] [--esp DIR] [--dry-run | --apply]
prana fw unstage [--esp DIR] [--dry-run | --apply]
```

See [Firmware Updates](firmware-architecture.md) for how verification and staging work.

## MCP Server, User Daemon, and Shell Completions

```sh
# Local stdio MCP server (20 read-only tools by default; +7 reversible tools with --allow-write)
prana mcp [--allow-write] [--socket PATH] [--assets-dir DIR] [--config-dir DIR]

# User daemon (mode-0600 Unix socket, timed setting leases, policies, event stream)
prana daemon [--socket PATH] [--interval-ms 2000] [--ring 120] [--notify-alerts] [--policy-file FILE] [--max-ticks N]
prana daemon unit
prana daemon ping | status | shutdown [--socket PATH]
prana daemon ring [--limit N] [--socket PATH]
prana daemon events [--filter TYPES] [--count N] [--socket PATH]
prana daemon lease list [--socket PATH]
prana daemon lease create <KNOB> <VALUE> [--ttl-ms 30000] [--expect-previous VAL] [--socket PATH]
prana daemon lease extend <ID> [--ttl-ms 30000] [--socket PATH]
prana daemon lease revert | commit <ID> [--socket PATH]
prana daemon policy status | dry-run | history | reload [--socket PATH]

# Shell completions
prana completions <bash|zsh|fish>
```

See [Agent Integration & MCP](agent-integration.md) for the JSON contract, MCP tools/resources/prompts, and daemon policies.

## Exit Codes

| Code | Meaning |
| --- | --- |
| `0` | Success (including `warn`, read-only `needs_root`, `dry_run_ready`, `staged`, `unstaged`, `nothing_staged`) |
| `1` | Diagnostic failure, unhealthy audio, verification rollback, refused fix, blocked firmware gate, or I/O error |
| `2` | Invalid flag, argument, value, preset, audio mode, unknown fix ID, or out-of-range level |
| `3` | `needs_root` on a write command |
| `4` | Hardware model guard rejection (`NotTargetModel`) or concurrency conflict (`StateConflict` via `--expect-previous`) |
