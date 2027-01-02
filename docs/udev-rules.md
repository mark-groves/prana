# Change hardware settings without sudo

Typing `sudo` every time you toggle battery conservation mode, switch power profiles, or adjust screen brightness gets old fast. A small udev rule lets your regular user change supported Linux hardware controls directly, so `prana ctl`, `prana profile`, `prana watch` hotkeys, and desktop hooks all work smoothly without password prompts.

## Check what your user can already change

Start by checking which controls Linux exposes on your machine and which groups your account belongs to:

```sh
prana ctl status
id -nG
```

Look at the `Access` column for each control:

| Status | What to do |
| --- | --- |
| `writable` | Ready to use; try a preview in the [hardware controls guide](cli-reference.md#hardware-controls) |
| `needs_root` | Your kernel exposes the control, and the udev rule below can grant user access |
| `missing` | Your kernel or driver does not expose this knob; see [missing controls](troubleshooting.md#missing-controls-and-permissions) |

Permissions cannot create a control that your kernel driver does not expose.

## Grant access to the wheel group

The generated udev rules set group `wheel` and mode `0664` on the supported sysfs knobs detected on your hardware.

> [!CAUTION]
> Every member of `wheel` gets write access to the listed hardware controls, and on many Linux distributions `wheel` also grants `sudo` administrative privileges. If `wheel` is not in your `id -nG` output, check your distribution's group policy first, and never add an unprivileged account to `wheel` just to change display brightness.

Generate the rules into a clean working directory and inspect every line before installing them:

```sh
prana ctl udev-rules > 90-prana.rules
cat 90-prana.rules
```

The exact rules depend on your laptop or desktop drivers. Across supported systems, `prana` only targets these safe sysfs attributes:

| Control | Sysfs files granted `wheel` (`0664`) |
| --- | --- |
| Power mode | `platform_profile` |
| CPU energy preference | `energy_performance_preference` per online CPU |
| Display and keyboard backlight | `brightness` on detected backlight and `*:kbd_backlight` devices |
| Battery charge thresholds | `charge_control_start_threshold`, `charge_control_end_threshold` |
| Lenovo IdeaPad and Yoga switches | `conservation_mode`, `camera_power`, `fn_lock`, `usb_charging` |

Everything high-risk stays untouched. `prana` explicitly excludes fan overrides, LED triggers, PCI power management, UEFI variables, and boot files. Battery `charge_types` (`Fast`/`Standard`/`Long_Life`) appears only as a commented-out example so you never open it up by accident.

Once the generated rules look right, install them and reload udev. `prana setup --apply` never writes to `/etc/udev/rules.d/`, so this administrative step is always explicit:

```sh
sudo install -m 0644 -o root -g root 90-prana.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules
```

Reboot to apply the permissions across all devices, or trigger a specific subsystem immediately (for example, display backlight) and verify as your regular user:

```sh
sudo udevadm trigger --action=change --subsystem-match=backlight
sudo udevadm settle
prana ctl status
```

The updated controls should now report `writable`. If a control still says `needs_root`, double-check your `wheel` membership and verify the sysfs device path matches the installed rule.

## Switch presets when you plug in

If you want your laptop to switch automatically between `balanced` on AC power and `quiet` on battery, `prana` can generate a separate udev rule for charger events. You can use it with or without `90-prana.rules`. If another power manager already switches profiles on AC change, let only one tool own that job.

> [!WARNING]
> Because udev runs this rule as `root`, the rule invokes `/usr/local/bin/prana`. That path must be a verified, root-owned `0755` binary, never a user-writable file and never a symlink pointing into `$HOME`. See [SECURITY.md](../SECURITY.md) for the full privilege model.

Generate and review the auto-power rule:

```sh
prana ctl auto-power-rules --ac balanced --battery quiet > 91-prana-auto-power.rules
cat 91-prana-auto-power.rules
```

Install a verified release binary to `/usr/local/bin/prana` (remember to update this copy whenever you upgrade `prana`), then install the rule and reload udev:

```sh
sudo install -Dm755 -o root -g root ./prana /usr/local/bin/prana
sudo install -m 0644 -o root -g root 91-prana-auto-power.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules
```

Unplug and reconnect AC power, running `prana ctl status` after each change to confirm the power preset updates automatically.

## Remove the rules

To revert everything cleanly, remove only the rule files you installed (the third filename covers legacy Yoga 83DN setups) and reload udev:

```sh
sudo rm -f /etc/udev/rules.d/90-prana.rules \
  /etc/udev/rules.d/91-prana-auto-power.rules \
  /etc/udev/rules.d/90-prana-yoga-83dn.rules
sudo udevadm control --reload-rules
```

Reboot to restore default root-only ownership on live sysfs files. Removing `91-prana-auto-power.rules` stops automatic switching on future charger events; use `prana ctl preset` if you want to pick a [power preset](cli-reference.md#hardware-controls) right away.
