# Change hardware settings without sudo

If you want to change a charge limit or power mode as a regular user, check
whether Linux exposes that control and which groups you belong to.

```sh
prana ctl status
id -nG
```

Look for the setting under `Access`.

| Result | What to do |
| --- | --- |
| `writable` | Try a [preview](cli-reference.md#hardware-controls). You already have access. |
| `needs_root` | The control exists. The rules below can grant access to some controls. |
| `missing` or no entry | Check the [driver and model](troubleshooting.md#missing-controls-and-permissions). Permissions cannot add a missing control. |

## Give the wheel group access

The generated rules let **every member of `wheel`** write to the listed
controls. On many systems this group also grants administrative privileges.
If `wheel` is missing from the output of `id -nG`, check your distribution's
group policy before proceeding. Avoid granting someone administrative
access just to change the backlight.

Run these commands in an empty directory. Read the file before installing
it. Each active rule should refer to a device you recognize on this machine.

```sh
prana ctl udev-rules > 90-prana.rules
cat 90-prana.rules
```

The rules set the group to `wheel` and permissions to `0664` on selected
files under `/sys`. Which files appear depends on your hardware.

| Control | Files to look for |
| --- | --- |
| Power mode | `platform_profile` |
| CPU energy preference | `energy_performance_preference` on each CPU |
| Screen or keyboard backlight | `brightness` on the matching device |
| Battery charge limits | `charge_control_start_threshold` and `charge_control_end_threshold` |
| Lenovo IdeaPad and Yoga switches | `conservation_mode`, `camera_power`, `fn_lock` and `usb_charging` |

The rules leave fan control, LED triggers, PCI power management, UEFI
variables and boot files alone. A commented example for `charge_types`
doesn't change its permissions.

If the rules match what you want, install the file. This replaces any
existing copy with the same name. `prana setup --apply` leaves this step to you.

```sh
sudo install -m 0644 -o root -g root 90-prana.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules
```

Reboot to apply the rules to existing devices. You can also test one subsystem
without rebooting. For example, these commands trigger a change for the
screen backlight and wait for udev to finish.

```sh
sudo udevadm trigger --action=change --subsystem-match=backlight
sudo udevadm settle
prana ctl status
```

Check that the setting now says `writable` when you run `prana ctl status`
as your regular user. If it still says `needs_root`, compare the device path
with the installed rule and check your group membership again.

## Switch presets when you plug in

This separate rule selects `balanced` on AC power and `quiet` on battery.
You can use it independently of the access rules above. If another power
manager already switches modes, choose one to handle charger events.

**udev runs this command as root.** It needs a trusted, root-owned executable
at `/usr/local/bin/prana`. Never point it at a user-writable file or a symlink
into your home directory.

Generate the rule and check the executable path and presets.

```sh
prana ctl auto-power-rules --ac balanced --battery quiet > 91-prana-auto-power.rules
cat 91-prana-auto-power.rules
```

If you need to install the executable, run this from a verified, extracted
release. It replaces the copy at `/usr/local/bin/prana`. Keep that copy up to
date when you upgrade.

```sh
sudo install -Dm755 -o root -g root ./prana /usr/local/bin/prana
```

Return to the directory containing the rule and install it.

```sh
sudo install -m 0644 -o root -g root 91-prana-auto-power.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules
```

Unplug and reconnect the charger. Run `prana ctl status` after each change
to check the current power settings.

## Remove the rules

Remove only the files you installed. The last name is from older Yoga setups.

```sh
sudo rm -f /etc/udev/rules.d/90-prana.rules \
  /etc/udev/rules.d/91-prana-auto-power.rules \
  /etc/udev/rules.d/90-prana-yoga-83dn.rules
sudo udevadm control --reload-rules
```

Reboot to restore the default permissions on live devices. Removing the
automatic rule stops future switches. You may still need to select your
preferred [power preset](cli-reference.md#hardware-controls).
