# Minimal udev Rules for `prana ctl` (Yoga Pro 9 16IMH9 / `83DN`)

By default on Arch Linux, the sysfs control knobs managed by `prana` are owned by `root:root` with mode `0644`. Running `prana ctl` writes as a regular user returns `needs root` rather than failing silently.

To allow members of the `wheel` group to toggle those knobs without `sudo`, `prana` emits a minimal udev rule file named `90-prana-yoga-83dn.rules` via `prana.ctl.udev_rules_text()`.

## Privilege Boundary

Only these exact sysfs attributes are granted group `wheel` and mode `0664`:

| Control | Sysfs Path |
| --- | --- |
| Battery conservation mode | `/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/conservation_mode` |
| Camera power | `/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/camera_power` |
| Fn-Lock | `/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/fn_lock` |
| Always-on USB charging | `/sys/bus/platform/drivers/ideapad_acpi/VPC2004:00/usb_charging` |
| ACPI platform profile | `/sys/firmware/acpi/platform_profile` |
| Keyboard backlight | `/sys/class/leds/platform::kbd_backlight/brightness` |
| CPU EPP (all `cpu[0-9]*`) | `/sys/devices/system/cpu/cpu[0-9]*/cpufreq/energy_performance_preference` |

Explicitly excluded:
- `VPC2004:00/fan_mode`, `driver_override`, `uevent`, and `power/*`
- `platform::kbd_backlight/trigger` and all other LED devices
- PCI runtime PM files (`/sys/bus/pci/devices/*/power/control`)
- UEFI variables (`/sys/firmware/efi/efivars/*`) and `/boot/EFI/UpdateCapsule/`

Because udev's `GROUP=` and `MODE=` keys only apply to `/dev` device nodes (not sysfs attribute files), the rules use `RUN+="/usr/bin/chgrp wheel ..."` and `RUN+="/usr/bin/chmod 0664 ..."` guarded by exact `SUBSYSTEM`, `KERNEL`, `DRIVER`/`ATTR{name}`, and `TEST==` checks.

## Manual Install

Preview the exact rules before installing:

```sh
prana ctl udev-rules
```

Write the rules file and reload udev:

```sh
prana ctl udev-rules | sudo tee /etc/udev/rules.d/90-prana-yoga-83dn.rules >/dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --action=change --subsystem-match=platform --sysname-match=VPC2004:00
sudo udevadm trigger --action=change --subsystem-match=platform-profile
sudo udevadm trigger --action=change --subsystem-match=leds --sysname-match='platform::kbd_backlight'
sudo udevadm trigger --action=change --subsystem-match=cpu
```

Verify access (each listed knob under `Access:` should report `writable`):

```sh
prana ctl status
```

## Optional: Automatic AC / Battery Power Preset Switching

To automatically switch power presets (`platform_profile` + CPU `epp`) whenever the AC adapter (`ADP0`) is plugged or unplugged, install `prana` as a **root-owned `0755` binary** at `/usr/local/bin/prana` (never a symlink to a user-writable path, since udev `RUN+=` executes as root) and install `91-prana-auto-power.rules`:

```sh
blood build --opt z -o prana
sudo install -Dm755 -o root -g root prana /usr/local/bin/prana
prana ctl auto-power-rules --ac balanced --battery quiet \
  | sudo tee /etc/udev/rules.d/91-prana-auto-power.rules >/dev/null
sudo udevadm control --reload-rules
```

## Remove / Revert

```sh
sudo rm -f /etc/udev/rules.d/90-prana-yoga-83dn.rules /etc/udev/rules.d/91-prana-auto-power.rules
sudo udevadm control --reload-rules
```

Reboot (or manually restore `chown root:root` and `chmod 0644` on the seven paths above) to reset live sysfs permissions back to kernel defaults.
