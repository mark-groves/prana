# Integrate prana with Omarchy

If you run [Omarchy](https://omarchy.org), `prana` plugs cleanly into your desktop without getting in the way. Every integration on this page is completely optional, lives strictly inside your home directory, and never modifies `/usr/share/omarchy/`. Everything else in `prana` works the same on any other Linux desktop.

> [!NOTE]
> `prana setup --apply` enforces hard write boundaries and refuses to touch `/usr/share/omarchy/`, `/etc/udev/rules.d/`, or `/usr/local/bin/`. Removing any Omarchy integration is always a single `rm` inside your home directory.

## Save power on low battery

Instead of scrambling to lower your refresh rate and power profile when your battery runs low, let Omarchy trigger `prana hook battery-low` automatically. Preview what it would do first with a simulated 10% charge report:

```sh
prana hook battery-low 10 --dry-run
```

Omarchy decides when to send the low-battery event; `prana` only reacts to it. On a real event, `prana` runs four steps:

1. Sets `powerprofilesctl` to `power-saver` if active and applies the `quiet` preset to supported hardware controls, leaving your saved Omarchy preference intact.
2. On Hyprland, drops the internal display to 60 Hz and turns VRR off while reading `$XDG_STATE_HOME/omarchy/monitors/settings` read-only to preserve your saved position, scale, and rotation.
3. Captures a redacted diagnostic bundle under `$XDG_STATE_HOME/prana/bundles/battery-low-<timestamp>` (default `~/.local/state/prana/bundles/`).
4. Sends a desktop notification through `omarchy-notification-send` (falling back to `notify-send`).

If any control reports `needs_root` in `prana ctl status`, follow the [udev permissions guide](udev-rules.md) so the hook can apply settings without `sudo`.

### Install or remove the hook

Preview the setup action first to inspect the destination path and confirm Omarchy was detected:

```sh
prana setup --components omarchy-hooks
prana setup --apply --components omarchy-hooks
```

This installs `~/.config/omarchy/hooks/battery-low.d/prana.sh` for your account. Make sure `prana` is on your session `PATH`, or export `PRANA_BIN` with its full path in your desktop environment.

To stop future low-battery runs, delete the drop-in script (any settings already applied remain active until changed):

```sh
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks/battery-low.d/prana.sh"
```

### Customize output or bundle path with the wrapper

The release tarball and repository also ship `hooks/battery-low-prana.sh`, a thin compatibility wrapper around `prana hook battery-low` with no `jq` or `awk` dependencies. It honors three environment variables:

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_BIN` | `prana` | Path or command name of the `prana` binary |
| `PRANA_DISPLAY_OUTPUT` | `auto` | Target monitor name (for example `eDP-1`) |
| `PRANA_BUNDLE_ROOT` | default state dir | Override directory for saved low-battery bundles |

Install it over the generated hook from the extracted release or repository root:

```sh
install -Dm755 hooks/battery-low-prana.sh \
  "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks/battery-low.d/prana.sh"
```

## Switch display refresh rate and VRR

`prana display status` reads panel EDID/DisplayID modes, sysfs backlight state, and active Wayland monitor settings across Hyprland (`hyprctl`), KDE Plasma (`kscreen-doctor`), and wlroots (`wlr-randr`). **In `v0.3.0`, live refresh-rate and VRR switching requires Hyprland.** On KDE Plasma, wlroots, or headless sessions, `ac-switch` succeeds cleanly with `applied: false` and a `skipped_reason`.

Preview a switch before applying it:

```sh
prana display status
prana display ac-switch battery --dry-run
prana display ac-switch ac --dry-run
prana display ac-switch auto --dry-run
```

Drop `--dry-run` to apply the mode once (`auto` checks current AC status once and exits). You can tune flags with `--output`, `--ac-hz` (default `auto`), `--battery-hz` (default `60`), `--vrr-ac` (default `2`), and `--vrr-battery` (default `0`).

If you call display switching from a script or keybinding, the included `hooks/prana-display-ac.sh` wrapper delegates to `prana display ac-switch` with zero `jq` or `awk` dependencies:

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_BIN` | `prana` | Path or command name of the `prana` binary |
| `PRANA_DISPLAY_OUTPUT` | `auto` | Target monitor name |
| `PRANA_AC_HZ` | `auto` | Refresh rate to restore on AC power |
| `PRANA_BATTERY_HZ` | `60` | Refresh rate to select on battery |

To switch power presets automatically whenever you plug or unplug your charger, pair this with [automatic power rules](udev-rules.md#switch-presets-when-you-plug-in).

## Match your Omarchy theme and bar

When you launch the interactive [live dashboard](cli-reference.md#live-dashboard) (`prana watch`), it automatically reads `$XDG_STATE_HOME/omarchy/current/theme/colors.toml` (falling back to `~/.local/state/...`) and maps `accent`, `green` (`color2`), `yellow` (`color3`), `red` (`color1`), and `muted` (`color8`) to 24-bit truecolor ANSI codes, falling back per slot to ANSI-16 if a key is missing. Pass `--color never`, `NO_COLOR=1`, or `TERM=dumb` to disable color, or `prana watch --plain` for a scrolling read-only view without hotkeys.

For live hardware status right in the Omarchy bar, install the optional [omarchy-prana](https://github.com/mark-groves/omarchy-prana) companion widget, which polls `prana status --json` to display temperature, power limits, charging mode, and power profile drift:

```sh
omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
omarchy bar put markgroves.prana --before omarchy.power
```
