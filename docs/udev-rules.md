# Minimal Device-Scoped udev Rules for `prana ctl` (`90-prana.rules`)

By default on Linux, the sysfs control knobs managed by `prana` are owned by `root:root` with mode `0644`. Running `prana ctl` writes as a regular user returns `needs root` rather than failing silently.

To allow members of the `wheel` group to adjust those knobs without `sudo`, `prana ctl udev-rules` inspects your host via single-pass `SysfsInventory` discovery (`src/hw/discovery.blood`) and emits a minimal, device-scoped rule file named **`90-prana.rules`** tailored strictly to the hardware present on your machine (validating every discovered device token against a strict `[A-Za-z0-9._:-]+` allowlist and always placing `--` before paths in `chgrp`/`chmod`).

## Dynamic Privilege Boundary

Only the managed sysfs attributes actually discovered on your system are granted group `wheel` and mode `0664`:

| Control | Discovered Sysfs Path(s) & Matching | Supported Platforms |
| --- | --- | --- |
| ACPI platform profile | `/sys/firmware/acpi/platform_profile` — matched against real `/sys/class/platform-profile/*/name` handler names via `SUBSYSTEM=="platform-profile", ATTR{name}=="<name>"`, falling back to `SUBSYSTEM=="platform-profile"` with `TEST=="/sys/firmware/acpi/platform_profile"` | Any Linux host exposing `platform_profile` (`ideapad_acpi`, `thinkpad_acpi`, `asus-nb-wmi`, `dell-laptop`, `hp-wmi`, `cros_ec`, generic ACPI) |
| CPU EPP (all `cpu[0-9]*`) | `/sys/devices/system/cpu/%k/cpufreq/energy_performance_preference` (`KERNEL=="cpu[0-9]*"`) | Intel `intel_pstate` and AMD `amd-pstate-epp` |
| Panel display backlight | `/sys/class/backlight/<dev>/brightness` for each discovered backlight controller (`SUBSYSTEM=="backlight", KERNEL=="<dev>"`, e.g. `intel_backlight`, `amdgpu_bl1`, `nvidia_wmi_ec_backlight`) | Any Linux laptop exposing `/sys/class/backlight/*` (used by `prana ctl brightness` and `prana profile`) |
| Keyboard backlight | `/sys/class/leds/*:kbd_backlight/brightness` matched to the discovered LED device (`platform::kbd_backlight`, `tpacpi::kbd_backlight`, `asus::kbd_backlight`, `dell::kbd_backlight`, `chromeos::kbd_backlight`) | Any Linux laptop with a `*:kbd_backlight` LED class device |
| Battery charge thresholds | `/sys/class/power_supply/<BAT>/charge_control_{start,end}_threshold` for each discovered battery (or `%k` wildcard rules when threshold capability is present without enumerated battery names) | ThinkPad (`thinkpad_acpi`), ASUS (`asus-nb-wmi`), Dell (`dell-laptop`), Framework/ChromeOS (`cros_ec`), and other laptops exposing standard Linux thresholds |
| IdeaPad / Yoga ACPI toggles | `/sys/bus/platform/drivers/ideapad_acpi/<DEV>/{conservation_mode,camera_power,fn_lock,usb_charging}` (e.g. `VPC2004:00`) | Lenovo IdeaPad / Yoga (`ideapad_acpi`) only |

Explicitly excluded:
- `fan_mode`, `driver_override`, `uevent`, and `power/*` on platform devices
- `*:kbd_backlight/trigger`, `/sys/class/backlight/*/bl_power`, and all other LED/backlight attributes
- `BAT*/charge_types` (kept comment-only opt-in)
- PCI runtime PM files (`/sys/bus/pci/devices/*/power/control`)
- UEFI variables (`/sys/firmware/efi/efivars/*`) and `/boot/EFI/UpdateCapsule/`

Because udev's `GROUP=` and `MODE=` keys only apply to `/dev` device nodes (not sysfs attribute files), the rules use `RUN+="/usr/bin/chgrp wheel -- <path>"` and `RUN+="/usr/bin/chmod 0664 -- <path>"` guarded by exact `SUBSYSTEM`, `KERNEL`, `DRIVER`, `ATTR{name}==`, and `TEST==` checks.

## Manual Install (Tier-2 Root — Never Auto-Run by `prana setup --apply`)

Preview the exact rules generated for your hardware (or run `prana setup` to audit and print the exact copy-paste block):

```sh
prana ctl udev-rules
```

Write `/etc/udev/rules.d/90-prana.rules` and reload udev:

```sh
prana ctl udev-rules | sudo tee /etc/udev/rules.d/90-prana.rules >/dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --action=change --subsystem-match=platform-profile
sudo udevadm trigger --action=change --subsystem-match=backlight
sudo udevadm trigger --action=change --subsystem-match=leds
sudo udevadm trigger --action=change --subsystem-match=power_supply
sudo udevadm trigger --action=change --subsystem-match=cpu
# On Lenovo IdeaPad / Yoga hosts, also trigger the ideapad_acpi platform device:
sudo udevadm trigger --action=change --subsystem-match=platform --attr-match=driver=ideapad_acpi
```

Verify access (each discovered knob under `Access:` should report `writable`):

```sh
prana ctl status
```

## Optional: Automatic AC / Battery Power Preset Switching

To automatically switch power presets (`platform_profile` + CPU `epp`) whenever your discovered AC mains adapter (`ADP*`, `AC*`, `ACAD`, etc.) is plugged or unplugged, install `prana` as a **root-owned `0755` binary** at `/usr/local/bin/prana` (never a symlink to a user-writable path, since udev `RUN+=` executes as root) and install `91-prana-auto-power.rules`:

```sh
BLOOD_CPU=generic blood build --opt z --lto thin -o prana
sudo install -Dm755 -o root -g root prana /usr/local/bin/prana
prana ctl auto-power-rules --ac balanced --battery quiet \
  | sudo tee /etc/udev/rules.d/91-prana-auto-power.rules >/dev/null
sudo udevadm control --reload-rules
```

## Remove / Revert

```sh
sudo rm -f /etc/udev/rules.d/90-prana.rules /etc/udev/rules.d/90-prana-yoga-83dn.rules /etc/udev/rules.d/91-prana-auto-power.rules
sudo udevadm control --reload-rules
```

Reboot (or manually restore `chown root:root` and `chmod 0644` on the matched sysfs attributes) to reset live sysfs permissions back to kernel defaults.
