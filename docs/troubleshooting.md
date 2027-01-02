# Troubleshooting your Linux laptop

Start with the symptom you can reproduce. Keep the same apps open and change
one thing at a time so you can tell what helped.

- [The battery drains while I'm doing very little](#battery-drain)
- [The laptop slows down when it gets hot](#heat-and-slowdowns)
- [Headphones sound muffled after a call](#bluetooth-audio)
- [A control is missing or asks for root](#missing-controls-and-permissions)
- [I want to stop charging at 80%](#stop-charging-at-80)
- [Something changed after an update](#compare-settings-across-an-update)
- [Prana doesn't recognize my hardware](#report-a-hardware-quirk)

## Battery drain

Unplug the charger and let the laptop settle. Run these checks while you
notice the drain.

```sh
prana status
prana explain
```

On the `Power` line, watts tell you how quickly the battery is draining right
now. The `health` percentage tells you how much charge the battery can hold
compared with its original capacity. A healthy battery can still drain quickly.

If the `dGPU` line says `active`, the dedicated graphics card is awake. Look for
these clues in `prana explain`. If you have only integrated graphics, Prana
usually omits that line.

- **An external display.** `GPU_DISPLAY_WIRED_WAKE` means the monitor is using
  a port connected to the dedicated graphics card. Unplug it briefly. If the
  card goes to sleep, look for a port under `available iGPU-wired display ports`
  and try that one. Those ports use the integrated graphics.
- **An open application.** Run `prana gpu clients`. If you see an app you no longer need,
  save your work and close it. If the report lists unreadable process IDs,
  Prana may have missed other apps.

Wait a moment and run `prana status` again. Did the card switch to `suspended`?
Did the power reading fall? If the readings jump around, compare a few short
samples before and after the change.

```sh
prana probe-burst --seconds 5
```

Look for `mean` on the `Power` line and `active_duty` on the `dGPU` line.
If `active_duty` is 100%, the card was awake for every sample.

## Heat and slowdowns

```sh
prana doctor --only-issues
prana explain
```

If you see `THERMAL_PL1_CLAMP`, the processor may be running under a reduced
power limit. Check the temperature and power readings in the explanation.
Repeat the check when the laptop is idle to see whether the limit clears.

If you see `DRIFT` on the `Profile` line in `prana status`, the desktop's saved
power mode and the hardware settings disagree. Check the mode selected in
your desktop before changing it elsewhere.

To see how Prana would set a quieter power mode, run
`prana ctl preset quiet --dry-run`. It shows the proposed changes to the
laptop's power profile and the processor's energy preference. Nothing is applied.

## Bluetooth audio

If music sounds like a phone call after a meeting, check which audio profile
your headphones are using. These commands read your PipeWire session.

```sh
prana audio health
prana audio bt
```

Look for a warning about `HFP` or `HSP`. These are headset modes for calls.
If the meeting app is still using the microphone, close it and check again.

If Prana lists `A2DP` as available, you can preview switching back to stereo.
For one connected headset, run `prana audio bt codec a2dp --dry-run`. For
several, add `--device` followed by the number beside the headset in the report.
Leave off `--dry-run` only when you're ready to switch.

## Missing controls and permissions

Run `prana ctl status`. On many laptops the model line says `non-target`.
This refers to a check for the Lenovo Yoga Pro 9 16IMH9 (`83DN`). Standard
controls such as brightness and charge limits can still work on other models.

Read the `Access` section for the individual setting.

| Result | What to do |
| --- | --- |
| `writable` | Your account can write to the control. Preview the value you want. |
| `needs_root` | The control needs more permissions. Review the [optional udev rules](udev-rules.md) if you use the `wheel` group. |
| `missing` or no entry | Prana couldn't find the control. Check whether your model and Linux driver expose it. |

Permission rules cannot create a missing control. The `--force` option bypasses
a model check for specific Lenovo settings. It won't add driver support.

To see which display modes your desktop reports, run `prana display status`.
In v0.3.0, switching refresh rates with `prana display ac-switch` requires
Hyprland. Prana can read modes from KDE Plasma and supported wlroots sessions.

## Stop charging at 80%

Check `prana ctl status` for `charge_control_end_threshold`. This example assumes
it's writable, the current limit is 90%, and any start threshold is below 80%.
Write down your original limit before changing it.

Preview the new limit.

```sh
prana ctl charge-end-threshold 80 --dry-run
```

Check the current limit and the proposed value.

```text
Before : 90
Target : 80
```

**Apply the change.** If your original limit differs, replace `90` with your
value. Prana stops if the current limit no longer matches `--expect-previous`.

```sh
prana ctl charge-end-threshold 80 --expect-previous 90
prana ctl status
```

Look for `ChargeEnd  : 80%`. This sets the charging limit. Your current battery
percentage can still be above 80%.

**Restore the old limit.** Use the original number you recorded.

```sh
prana ctl charge-end-threshold 90 --expect-previous 80
prana ctl status
```

## Compare settings across an update

In a [documented test on a Lenovo Yoga](firmware-architecture.md#live-hardware-verification),
the BIOS update succeeded, but the laptop reset its charging mode to `Fast`.
Prana spotted the change by comparing readings taken before and after the reboot.

Before an update, save a snapshot in a new directory. This writes files in
your home directory and leaves hardware settings alone.

```sh
prana snapshot --out "$HOME/prana-before-update"
```

After restarting, compare that snapshot with your running system. The final
`/` means the machine as it is now.

```sh
prana diff "$HOME/prana-before-update" /
```

Check the BIOS version, charging mode, power profile, and any new warnings.
A difference tells you what changed. It may take another check to find out why.

## Report a hardware quirk

If Prana misses a sensor or a setting you know works, a trace lets maintainers
replay the checks without having your laptop. These commands create a local
file and check it for common identifiers. They don't upload anything.

```sh
prana trace record my-laptop.prana-trace --mode doctor
prana trace audit my-laptop.prana-trace
```

Only consider sharing a trace if the audit reports `PASS` with zero hits in
every category. Review any text you plan to share, including paths and device
names. The [hardware support form](https://github.com/mark-groves/prana/issues/new?template=add-laptop-trace.yml)
asks for the audit result and permission to use the trace in tests. It also
asks for a profile draft. Generate it from the same recording.

```sh
prana trace profile-draft my-laptop.prana-trace
```

Describe what you expected, what happened and how to reproduce it. If the
same control works in a different operating system, mention that too.

[Back to the README](../README.md) · [Command reference](cli-reference.md)
