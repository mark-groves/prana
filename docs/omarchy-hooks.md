# Save power when Omarchy reports a low battery

If you often turn down the refresh rate and switch power modes when the
battery runs low, you can have [Omarchy](https://omarchy.org) do both for
you. Prana works without the hook and on other Linux desktops.

## Preview a low-battery event

```sh
prana hook battery-low 10 --dry-run
```

The `10` simulates a report of 10% charge. Omarchy decides when to send
the event. This command doesn't change the warning threshold.

When the hook runs for real, Prana tries to do the following.

1. Select `power-saver` if `powerprofilesctl` is active and apply the `quiet`
   preset to supported controls. Your saved Omarchy power preference stays intact.
2. On Hyprland, switch the internal panel to 60 Hz and turn off variable
   refresh rate (VRR). Prana reads the saved monitor position, scale and
   rotation without editing Omarchy's monitor settings.
3. Save a diagnostic bundle under
   `$XDG_STATE_HOME/prana/bundles/battery-low-<timestamp>`. The default state
   directory is `~/.local/state`. Review the files before sharing them.
4. Send a desktop notification through `omarchy-notification-send` or `notify-send`.

Check `prana ctl status` if a setting is unavailable. See the
[permissions guide](udev-rules.md) if you see `needs_root`.

## Install or remove the hook

Run the preview and check the destination. If setup skips this component,
read the reason before continuing.

```sh
prana setup --components omarchy-hooks
```

Install just the hook for your account.

```sh
prana setup --apply --components omarchy-hooks
```

Omarchy runs `battery-low.d/prana.sh` on the next low-battery event.
Make sure your desktop session can find `prana` on `PATH`, or set `PRANA_BIN`
to its full path in the session environment.

To stop future runs, remove the hook. Changes already applied stay in effect.

```sh
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks/battery-low.d/prana.sh"
```

### Choose a different panel or bundle directory

The release also includes a wrapper that accepts `PRANA_DISPLAY_OUTPUT`
(default `auto`) and `PRANA_BUNDLE_ROOT`. To use it in place of the generated
hook, run this from the extracted release or repository root. It replaces
the hook at the same path.

```sh
install -Dm755 hooks/battery-low-prana.sh \
  "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/hooks/battery-low.d/prana.sh"
```

## Change the refresh rate once

Use `prana display status` to check your panel and active mode. Prana can
read modes on Hyprland, KDE Plasma and supported wlroots sessions. **Live
switching in v0.3.0 requires Hyprland.** Look for a skipped action in the
report even if the command succeeds.

```sh
prana display status
prana display ac-switch battery --dry-run
prana display ac-switch ac --dry-run
prana display ac-switch auto --dry-run
```

Remove `--dry-run` from the command you want to apply. The `auto` option
checks the charger once. It doesn't watch for future changes. To restore
the highest native refresh rate after plugging in, use `prana display ac-switch ac`
and check `prana display status` again.

The included `hooks/prana-display-ac.sh` wrapper accepts `PRANA_BIN`,
`PRANA_DISPLAY_OUTPUT`, `PRANA_BATTERY_HZ` (default `60`) and `PRANA_AC_HZ`
(default `auto`). To switch **power presets** whenever the charger changes,
see [automatic power rules](udev-rules.md#switch-presets-when-you-plug-in).

## Show readings on the desktop

The interactive `prana watch` dashboard reads colors from
`$XDG_STATE_HOME/omarchy/current/theme/colors.toml` when available. Use
`--color never`, `NO_COLOR` or `TERM=dumb` to disable color. Use
`prana watch --plain` to monitor without the interactive control shortcuts.

The optional [bar plugin](https://github.com/mark-groves/omarchy-prana)
uses `prana status --json` to show temperature, power limits, charging mode
and changes to the power profile. These commands install and enable it.

```sh
omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
omarchy bar put markgroves.prana --before omarchy.power
```
