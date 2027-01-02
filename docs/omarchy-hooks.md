# Omarchy Integration

All [Omarchy](https://omarchy.org) integrations are optional, live strictly in your home directory (`~/.config/omarchy/` or `~/.agents/`), and never modify `/usr/share/omarchy/`. On GNOME, KDE, wlroots, or headless Linux systems, Omarchy-specific steps are skipped automatically.

To preview and install all user-owned components at once:

```sh
prana setup          # preview what applies to your machine
prana setup --apply  # install user-owned files only
```

## Low-Battery Hook

`prana hook battery-low <PCT>` handles low-battery power saving directly inside `prana` without shell scripts, `jq`, or `awk`. When triggered, it:

1. Applies `power-saver` via `powerprofilesctl` if active (without overwriting your saved Omarchy preference) and runs `prana ctl preset quiet`.
2. Drops the built-in display to 60Hz with VRR disabled via `prana display ac-switch`, preserving your saved monitor position, scale, and rotation from `$XDG_STATE_HOME/omarchy/monitors/settings` (read-only).
3. Saves a redacted incident bundle under `$XDG_STATE_HOME/prana/bundles/battery-low-<timestamp>`.
4. Sends a desktop notification using `omarchy-notification-send` (or `notify-send` on non-Omarchy desktops).

Test or install the hook:

```sh
prana hook battery-low 10 --dry-run
prana setup --apply --components omarchy-hooks
```

`hooks/battery-low-prana.sh` is kept as a thin wrapper around `prana hook battery-low` if you prefer installing it manually:

```sh
install -m 0755 hooks/battery-low-prana.sh ~/.config/omarchy/hooks/battery-low.d/prana.sh
```

Environment overrides for the wrapper script:

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_BIN` | `prana` | Path or name of the `prana` binary |
| `PRANA_DISPLAY_OUTPUT` | `auto` | Target display (`auto` picks the internal laptop panel) |
| `PRANA_BUNDLE_ROOT` | `$XDG_STATE_HOME/prana/bundles` | Directory for the saved low-battery bundle |

To remove the hook:

```sh
rm -f ~/.config/omarchy/hooks/battery-low.d/prana.sh
```

## Display Refresh Rate and VRR Switching

`prana display status` combines panel capabilities (EDID/DisplayID), backlight level, and live compositor state (Hyprland, KDE Plasma, wlroots, or headless fallback).

`prana display ac-switch [auto|ac|battery]` adjusts refresh rate and VRR based on whether your charger is plugged in, while reading Omarchy's monitor settings file read-only. When `--ac-hz auto` is used, it selects your panel's highest native refresh rate on AC power.

Preview without changing your display:

```sh
prana display status
prana display ac-switch battery --dry-run
prana display ac-switch ac --dry-run
prana display ac-switch auto --dry-run
```

`hooks/prana-display-ac.sh` is a thin wrapper forwarding these environment variables to `prana display ac-switch`:

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_BIN` | `prana` | Path or name of the `prana` binary |
| `PRANA_DISPLAY_OUTPUT` | `auto` | Target display (`auto` picks the internal laptop panel) |
| `PRANA_BATTERY_HZ` | `60` | Refresh rate on battery |
| `PRANA_AC_HZ` | `auto` | Refresh rate on AC (`auto` picks highest native Hz, or pass a number) |

## Theme Colors in `prana watch`

When you run `prana watch` in an interactive terminal, it automatically reads `$XDG_STATE_HOME/omarchy/current/theme/colors.toml` to match your current Omarchy theme. On other desktops it falls back to standard terminal colors, and it always respects `NO_COLOR`, `TERM=dumb`, and `--color never`.

## Auto-Power Rules

- `prana ctl udev-rules` generates device-scoped `90-prana.rules` for passwordless hardware controls.
- `prana ctl auto-power-rules --ac balanced --battery quiet` generates `91-prana-auto-power.rules` to switch power presets automatically when you plug or unplug AC power (requires a root-owned binary at `/usr/local/bin/prana`).

See [udev Rules](udev-rules.md) for install and removal steps.

## Companion Bar Widget

The `omarchy-prana` bar plugin reads `prana status --json` and displays package temperature, `thermald` power limits, battery charge mode, and power-profile drift badges:

```sh
omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
omarchy bar put markgroves.prana --before omarchy.power
```

## Related Docs

- [CLI Reference](cli-reference.md) for full `display`, `hook`, and `setup` options
- [Agent Integration & MCP](agent-integration.md) for installing the Omarchy agent skill
