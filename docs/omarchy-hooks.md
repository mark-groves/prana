# Omarchy Hooks, Display Helper & Bar Widget Integration

All Omarchy integrations are strictly opt-in, live under user-owned paths
(`~/.config/omarchy/` or `~/.agents/`), and **never modify
`/usr/share/omarchy/`**.

## 1. Low-Battery Drop-In Hook (`hooks/battery-low-prana.sh`)

Invoked automatically by `omarchy-hook battery-low <percentage>` when placed in
`~/.config/omarchy/hooks/battery-low.d/`. It runs with `set -euo pipefail`,
strict argv arrays, and zero unquoted expansions:

1. Applies `power-saver` temporarily via `powerprofilesctl set power-saver`
   (if `powerprofilesctl` is active, without overwriting your saved Omarchy
   battery preference; set `PRANA_BATTERY_HOOK_NO_PPD=1` to skip) and runs
   `prana ctl preset quiet --json`.
2. Drops `eDP-1` to `60Hz` via `hyprctl keyword monitor` while honoring saved
   position, scale, and transform from
   `${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/monitors/settings`.
3. Captures a redacted `prana bundle` under
   `${XDG_STATE_HOME:-$HOME/.local/state}/prana/bundles/battery-low-<UTC-TS>`.
4. Sends a plain-text notification via `omarchy-notification-send`
   (`--body-text`, `-u critical` at `<= 10%`, `-u normal` otherwise).

Install (opt-in):

```sh
install -m 0755 hooks/battery-low-prana.sh ~/.config/omarchy/hooks/battery-low.d/prana.sh
```

Revert:

```sh
rm -f ~/.config/omarchy/hooks/battery-low.d/prana.sh
```

## 2. AC / Battery Display Refresh & VRR Helper (`hooks/prana-display-ac.sh`)

Opt-in helper that switches `eDP-1` between `60Hz` (`misc:vrr 0`) on battery
and `165Hz` (`misc:vrr 2`, fullscreen only) on AC without requiring root. It
reads `${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/monitors/settings`
read-only (never overwriting it or `hypr/monitors.lua`) and skips cleanly if
the target refresh rate is not listed in `availableModes`.

Install into `~/.local/bin/` (opt-in):

```sh
install -Dm755 hooks/prana-display-ac.sh ~/.local/bin/prana-display-ac
```

Preview without changing your display:

```sh
prana-display-ac battery --dry-run
prana-display-ac ac --dry-run
prana-display-ac auto --dry-run
```

Environment overrides:

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_DISPLAY_OUTPUT` | `eDP-1` | Target Hyprland connector name |
| `PRANA_BATTERY_HZ` | `60` | Refresh rate on battery |
| `PRANA_AC_HZ` | `165` | Refresh rate on AC |
| `PRANA_POWER_SUPPLY_DIR` | `/sys/class/power_supply` | Alternate power-supply path for testing |

Revert:

```sh
rm -f ~/.local/bin/prana-display-ac
```

## 3. Blood Toolchain Update Hook (`post-update.d`)

`~/.config/omarchy/hooks/post-update.d/blood-update` runs
`"$BLOOD_BIN" update </dev/null` during `omarchy update`, skipping cleanly if
absent and exiting `0` with a warning on offline/transient failures.

## 4. Minimal udev Rules & Auto-Power Switching

- `prana ctl udev-rules`: prints dynamic, device-scoped `90-prana.rules`
  granting `wheel` `0664` strictly on the managed sysfs attributes discovered
  on the current host (`platform_profile`, CPU EPP, discovered
  `*:kbd_backlight`, `BAT*/charge_control_{start,end}_threshold`, and
  `ideapad_acpi` toggles where present; `charge_types` remains comment-only
  opt-in). See [udev-rules.md](udev-rules.md).
- `prana ctl auto-power-rules --ac balanced --battery quiet`: prints
  `91-prana-auto-power.rules` matching the discovered AC mains adapter(s)
  (requires a root-owned `0755` binary at `/usr/local/bin/prana`).

> [!NOTE]
> On non-Omarchy desktop environments, `prana notify` falls back cleanly from
> `omarchy-notification-send` to standard Linux `notify-send --` with strict argv
> invocation (`--` prevents option injection from title/body, zero shell
> interpolation).

## 5. Companion Bar Widget (`omarchy-prana`)

The `markgroves.prana` widget (`v0.2.0`) fetches state via one atomic
`prana status --json` call (falling back to the legacy 4 probes automatically if
an older `prana` exits `2`), renders package temperature, `thermald` PL1 clamp,
battery `charge_type`, and PPD drift badges, surfaces structured `error.code` /
`error.message` from control stdout JSON, and exposes read-only/refresh
`ShellIpc` methods on target `markgroves.prana`:

```sh
omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
omarchy bar put markgroves.prana --before omarchy.power
```
