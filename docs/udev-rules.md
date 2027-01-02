# Minimal udev Rules (`90-prana.rules`)

By default on Linux, hardware control files under `/sys` are owned by `root` and cannot be edited by regular users. Running a write command like `prana ctl preset quiet` without permissions will report `needs_root` instead of failing silently.

If you want members of the `wheel` group to adjust supported controls without typing `sudo`, `prana ctl udev-rules` inspects your system and generates a minimal rule file tailored strictly to the hardware present on your machine.

## What Gets Permission (and What Does Not)

Only the control files actually detected on your machine are set to group `wheel` with mode `0664`:

| Setting | Sysfs Path | Hardware Support |
| --- | --- | --- |
| Power profile | `/sys/firmware/acpi/platform_profile` | Laptops exposing Linux `platform_profile` (ThinkPad, IdeaPad/Yoga, ASUS, Dell, HP, ChromeOS EC, generic ACPI) |
| CPU efficiency (EPP) | `/sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference` | Intel `intel_pstate` and AMD `amd-pstate-epp` |
| Screen backlight | `/sys/class/backlight/<dev>/brightness` | Laptops exposing `/sys/class/backlight/*` |
| Keyboard backlight | `/sys/class/leds/*:kbd_backlight/brightness` | Laptops with a standard keyboard LED device |
| Battery charge limits | `/sys/class/power_supply/<BAT>/charge_control_{start,end}_threshold` | Laptops supporting Linux battery charge thresholds |
| IdeaPad ACPI toggles | `/sys/bus/platform/drivers/ideapad_acpi/<DEV>/{conservation_mode,camera_power,fn_lock,usb_charging}` | Lenovo IdeaPad and Yoga laptops only |

Explicitly excluded from the generated rules:

- `fan_mode`, `driver_override`, `uevent`, and `power/*` on platform devices
- `*:kbd_backlight/trigger`, `/sys/class/backlight/*/bl_power`, and unrelated LED controls
- `BAT*/charge_types` (included only as a commented-out example)
- PCI power management files (`/sys/bus/pci/devices/*/power/control`)
- UEFI variables (`/sys/firmware/efi/efivars/*`) and `/boot/EFI/UpdateCapsule/`

All discovered device names are validated against a strict `[A-Za-z0-9._:-]+` allowlist, and every generated `chgrp`/`chmod` command uses `--` before the path.

## Installing the Rules

`prana setup --apply` never installs root-level udev rules automatically. Always review and install them manually:

1. Preview the exact rules generated for your machine:
   ```sh
   prana ctl udev-rules
   ```

2. Write `/etc/udev/rules.d/90-prana.rules` and apply it to the matching hardware subsystems:
   ```sh
   prana ctl udev-rules | sudo tee /etc/udev/rules.d/90-prana.rules >/dev/null
   sudo udevadm control --reload-rules
   sudo udevadm trigger --action=change --subsystem-match=platform-profile
   sudo udevadm trigger --action=change --subsystem-match=backlight
   sudo udevadm trigger --action=change --subsystem-match=leds
   sudo udevadm trigger --action=change --subsystem-match=power_supply
   sudo udevadm trigger --action=change --subsystem-match=cpu
   # On Lenovo IdeaPad / Yoga laptops, also run:
   sudo udevadm trigger --action=change --subsystem-match=platform --attr-match=driver=ideapad_acpi
   ```

3. Confirm that each control now reports `writable` under `Access:`:
   ```sh
   prana ctl status
   ```

## Optional: Automatic AC and Battery Power Switching

You can have Linux switch power presets automatically whenever you plug or unplug your charger.

Because udev rules run as `root`, install a root-owned `0755` copy of `prana` at `/usr/local/bin/prana` (do not symlink to a user-writable file in `$HOME`), then install `91-prana-auto-power.rules`:

```sh
sudo install -Dm755 -o root -g root /path/to/prana /usr/local/bin/prana
prana ctl auto-power-rules --ac balanced --battery quiet \
  | sudo tee /etc/udev/rules.d/91-prana-auto-power.rules >/dev/null
sudo udevadm control --reload-rules
```

## Removing the Rules

To remove all `prana` udev rules:

```sh
sudo rm -f /etc/udev/rules.d/90-prana.rules /etc/udev/rules.d/90-prana-yoga-83dn.rules /etc/udev/rules.d/91-prana-auto-power.rules
sudo udevadm control --reload-rules
```

Reboot to return live `/sys` file permissions to kernel defaults (or reset ownership with `chown root:root` and `chmod 0644`).

## Related Docs

- [CLI Reference](cli-reference.md) for all `prana ctl` options
- [Security Policy](../SECURITY.md) for the full privilege and risk model
