# CLI Reference

Every `prana` command assumes the binary is installed on your `PATH` (for example `~/.local/bin/prana` or `/usr/local/bin/prana`), supports `--json` (`schema_version: 2`, including structured stdout JSON error envelopes), and accepts `--sysroot DIR` where applicable for snapshot/offline testing.

---

## Diagnostics, Telemetry & Causal Analysis (Read-Only)

| Command | Description |
| --- | --- |
| `prana status [--json]` | Single atomic `schema_version: 2` snapshot: power, battery health, thermals, `thermald` clamp, PPD drift, dGPU state, speaker readiness, controls, and active issues |
| `prana doctor [--only-issues] [--json]` | Full hardware health report or compact issue-only view with stable finding IDs |
| `prana explain [--json]` | Hypothesis-driven causal chains, confidence scores, observability gaps, and safety-tiered remediations |
| `prana probe-burst [--seconds N] [--json]` | Active `1..10s` micro-experiment (default `3s`) measuring mean/p95 draw, dGPU active duty %, new vs persistent GPU clients, and package temp delta |
| `prana watch [--interval-ms 1000] [--count N] [--ring N] [--no-clear] [--json]` | Deadline-paced live dashboard (battery/RAPL watts, fans, thermal preset, dGPU `D3cold` deltas, clients) with optional anomaly ring buffer and NDJSON streaming |
| `prana gpu clients [--json]` | List processes holding open file descriptors on discrete GPU DRM or NVIDIA nodes |
| `prana esrt [--json]` | Inspect UEFI ESRT firmware table entries (`sudo` for full GUID and version attributes) |
| `prana tables [--json]` | Zero-alloc pure-Blood SMBIOS (Types 0/1/4/17, serials redacted) and ACPI (`FACP`/`BGRT`) parser |

---

## Incident Bundles, Diffs, Post-Reboot & FlightRecorder

| Command | Description |
| --- | --- |
| `prana snapshot --out DIR [--json]` | Capture a sanitized `--sysroot`-shaped snapshot (omits GPU UUIDs and DMI/battery/EDID serials) + redaction attestation |
| `prana diff <BASE_DIR> <CUR_DIR> [--json]` | Structured delta of issues, BIOS, ESRT, profile, thermals, dGPU, audio, and S0ix between two snapshots or live `/` |
| `prana bundle --out DIR [--json]` | Write a complete redacted incident package (`status`, `doctor_issues`, `explain`, `snapshot`, `remediation_plan`, `redaction`) |
| `prana notify --bundle DIR [--dry-run] [--json]` | Strict-argv `omarchy-notification-send` dispatcher (up to 3 safe actions, zero shell interpolation) |
| `prana reboot-verify --bundle DIR [--register] [--json]` | Save a pre-reboot snapshot and generate a strictly read-only `post-reboot.md` for `omarchy agent resume` |
| `prana trace record <FILE> [--json]` | Record a `doctor` session into a zstd-compressed `.prana-trace` flight-recorder bundle |
| `prana trace replay <FILE> [--json]` | Deterministically replay a `.prana-trace` bundle on an empty filesystem with zero host access |

---

## UEFI Firmware Lifecycle (Dry-Run by Default)

```sh
prana fw check [--json]              # Check Lenovo's official catalog over HTTPS + SHA-256
prana fw inspect <FILE> [--json]     # Read-only mmap inspect .exe (7z-SFX), .cab, .fd, or .cap
prana fw download [--out DIR]        # Download & SHA-256-verify package (default: $XDG_CACHE_HOME/prana/fw)
prana fw stage <FILE>                # Dry-run: verify all 14 hard gates & show capsule plan (default --esp /boot)
sudo prana fw stage <FILE> --apply   # Tier-2 human-gated: write ESP capsule, verify SHA-256 read-back & arm OsIndications
prana fw unstage                     # Dry-run: inspect staged prana-*.cap files and OsIndications state
sudo prana fw unstage --apply        # Tier-2 human-gated: disarm OsIndications & remove prana-*.cap files
```

> [!IMPORTANT]
> `prana` **never** writes SPI flash directly. `fw stage --apply` stages the vendor's unmodified Authenticode-signed image wrapped in a standard `EFI_CAPSULE_HEADER` onto the ESP and arms UEFI `OsIndications` (`0x04`). On reboot, UEFI itself validates the cryptographic signature before flashing — and before reboot, `sudo prana fw unstage --apply` reverts it cleanly.

---

## Hardware Controls (Opt-In Sysfs Writes)

All mutating `prana ctl` commands support:
- `--dry-run` — validate and show the planned change without writing sysfs
- `--expect-previous <VAL>` — optimistic concurrency compare-and-swap (exits `4` on conflict)
- `--verify-seconds <N>` — wait `N` seconds after writing to confirm persistence and auto-rollback on battery-draw regression
- `--force` — override the `LENOVO / 83DN` DMI guard (Tier-2 human-gated)
- `--json` / `--sysroot DIR`

```sh
prana ctl status [--json]                             # Show all knobs, active preset, and write-access status
prana ctl preset <quiet|balanced|performance>         # Set platform_profile + all-CPU EPP atomically (fail-closed)
prana ctl auto-power [--ac PRESET] [--battery PRESET] # Apply AC or battery preset from live power supply state
prana ctl conservation <on|off>                       # Battery conservation mode (also accepts 1|0|true|false)
prana ctl camera <on|off>                             # Camera power killswitch
prana ctl fn-lock <on|off>                            # Fn-Lock toggle
prana ctl usb-charging <on|off>                       # Always-on USB charging
prana ctl profile <VALUE>                             # ACPI platform_profile (validated against live choices)
prana ctl epp <VALUE>                                 # CPU energy_performance_preference (all CPUs; string or 0..=255)
prana ctl kbd <LEVEL>                                 # Keyboard backlight brightness (0..=max_brightness)
prana ctl charge-type <Fast|Standard|Long_Life>       # Battery charge type (opt-in BAT0/charge_types)
prana ctl udev-rules                                  # Print minimal 90-prana-yoga-83dn.rules to stdout
prana ctl auto-power-rules [--ac balanced] [--battery quiet]
                                                      # Print 91-prana-auto-power.rules for AC/battery auto-switching
```

---

## Speaker Tuning (Lenovo Dolby PipeWire Profiles)

```sh
prana audio status [--json]                           # Show active Dolby profile, available modes & 4-amp status
prana audio set <music|dynamic> [--dry-run] [--no-restart] [--json]
                                                      # Switch Dolby speaker filter (restart-free unit supported)
prana audio unit                                      # Print restart-free pipewire -c speaker-tuning systemd user unit
```

---

## AI Agent & Daemon Runtime

```sh
prana mcp [--allow-write]                             # Pure-std stdio JSON-RPC 2.0 MCP server (read-only by default)
prana daemon [--socket PATH] [--interval-ms 2000] [--ring 120] [--max-ticks N]
                                                      # Mode-0600 Unix socket daemon with rolling ring buffer & expiring Tier-1 leases
```

---

## Normalized Exit Codes

| Exit Code | Meaning |
| --- | --- |
| `0` | Success (`ok`, `warn`, `needs_root` on read-only probes, `dry_run_ready`, `staged`, `unstaged`, `nothing_staged`) |
| `1` | Diagnostic `fail`, blocked firmware gate, or command/I/O error |
| `2` | Invalid CLI argument, flag, value, preset, audio mode, or out-of-range level |
| `3` | `needs_root` on a mutating command |
| `4` | Hardware guard rejection (`NotTargetModel`) or optimistic concurrency conflict (`StateConflict` via `--expect-previous`) |
