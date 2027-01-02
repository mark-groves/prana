# Troubleshooting your Linux laptop

Start with the symptom you can reproduce right now. Keep the same apps open and change one variable at a time so you can see clearly what made the difference.

- [The battery drains while I am doing very little](#battery-drain)
- [The laptop slows down when it gets hot](#heat-and-slowdowns)
- [Headphones sound muffled after a call](#bluetooth-audio)
- [A control is missing or asks for root](#missing-controls-and-permissions)
- [I want to stop charging at 80%](#stop-charging-at-80)
- [Something changed after an update](#compare-settings-across-an-update)
- [prana does not recognize my hardware](#report-a-hardware-quirk)

## Battery drain

Unplug the charger, give the laptop a few seconds to settle, and run these two read-only checks while the drain is happening:

```sh
prana status
prana explain
```

On the `Power` line, watts show your current draw and `health` shows how much capacity the battery retains compared to its original design. A healthy battery can still drain quickly if a device stays awake.

If the `dGPU` line reports `active`, your dedicated graphics card is powered on. (On systems with integrated graphics only, `prana` usually omits that line.) Look for these clues in `prana explain`:

- **An external monitor wired to the dGPU:** `GPU_DISPLAY_WIRED_WAKE` means the display port connects directly to the dedicated GPU, forcing it to stay awake. Unplug the monitor briefly to confirm the GPU sleeps, then look under `available iGPU-wired display ports` in the explanation and try one of those ports instead.
- **An app holding the dGPU open:** Run `prana gpu clients` to list processes with open GPU handles. Save your work and close anything you do not need. If the output notes unreadable process IDs, running with `sudo` may uncover additional clients.

Wait a moment and re-run `prana status` to confirm `dGPU` drops to `suspended` and power draw falls. If readings fluctuate too much to compare by eye, take a short burst before and after your change:

```sh
prana probe-burst --seconds 5
```

Compare `mean` on the `Power` line and `active_duty` on the `dGPU` line. An `active_duty` of 100% means the dedicated GPU stayed awake for the entire sample window.

## Heat and slowdowns

Check active subsystem warnings and their underlying readings:

```sh
prana doctor --only-issues
prana explain
```

If `prana explain` reports `THERMAL_PL1_CLAMP`, the processor is running under a reduced power limit to stay cool. Check the package temperature and effective PL1 wattage in the explanation, then re-check once the laptop is idle to verify the clamp clears.

If the `Profile` line in `prana status` shows `(DRIFT)`, your desktop power daemon and the underlying hardware profile disagree. Check the power mode selected in your desktop settings before overriding it from the terminal.

To preview a cooler, quieter power configuration without modifying anything yet, run:

```sh
prana ctl preset quiet --dry-run
```

This shows the proposed changes to both the platform power profile and the CPU energy performance preference (EPP). Drop `--dry-run` when you are ready to apply it.

## Bluetooth audio

If music sounds thin or mono after a video call, your headset is likely still stuck in hands-free call mode. Inspect your PipeWire audio session:

```sh
prana audio health
prana audio bt
```

Look for a warning about `HFP` or `HSP` headset profiles. If a call or browser tab is still holding the microphone open, close it and check again.

When `prana audio bt` lists `A2DP` as available, preview switching back to stereo playback:

```sh
prana audio bt codec a2dp --dry-run
```

If multiple Bluetooth headsets are connected, pass `--device ID` using the device number shown in `prana audio bt`. Remove `--dry-run` once the preview looks right.

## Missing controls and permissions

Run `prana ctl status` to see every hardware control `prana` found on your machine. On most laptops, the model line says `non-target`. That label only refers to a safety check for five Lenovo Yoga Pro 9 16IMH9 (`83DN`) controls. Portable Linux controls such as brightness, platform power profile, CPU EPP, keyboard backlight, and battery charge thresholds work on any system whose kernel driver exposes them.

Check the `Access` section for the specific control you want to change:

| Access result | What it means and what to do |
| --- | --- |
| `writable` | Your user account can write to this control right now. Preview with `--dry-run` first. |
| `needs_root` | The control exists, but requires elevated permissions. Install the [optional udev rules](udev-rules.md) if you are in the `wheel` group, or run with `sudo`. |
| `missing` or unlisted | The running kernel driver does not expose this sysfs control on your hardware. |

Permission rules only grant access to controls that already exist in sysfs; they cannot create missing ones. Likewise, `--force` only bypasses the Lenovo `83DN` model guard and never adds driver support.

For monitors, run `prana display status` to see panel details and live modes (supported on Hyprland, KDE Plasma, and wlroots compositors). In `v0.3.0`, live refresh-rate and VRR switching via `prana display ac-switch` requires Hyprland; on other desktops it skips cleanly without error.

## Stop charging at 80%

First run `prana ctl status` and confirm `charge_control_end_threshold` is `writable`. This example assumes your current limit is 90% and any start threshold is below 80%. Note your current value before making changes so you can easily restore it later.

Preview the new charge limit:

```sh
prana ctl charge-end-threshold 80 --dry-run
```

Verify the reported `Before` and `Target` values:

```text
Before : 90
Target : 80
```

Apply the change with `--expect-previous` so `prana` refuses to write if another tool changed the threshold in the meantime (substitute your own original value if it was not `90`):

```sh
prana ctl charge-end-threshold 80 --expect-previous 90
prana ctl status
```

Confirm `ChargeEnd  : 80%` appears in the output. Setting an 80% cap stops new charging above 80%, while a battery already charged higher will simply discharge naturally.

To restore your original limit later, reverse the values:

```sh
prana ctl charge-end-threshold 90 --expect-previous 80
prana ctl status
```

## Compare settings across an update

Kernel, desktop, and BIOS updates can quietly reset hardware defaults. In a [documented verification on a Lenovo Yoga](firmware-architecture.md#live-hardware-verification), a BIOS update succeeded cleanly but reset the charging mode to `Fast`, which `prana` caught immediately on reboot.

Before updating, capture a read-only snapshot in a fresh directory in your home folder:

```sh
prana snapshot --out "$HOME/prana-before-update"
```

After rebooting, diff that saved snapshot against the live system (`/`):

```sh
prana diff "$HOME/prana-before-update" /
```

Review changes to the BIOS version, power profile, charging thresholds or mode, and any newly introduced warnings. A diff pinpoints exactly what moved so you can follow up with `prana explain` or `prana ctl status`.

## Report a hardware quirk

If `prana` misses a sensor, platform driver, or control that works on your laptop, you can capture an offline `.prana-trace` file so maintainers can replay your exact hardware layout without needing physical access. These commands only write local files and never upload anything:

```sh
prana trace record my-laptop.prana-trace --mode doctor
prana trace audit my-laptop.prana-trace
```

Only share a trace if `prana trace audit` reports `PASS` with zero hits across all five privacy categories (`serial`, `uuid`, `mac`, `username`, and `secret`). Still review any text you paste, including custom paths or device names.

Generate a starting quirk draft from the same trace before opening the [hardware support issue form](https://github.com/mark-groves/prana/issues/new?template=add-laptop-trace.yml):

```sh
prana trace profile-draft my-laptop.prana-trace
```

Include what you expected, what `prana` reported, and whether the missing control works in Linux sysfs or another OS.

[Back to README](../README.md) · [CLI Reference](cli-reference.md)
