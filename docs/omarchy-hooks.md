# Omarchy Hooks, Native Display Engine & Bar Widget Integration

All Omarchy integrations are strictly opt-in, live under user-owned paths
(`~/.config/omarchy/` or `~/.agents/`), and **never modify
`/usr/share/omarchy/`**.

You can audit and install all user-owned Tier-1 units, completions, skill
symlinks, and hooks in one guided step:

```sh
prana setup          # dry-run audit (default)
prana setup --apply  # installs ONLY user-owned Tier-1 files; prints Tier-2 udev commands
```

## 1. Native Low-Battery Hook (`prana hook battery-low` & `hooks/battery-low-prana.sh`)

`prana hook battery-low <PCT>` is the native pure-Blood replacement for the old
bash+`jq`+`awk` low-battery script (zero external JSON/text-parsing
dependencies). `hooks/battery-low-prana.sh` is preserved as a thin compatibility
shim delegating to `exec "${PRANA_BIN:-prana}" hook battery-low ...`:

1. Applies `power-saver` via `powerprofilesctl` when active (without clobbering
   your saved Omarchy preference) and applies `prana ctl preset quiet`.
2. Drops the primary internal panel to `60Hz` + `misc:vrr 0` via
   `prana display ac-switch`, reading
   `${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/monitors/settings` natively in
   Blood (read-only; preserving saved position, scale, and transform).
3. Captures a redacted `prana bundle` under
   `${XDG_STATE_HOME:-$HOME/.local/state}/prana/bundles/battery-low-<UTC-TS>`.
4. Sends a strict-argv desktop notification via `prana notify` (preferring
   `omarchy-notification-send` with safe actions and falling back to
   `notify-send --` on non-Omarchy DEs).

Preview or install:

```sh
prana hook battery-low 10 --dry-run
prana setup --apply --components omarchy-hooks
# Or install the thin shim manually:
install -m 0755 hooks/battery-low-prana.sh ~/.config/omarchy/hooks/battery-low.d/prana.sh
```

Shim environment overrides (forwarded to `prana hook battery-low`):

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_BIN` | `prana` | Path/name of the `prana` binary |
| `PRANA_DISPLAY_OUTPUT` | `auto` | Target output (`auto` selects primary internal `eDP-*`/`LVDS-*` panel) |
| `PRANA_BUNDLE_ROOT` | `$XDG_STATE_HOME/prana/bundles` | Override output directory for the redacted low-battery incident bundle |

Revert:

```sh
rm -f ~/.config/omarchy/hooks/battery-low.d/prana.sh
```

## 2. Native Display Engine (`prana display status|ac-switch` & `hooks/prana-display-ac.sh`)

`prana display status` combines zero-alloc EDID/DisplayID 2.0 capabilities,
`/sys/class/backlight/*` percentages, and live Wayland compositor modes
(Hyprland `hyprctl monitors -j`, KDE Plasma `kscreen-doctor -j`, wlroots
`wlr-randr --json`, or clean headless fallback).

`prana display ac-switch [auto|ac|battery]` switches refresh rate and VRR based
on `prana`'s canonical `detect_mains_online_ro` while reading Omarchy's
`monitors/settings` file natively in Blood (auto-selecting the highest native
refresh rate on AC when `--ac-hz auto`). `hooks/prana-display-ac.sh` is
preserved as a thin compatibility shim calling `exec prana display ac-switch ...`.

Preview without changing your display:

```sh
prana display status
prana display ac-switch battery --dry-run
prana display ac-switch ac --dry-run
prana display ac-switch auto --dry-run
```

Shim environment overrides (all forwarded to `prana display ac-switch`):

| Variable | Default | Purpose |
| --- | --- | --- |
| `PRANA_BIN` | `prana` | Path/name of the `prana` binary |
| `PRANA_DISPLAY_OUTPUT` | `auto` | Target output (`auto` selects primary internal `eDP-*`/`LVDS-*` panel) |
| `PRANA_BATTERY_HZ` | `60` | Refresh rate on battery |
| `PRANA_AC_HZ` | `auto` | Refresh rate on AC (`auto` picks highest native Hz, or explicit integer) |

## 3. Omarchy Palette Auto-Sync in `prana watch` Cockpit

When launched on a TTY, the zero-FFI interactive `prana watch` cockpit
opportunistically reads
`${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/theme/colors.toml`
(`accent`, `green`/`color2`, `yellow`/`color3`, `red`/`color1`,
`muted`/`color8`) for 24-bit ANSI colors, falling back cleanly to ANSI-16 on
non-Omarchy desktops and strictly honoring `NO_COLOR`, `TERM=dumb`, and
`--color never`.

## 4. Minimal udev Rules & Auto-Power Switching

- `prana ctl udev-rules`: generates device-scoped `90-prana.rules` including
  `/sys/class/backlight/<dev>/brightness` alongside `platform_profile`, CPU EPP,
  `*:kbd_backlight`, battery charge thresholds, and `ideapad_acpi` toggles. See
  [udev-rules.md](udev-rules.md).
- `prana ctl auto-power-rules --ac balanced --battery quiet`: generates
  `91-prana-auto-power.rules` matching discovered AC mains adapters (requires a
  root-owned `0755` binary at `/usr/local/bin/prana`).

## 5. Companion Bar Widget (`omarchy-prana`)

The `markgroves.prana` widget fetches state via one atomic `prana status --json`
call and renders package temperature, `thermald` PL1 clamp, battery
`charge_type`, and PPD drift badges:

```sh
omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
omarchy bar put markgroves.prana --before omarchy.power
```
