# prana CLI reference

Start with `prana status` for a fast hardware summary or `prana explain` to diagnose power and thermal issues. If you are chasing a specific symptom, see [Troubleshooting](troubleshooting.md).

[Diagnostics](#diagnostics) · [Live dashboard](#live-dashboard) · [Setup and fixes](#setup-and-fixes) · [Hardware controls](#hardware-controls) · [Profiles](#profiles) · [Displays](#displays) · [Audio](#audio) · [History](#history-and-comparisons) · [Traces](#traces-and-bundles) · [Firmware](#firmware) · [Automation](#automation) · [Exit codes](#exit-codes)

## Conventions and global flags

Uppercase placeholders (`FILE`, `DIR`, `NAME`) mark values you supply. Run `prana --version` to verify your binary, or pass `--help` after any command or subcommand (for example `prana ctl brightness --help`).

- `--color <auto|always|never>`: controls ANSI color output (default `auto`; respects `NO_COLOR`, TTY detection, and `TERM=dumb`, and turns off under `--json`).
- `-j` / `--json`: outputs machine-readable JSON on supported commands. See [JSON output](agent-integration.md#json-output) for schema details.
- `--sysroot DIR`: reads sysfs/procfs data from a saved snapshot directory instead of `/` (default `/`). Useful for offline inspection; it does not block writes or isolate desktop services.

## Diagnostics

All diagnostic commands are read-only and never change hardware settings.

| Command | What it reports |
| --- | --- |
| `prana status` | Model, BIOS, battery draw and health, thermals, fans, power profile, dGPU and active clients, audio, daemon leases, and active issues |
| `prana doctor` | Subsystem checks with stable finding IDs (`-i`/`--only-issues` filters to warnings, failures, and `needs_root`; `--fix` appends a dry-run remediation plan) |
| `prana explain` | Root-cause analysis with evidence, blind spots, and suggested next steps |
| `prana probe-burst` | Short burst sampling (`-s`/`--seconds N`, default `3`, range `1..=10`) with mean/p95 power, dGPU active duty, CPU idle states, interrupts, and wakeups |
| `prana gpu clients` | Processes currently holding open file descriptors on the dedicated GPU |
| `prana security` | Secure Boot, TPM, kernel lockdown/hardening, DMA/device isolation, and hardware privacy switches |
| `prana tables` | Decoded SMBIOS and ACPI hardware/firmware tables |
| `prana esrt` | UEFI ESRT firmware components, current versions, and last update status |
| `prana passport` | Redacted hardware summary (`--markdown` or `--json`; add `--trend` and `--ledger PATH` for history) |

## Live dashboard

Stream live readings without enabling keyboard shortcuts:

```sh
prana watch --plain --count 5 --interval-ms 1000
```

Running bare `prana watch` in an interactive terminal opens a full-screen cockpit (minimum `60x16`, default ring `60`) with five sparklines (`Bat W`, `CPU W`, `Temp`, `Fans`, `dGPU %`) and automatic Omarchy `colors.toml` theme support. **Certain keys apply hardware changes immediately** when controls are writable:

| Key | Effect |
| --- | --- |
| `1`, `2`, `3` | Immediately apply `quiet`, `balanced`, or `performance` power preset |
| `c` | Immediately toggle battery conservation mode on supported writable hardware |
| `a` | Immediately cycle speaker mode (refuses unless a restart-free speaker filter unit is installed) |
| `s` | Save a redacted incident bundle under `$XDG_STATE_HOME/prana/bundles/watch-<timestamp>` |
| `e` / `b` | Toggle the `explain` drawer or run a 3-second `probe-burst` drawer (read-only) |
| `Space` / `Esc` | Pause or resume sampling / dismiss active overlay |
| `q`, `Ctrl+C`, `Ctrl+D` | Quit and restore terminal state |

Options: `--interval-ms N` (default `1000`, range `250..=60000`), `-c`/`--count N` (default `0`, unlimited), `-r`/`--ring N`, `--plain`, `--no-clear`, `-j`/`--json` (NDJSON stream), `--daemon` (includes recent daemon history and active lease countdowns), `--socket PATH`, `--assets-dir DIR`, `--config-dir DIR`. Passing `--plain`, `--json`, `--no-clear`, or `--count N` (`N > 0`) disables interactive hotkeys.

## Setup and fixes

Both `prana setup` and `prana fix` preview by default and do not accept a `--dry-run` flag.

### Optional integrations (`setup` and `completions`)

Preview everything applicable with `prana setup`, or target specific items with `--components LIST` and `--shell <bash|zsh|fish>`. Add `--apply` to install user-owned components. To print a completion script to stdout without installing it, run `prana completions <bash|zsh|fish>`.

| Component | Behavior under `prana setup --apply` |
| --- | --- |
| `completions` | Installs bash, zsh, or fish completion script in user XDG directories |
| `daemon-unit` | Installs `~/.config/systemd/user/prana-daemon.service` ([verify `ExecStart`](agent-integration.md#run-the-daemon) before enabling) |
| `skill` | Symlinks the packaged agent skill into `~/.agents/skills/prana` |
| `omarchy-hooks` | Installs `~/.config/omarchy/hooks/battery-low.d/prana.sh` on Omarchy systems |
| `audio-unit` | Installs `prana-speaker-tuning.service` and its PipeWire config on compatible Dolby/TAS2781 hardware |
| `mcp-config` | Read-only audit: prints an MCP client snippet for you to paste |
| `udev-rules`, `auto-power-rules` | Read-only audit: shows manual administrator steps (never writes under `/etc` or `/usr`) |

### Suggested fixes (`fix`)

Run `prana fix` (or `prana doctor --fix`) to review remediation plans generated from `prana explain`. Filter specific items with `--id REM_ID[,REM_ID]`. Adding `--apply-safe` executes eligible reversible user/control fixes immediately, verifies each step, and attempts rollback on failure. Neither `--apply-safe` nor `-y`/`--yes` authorizes firmware staging or privileged system writes.

## Hardware controls

Run `prana ctl status` first to see available values and [access labels](troubleshooting.md#missing-controls-and-permissions). Every write subcommand below mutates by default; pass `-n`/`--dry-run` to preview first:

```sh
prana ctl preset quiet --dry-run
prana ctl brightness -10% --dry-run
```

| Portable command (any Linux host) | Values and notes |
| --- | --- |
| `prana ctl preset NAME` | `quiet`, `balanced`, or `performance` (sets platform profile and CPU EPP together) |
| `prana ctl auto-power` | Applies AC or battery preset for current power state (defaults: `--ac balanced --battery quiet`) |
| `prana ctl profile VALUE` | Platform power profile listed by `prana ctl status` |
| `prana ctl epp VALUE` | CPU energy performance preference string or `0..=255` across all online CPUs |
| `prana ctl brightness VALUE` | Absolute percent (`60%`), relative step (`+10%`, `-10%`), or raw backlight value |
| `prana ctl kbd LEVEL` | Keyboard backlight level (`0..=max`) |
| `prana ctl charge-start-threshold PCT` | `0..=99` (must be strictly less than end threshold) |
| `prana ctl charge-end-threshold PCT` | `1..=100` (must be strictly greater than start threshold) |

### Lenovo `83DN` guarded controls

These five controls check for `LENOVO / 83DN` before writing and exit `4` on other models unless `--force` is passed. `--force` never adds driver support for a missing control.

| Command | Choices |
| --- | --- |
| `prana ctl conservation STATE` | `on`, `off`, `1`, `0`, `true`, `false` |
| `prana ctl camera STATE` | `on`, `off`, `1`, `0`, `true`, `false` |
| `prana ctl fn-lock STATE` | `on`, `off`, `1`, `0`, `true`, `false` |
| `prana ctl usb-charging STATE` | `on`, `off`, `1`, `0`, `true`, `false` |
| `prana ctl charge-type TYPE` | `Fast`, `Standard`, or `Long_Life` (opt-in; excluded from default `90-prana.rules`) |

### Rule generators and write safety flags

Rule printers never modify `/etc`: `prana ctl udev-rules` prints [udev permission rules](udev-rules.md) for detected controls, and `prana ctl auto-power-rules [--ac balanced] [--battery quiet]` prints a [charger-event rule](udev-rules.md#switch-presets-when-you-plug-in).

All 13 `ctl` write subcommands share: `-n`/`--dry-run` (preview only), `--expect-previous VALUE` (compare-and-swap guard, exits `4` on mismatch), `--verify-seconds N` (`0..=300`, default `0`; polls every 500 ms for power rise, dGPU wake, or knob drift and rolls back on failure, exiting `1`), and `--force`.

## Profiles

Profiles apply several settings together as a single named scene:

```sh
prana profile list
prana profile show travel
prana profile apply travel --dry-run
```

Built-in scenes are `travel` (`quiet`, 60 Hz, VRR 0, 40% brightness, keyboard light 0), `docked` (`balanced`, 120 Hz, VRR 1, 75%, kbd 1, conservation on), `studio` (`balanced`, 120 Hz, VRR 0, 70%, kbd 1, audio `music`), and `gaming` (`performance`, 165 Hz, VRR 2, 90%, kbd 2, audio `dynamic`).

Define custom scenes in `$XDG_CONFIG_HOME/prana/profiles.json` (or pass `--config FILE`; max 256 KiB, max 64 scenes, symlinks and unknown fields rejected):

```json
{
  "version": 1,
  "scenes": [
    { "name": "reading", "preset": "quiet", "brightness_pct": 40, "kbd_level": 0 }
  ]
}
```

Supported scene fields: `preset`, `display_hz` (`24..=500`), `vrr` (`0..=3`), `brightness_pct` (`0..=100`), `kbd_level` (`0..=10`), `audio_mode`, `conservation`, `charge_start_threshold` (`0..=99`), and `charge_end_threshold` (`1..=100`).

`profile apply` rolls back earlier steps if a later step fails. Add `--verify-seconds N` for post-apply monitoring, or `--ttl-ms MS` (`1000..=86400000`, with optional `--socket PATH`) to apply a temporary daemon-leased scene. `--ttl-ms` requires a running daemon and only accepts scenes made purely of sysfs knobs (scenes containing `display_hz`, `vrr`, or `audio_mode` are rejected).

## Displays

```sh
prana display status
prana display ac-switch battery --dry-run
```

- `prana display status`: reads panel EDID/DisplayID info, sysfs backlight, and live Wayland modes on Hyprland, KDE Plasma, and wlroots compositors.
- `prana display ac-switch [MODE]`: adjusts refresh rate and VRR for `auto` (default, follows current power source), `ac`, or `battery`. Defaults: `--output auto`, `--ac-hz auto`, `--battery-hz 60`, `--vrr-ac 2`, `--vrr-battery 0`. Pass `-n`/`--dry-run` to preview. **Live switching requires Hyprland in `v0.3.0`**; other desktops skip cleanly (`applied: false`).
- `prana hook battery-low [PCT]`: runs the [Omarchy low-battery workflow](omarchy-hooks.md) (`PCT` defaults to `unknown`; flags `--output auto`, `--bundle-root DIR`, `-n`/`--dry-run`).

## Audio

| Command | Purpose |
| --- | --- |
| `prana audio health` | Flags missing outputs, PipeWire xruns/dropouts, and Bluetooth `HFP`/`HSP` headset traps |
| `prana audio sinks` | Lists PipeWire sinks, sources, sample rates, and error counters |
| `prana audio bt` | Shows connected Bluetooth audio devices, active profiles, and available codecs |
| `prana audio bt codec CODEC` | Switches codec (`ldac`, `aptx`, `aptx-hd`, `aac`, `sbc`, `sbc-xq`, `lc3`, or `a2dp` for best available); accepts `--device ID` and `-n`/`--dry-run` |
| `prana audio status` / `list` | Inspects speaker tuning backend, restart-free status, and available presets |
| `prana audio set MODE` | Applies `music`, `dynamic`, `off`, or a user preset from `$XDG_DATA_HOME/prana/audio/presets/*.conf` (`-n`/`--dry-run`, `--no-restart`) |
| `prana audio unit` | Prints the `prana-speaker-tuning.service` user unit for restart-free speaker switching |

When `prana-speaker-tuning.service` (or `omarchy-speaker-tuning.service`) is installed, `audio set` restarts only the filter unit; otherwise it restarts PipeWire and WirePlumber unless `--no-restart` is set. `audio status`/`list`/`set` (plus `status`, `watch`, `bundle`, and `mcp`) accept `--assets-dir DIR` and `--config-dir DIR`.

## History and comparisons

| Command | Purpose |
| --- | --- |
| `prana snapshot --out DIR` | Writes a read-only hardware snapshot to a new directory |
| `prana diff BASE CURRENT` | Compares two snapshot directories, `.prana-trace` files, or `/` for the live host |
| `prana history` | Summarizes daemon-recorded history trends (`--days 30`, `--ledger PATH`) |
| `prana timeline record` | Appends a local trace to the timeline (`--dir DIR`) |
| `prana timeline list` | Lists saved timeline traces (`--dir DIR`) |
| `prana timeline regress` | Bisects saved traces to find the first regression (`--dir DIR`) |
| `prana timeline diff-last-good` | Diffs the running host against the last healthy timeline entry (`--dir DIR`) |

## Traces and bundles

Traces are compressed recordings for offline replay; bundles are directories combining reports, a snapshot, a trace, and available daemon context. Review contents before sharing (see [SECURITY.md](../SECURITY.md#sharing-diagnostics)).

| Command | Purpose |
| --- | --- |
| `prana trace record FILE` | Records a trace (`--mode` in `doctor` [default], `status`, `explain`, `probe-burst`, `watch`; `-s`/`--seconds 3`; `-c`/`--count 3`) |
| `prana trace inspect FILE` | Displays recorded model, kernel, format metadata, and event count |
| `prana trace replay FILE` | Replays offline (`--view` in `doctor` [default], `status`, `explain`, `probe-burst`, `tables`, `edid`, `security`) |
| `prana trace audit FILE` | Audits metadata and events for `serial`, `uuid`, `mac`, `username`, and `secret` leaks (exits `0` only if all are zero) |
| `prana trace profile-draft FILE` | Generates a starter quirk profile and preview udev rules from a trace |
| `prana bundle --out DIR` | Captures a redacted diagnostic bundle into `DIR` |
| `prana notify --bundle DIR` | Sends a desktop notification for an existing bundle (`-n`/`--dry-run` previews) |
| `prana reboot-verify --bundle DIR` | Captures `pre-reboot-snapshot/` and writes `post-reboot.md` inside `DIR`; optional `--register` hooks Omarchy resume |

Note: `prana reboot-verify --dry-run` still creates `DIR`, captures `pre-reboot-snapshot/`, and writes `post-reboot.md`. `--dry-run` only suppresses invoking `omarchy agent resume set` when `--register` is passed.

## Firmware

Read the [Firmware Architecture Guide](firmware-architecture.md) before applying updates. `stage` and `unstage` preview by default and also accept `-n`/`--dry-run` (which conflicts with `--apply`).

| Command | Purpose |
| --- | --- |
| `prana fw check` | Selects the matching provider (LVFS, Lenovo catalog, or local-only) and checks for updates |
| `prana fw download` | Downloads and verifies update packages (`--component GUID`, `-o`/`--out DIR`) |
| `prana fw inspect FILE` | Inspects a local `.cab`, capsule, or Lenovo installer without touching the ESP |
| `prana fw stage FILE` | Validates preflight gates (`--esp DIR`, `--expected-sha256 HEX`); `--apply` stages the capsule and arms `OsIndications` |
| `prana fw unstage` | Previews canceling a pending update (`--esp DIR`); `--apply` disarms `OsIndications` and removes staged files |

## Automation

| Command | Purpose |
| --- | --- |
| `prana mcp` | Runs the local JSON-RPC 2.0 MCP server on stdio (20 read-only tools by default; `--allow-write` adds 7 tools; `--socket`, `--assets-dir`, `--config-dir`) |
| `prana daemon` | Runs the user daemon (`--socket`, `--interval-ms 2000`, `-r`/`--ring 120`, `--max-ticks 0`, `--notify-alerts`, `--policy-file`) |
| `prana daemon ping` / `status` / `ring` | Checks daemon liveness, summary, or buffered samples (`--limit 0`, `--socket`) |
| `prana daemon events` | Streams live daemon events (`--filter TYPES`, `-c`/`--count 0`, `-j`/`--json`, `--socket`) |
| `prana daemon policy <subcmd>` | Manages `policies.json`: `status`, `dry-run`, `history`, `reload` |
| `prana daemon lease <subcmd>` | Manages timed leases: `list`, `create KNOB VAL [--ttl-ms 30000] [--expect-previous VAL]`, `extend ID [--ttl-ms 30000]`, `revert ID`, `commit ID` |
| `prana daemon unit` / `shutdown` | Prints `prana-daemon.service` or cleanly stops the daemon and reverts active leases |

See the [Agent & Automation Guide](agent-integration.md) for MCP client configuration, lease lifecycle, and `policies.json` syntax.

## Exit codes

| Code | Meaning |
| --- | --- |
| `0` | Success (reports may still contain warnings, skipped steps, or `needs_root` items) |
| `1` | Runtime, I/O, verification, or health failure (including rollback triggered, blocked firmware gate, or failed trace/passport redaction audit) |
| `2` | Invalid arguments, flags, out-of-range values, bad config, or unknown `fix --id` |
| `3` | Permission denied (`NeedsRoot`) |
| `4` | Safety guard refusal (`NOT_TARGET_MODEL` without `--force`, `STATE_CONFLICT` on `--expect-previous`, or `DMI_MISSING` on firmware lookup) |
