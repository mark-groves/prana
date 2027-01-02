# Prana command reference

Start with `prana status` for a quick reading or `prana explain` for likely
causes. If you're working through a particular problem, see
[Troubleshooting](troubleshooting.md).

[Diagnostics](#diagnostics) · [Dashboard](#live-dashboard) · [Setup and fixes](#setup-and-fixes) ·
[Controls](#hardware-controls) · [Profiles](#profiles) · [Displays](#displays) ·
[Audio](#audio) · [History](#history-and-comparisons) · [Traces](#traces-and-bundles) ·
[Firmware](#firmware) · [Automation](#automation) · [Exit codes](#exit-codes)

## How to use this reference

The tables show command syntax. Replace uppercase words such as `FILE` and
`NAME` with your own values. The shell examples use real values. Before
changing a setting, check whether the command needs `--dry-run` to preview it.

Run `prana --version` to check your installation. Add `--help` to a command
to list its options. For example, try `prana ctl brightness --help`.

- `--color auto` follows the terminal, `NO_COLOR` and `TERM=dumb`. You can
  override it with `--color always` or `--color never`.
- Add `--json` (`-j`) to a command that supports it, as in `prana status -j`.
  [JSON output](agent-integration.md#json-output) varies by command.
- For diagnostics that accept `--sysroot DIR`, point it at a saved snapshot
  to read that directory instead of the running system. This option alone
  does not prevent writes or isolate desktop services.

## Diagnostics

These commands leave hardware settings alone.

| Command | What to look for |
| --- | --- |
| `prana status` | Battery draw, temperatures, fan speeds, power mode and active issues |
| `prana doctor` | Detailed checks by subsystem, with stable finding IDs |
| `prana doctor --only-issues` | Warnings, failures and checks that need more access. Short form `-i` |
| `prana explain` | Likely causes, evidence, gaps in the readings and suggested next steps |
| `prana probe-burst` | Mean and 95th percentile power draw, GPU activity, CPU idle time and wakeups |
| `prana gpu clients` | Processes with an open connection to the dedicated GPU |
| `prana security` | Secure Boot, TPM, kernel protections, device isolation and privacy switches |
| `prana tables` | Hardware and firmware details from the SMBIOS and ACPI tables |
| `prana esrt` | Firmware components, current versions and update results reported by UEFI |
| `prana passport --markdown` | A hardware summary to review before sharing |

`probe-burst` samples for three seconds by default. Use `--seconds N` (`-s`)
for a window of 1 to 10 seconds. The `p95` reading is the 95th percentile,
so a single spike may be higher.

`passport` also accepts `--json`. Add `--trend` to include history and
`--ledger PATH` to select a different history file.

## Live dashboard

This command shows five readings without enabling keyboard controls.

```sh
prana watch --plain --count 5 --interval-ms 1000
```

Run `prana watch` in an interactive terminal to open the dashboard. **Some
keys change settings immediately** if the controls are available and writable.

| Key | Action |
| --- | --- |
| `1`, `2`, `3` | Switch to quiet, balanced or performance mode |
| `c` | Toggle battery conservation on supported hardware |
| `a` | Cycle speaker presets when restart-free switching is available |
| `e` | Show explanations |
| `b` | Sample activity for three seconds |
| `s` | Save a diagnostic bundle to disk |
| Space | Pause or resume |
| `q` or Ctrl+C | Quit |

`--count N` (`-c`), `--no-clear`, `--plain` and `--json` disable the interactive
controls. JSON mode writes one object per sample. Use `--ring N` (`-r`) to
set the number of samples to keep. With a [running daemon](agent-integration.md#run-the-daemon),
`--daemon` adds recent readings and time remaining on temporary changes.
Use `--socket PATH` for a custom socket.

## Setup and fixes

`prana setup` previews optional files and integrations. `prana fix` lists
suggestions for the problems found by `explain`. Both preview by default.
Neither accepts a separate `--dry-run` flag.

### Choose what to install

Preview a single component first.

```sh
prana setup --components completions --shell bash
```

To install those completions for your account, run
`prana setup --components completions --shell bash --apply`. The other shell
choices are `zsh` and `fish`. To print a script without installing it, use
`prana completions bash`, substituting your shell.

`--components` takes a comma-separated list. Without it, `setup --apply`
installs or refreshes all applicable user components.

| Component | Purpose |
| --- | --- |
| `completions` | Shell completion script |
| `daemon-unit` | User service file. [Check its executable path](agent-integration.md#run-the-daemon) before starting it |
| `skill` | Link to the installed agent instructions |
| `omarchy-hooks` | [Low-battery hook](omarchy-hooks.md) on Omarchy |
| `audio-unit` | Separate service for compatible speaker tuning |
| `mcp-config` | Show a client configuration to copy |
| `udev-rules`, `auto-power-rules` | Show manual [administrator steps](udev-rules.md) |

Setup leaves system rules and MCP client configuration for you to install.

### Review a suggested fix

```sh
prana doctor --fix
prana fix
```

The first command adds a plan to the human-readable report. The second shows
the plan alone. To narrow it down, pass `--id` with one or more comma-separated
IDs from your plan. For example, if you see `REM_PRESET_QUIET_ON_BATTERY`,
preview it with `prana fix --id REM_PRESET_QUIET_ON_BATTERY`.

**Adding `--apply-safe` runs eligible changes immediately.** Without `--id`,
it considers every eligible change. It checks each change separately and can
try to undo one that fails verification. Read the results for each item.
Neither `--apply-safe` nor `--yes` (`-y`) authorizes firmware or system changes.

## Hardware controls

Run `prana ctl status` first. Check the choices listed for your machine and
the [access labels](troubleshooting.md#missing-controls-and-permissions).
Controls depend on the drivers, firmware and permissions on this system.

A **preset** changes the platform power mode and the CPU's energy preference
together. A **profile** in `prana profile` can also adjust the display,
keyboard, audio and charging. The lower-level `prana ctl profile` sets only
the platform mode.

```sh
prana ctl preset quiet --dry-run
prana ctl brightness -10% --dry-run
```

| Command | Value |
| --- | --- |
| `prana ctl preset NAME` | `quiet`, `balanced` or `performance` |
| `prana ctl auto-power` | Pick a preset now. Defaults to `--ac balanced --battery quiet` |
| `prana ctl profile VALUE` | One of the platform's listed power modes |
| `prana ctl epp VALUE` | CPU energy preference for all applicable processors |
| `prana ctl brightness VALUE` | Percentage (`60%`), relative change (`+10%` or `-10%`), or raw level |
| `prana ctl kbd LEVEL` | Keyboard backlight level up to the reported maximum |
| `prana ctl charge-start-threshold PCT` | 0 to 99, below the stop threshold |
| `prana ctl charge-end-threshold PCT` | 1 to 100, above the start threshold |

For a worked example, see [Set a charge limit](troubleshooting.md#stop-charging-at-80).
Two commands print rules for an administrator to review. Neither installs them.

- `prana ctl udev-rules` prints [permissions for detected controls](udev-rules.md).
- `prana ctl auto-power-rules --ac balanced --battery quiet` prints a rule to
  [switch presets on charger events](udev-rules.md#switch-presets-when-you-plug-in).

### Lenovo controls

Prana checks for Lenovo model `83DN` before these writes. The `--force` flag
bypasses that check. It cannot add support for an absent control.

| Command | Choices |
| --- | --- |
| `prana ctl conservation STATE` | `on` or `off` |
| `prana ctl camera STATE` | `on` or `off` |
| `prana ctl fn-lock STATE` | `on` or `off` |
| `prana ctl usb-charging STATE` | `on` or `off` |
| `prana ctl charge-type TYPE` | `Fast`, `Standard` or `Long_Life` if listed |

### Check a change

Save the current value before making a change. Prana reads back the result
of a write. You can also ask it to watch for a later change.

- `--dry-run` (`-n`) checks the proposed value without writing it.
- `--expect-previous VALUE` stops if the setting has changed since you read it.
  Read the current value again before deciding whether to retry.
- `--verify-seconds N` watches for problems such as a power increase or
  another service overriding the change. By default the extra monitoring
  window is off. Set it to 1 to 300 seconds to request verification.

If verification fails, check whether Prana restored the previous value.
If rollback was incomplete, run `prana ctl status` and compare it with your
original readings before making another change.

## Profiles

```sh
prana profile list
prana profile show travel
prana profile apply travel --dry-run
```

The built-in profiles are `travel`, `docked`, `studio` and `gaming`. The travel
profile requests quiet mode, 60 Hz, variable refresh off, 40% brightness and
the keyboard light off. A laptop without a keyboard light may reject that
step. You can still preview the quiet preset on its own.

To define a smaller profile, save this example as `desk.json` in the current
directory. If your laptop lacks a display backlight, omit `brightness_pct`.

```json
{
  "version": 1,
  "scenes": [
    { "name": "reading", "preset": "quiet", "brightness_pct": 40 }
  ]
}
```

```sh
prana profile show reading --config desk.json
prana profile apply reading --config desk.json --dry-run
```

All three profile commands accept `--config FILE`. The default file is
`$XDG_CONFIG_HOME/prana/profiles.json`, usually `~/.config/prana/profiles.json`.
Other settings are `display_hz`, `vrr`, `kbd_level`, `audio_mode`,
`conservation`, `charge_start_threshold` and `charge_end_threshold`.

Omitting `--dry-run` applies the profile. Prana tries to undo earlier steps if
a later step fails. Check the rollback result. Add `--verify-seconds N` for a
post-change check. To request a temporary change, use `--ttl-ms MS` with a
running daemon. Only profiles made up of Linux sysfs controls can use this
option. Profiles with audio or display mode changes are rejected. Use
`--socket PATH` to select a daemon.

## Displays

```sh
prana display status
prana display ac-switch battery --dry-run
```

`status` reads monitor capabilities and brightness. It can also read live
modes from Hyprland, KDE Plasma and supported wlroots sessions. **Switching
requires Hyprland.** Check `Skipped` if the command succeeds without a change.

`prana display ac-switch` uses the current power source once. Pass `ac` or
`battery` to choose explicitly. Its defaults are `--output auto`, `--ac-hz auto`,
`--battery-hz 60`, `--vrr-ac 2` and `--vrr-battery 0`. VRR means variable
refresh rate. [Omarchy hooks](omarchy-hooks.md) can run the switch for you.

`prana hook battery-low 10 --dry-run` previews a low-battery event. The
percentage can also be `unknown`. Use `--output NAME` for a specific panel
and `--bundle-root DIR` for the parent directory of saved diagnostics.

## Audio

| Command | Purpose |
| --- | --- |
| `prana audio health` | Check for a missing output, audio underruns and headset mode |
| `prana audio sinks` | List PipeWire inputs, outputs, sample rates and error counters |
| `prana audio bt` | Show connected Bluetooth audio devices, profiles and codecs |
| `prana audio status` | Inspect speaker tuning and see whether switching requires a restart |
| `prana audio list` | List presets available on this machine |
| `prana audio unit` | Print the user service for a separate speaker filter |

Preview a speaker change with `prana audio set off --dry-run`. Replace `off`
with a preset from `audio list`, such as `music` or `dynamic`. Applying a preset
can restart PipeWire and WirePlumber and interrupt a call. `--no-restart`
updates the configuration without restarting services.

User presets live in `$XDG_DATA_HOME/prana/audio/presets/*.conf`, usually under
`~/.local/share`. The `status`, `list` and `set` audio commands accept
`--assets-dir DIR` and `--config-dir DIR`. The main `status`, `watch`, `bundle`
and `mcp` commands also accept these paths.

For [muffled Bluetooth audio](troubleshooting.md#bluetooth-audio), preview
`prana audio bt codec a2dp --dry-run`. Use `--device ID` to select a headset.
Otherwise Prana uses the first device. Other choices are `ldac`, `aptx`,
`aptx-hd`, `aac`, `sbc`, `sbc-xq` and `lc3`, depending on the device.

## History and comparisons

| Command | Purpose |
| --- | --- |
| `prana snapshot --out DIR` | Save a directory of readings for later comparison |
| `prana diff BASE CURRENT` | Compare snapshots, traces or the running system (`/`) |
| `prana history` | Summarize the last 30 days of records from the daemon |
| `prana timeline record` | Save a trace in the local timeline |
| `prana timeline list` | List saved traces |
| `prana timeline regress` | Look for the transition from a good reading to a bad one |
| `prana timeline diff-last-good` | Compare the current machine with the last good entry |

The `snapshot` command requires `--out DIR`. Use `--days N` and `--ledger PATH`
with `history`. An empty report is expected until the daemon has collected
data. Timeline commands take `--dir DIR`. The `record` and `diff-last-good`
commands also accept `--sysroot DIR`.

## Traces and bundles

A trace is a compressed recording that Prana can replay offline. A bundle
is a directory containing reports, a snapshot, a trace and any available
daemon context. Both write local files. [Check the contents before sharing](../SECURITY.md#sharing-diagnostics).

| Command | Purpose |
| --- | --- |
| `prana trace record FILE` | Record a diagnostic session |
| `prana trace inspect FILE` | Show the model, kernel, file format and event count |
| `prana trace replay FILE` | Rerun checks on the recorded data |
| `prana trace audit FILE` | Scan for identifiers and possible secrets |
| `prana trace profile-draft FILE` | Suggest device-specific handling and preview permission rules |
| `prana bundle --out DIR` | Create a diagnostic bundle |
| `prana notify --bundle DIR` | Send a desktop notification about a bundle. Add `--dry-run` to preview |
| `prana reboot-verify --bundle DIR` | Save a baseline and instructions for [after a reboot](firmware-architecture.md#save-a-baseline) |

The `bundle` command requires `--out DIR`. Both `notify` and `reboot-verify`
require `--bundle DIR`. Point `notify` at an existing bundle. Choose a new
directory for each recording.

For `trace record`, choose `--mode doctor`, `status`, `explain`, `probe-burst`
or `watch`. Use `--seconds N` for a burst or `--count N` for watch samples.
For `trace replay`, choose `--view doctor`, `status`, `explain`, `probe-burst`,
`tables`, `edid` or `security`. A view can only use data in the recording.

## Firmware

Read the [firmware guide](firmware-architecture.md) before staging anything.

| Command | Effect |
| --- | --- |
| `prana fw check` | Check the provider selected for this system |
| `prana fw download` | Fetch and verify a package. Use `--component GUID` or `--out DIR` as needed |
| `prana fw inspect FILE` | Inspect a local installer, cabinet or capsule |
| `prana fw stage FILE` | Preview staging. Use `--expected-sha256 HEX` to check the input digest |
| `prana fw unstage` | Preview cancellation of a pending update |

Both staging commands accept `--esp DIR` to select the EFI System Partition.
They preview by default. **`--apply` changes the pending update.**

## Automation

`prana mcp` starts a local read-only server. `prana daemon` runs the optional
service in the current terminal. See [scripts, MCP and the daemon](agent-integration.md)
for configuration, temporary changes, policies and service commands.

## Exit codes

| Code | Meaning |
| --- | --- |
| `0` | Completed. A report can still contain warnings, skipped steps or restricted readings |
| `1` | Failed check or operation, including a blocked update or failed verification |
| `2` | Invalid arguments, values or requested fix ID |
| `3` | A write requires elevated permissions |
| `4` | Model check failed or the previous value no longer matches |
