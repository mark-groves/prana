---
name: prana
description: >
  Use Prana to diagnose Linux laptop and desktop hardware issues such as
  battery drain, graphics cards staying awake, heat, sleep problems, missing
  controls, display refresh rates and PipeWire or Bluetooth audio. Use it
  for platform security checks, power profiles, hardware traces, UEFI and
  LVFS firmware checks, and the Prana MCP server and user daemon.
---

# Investigate a Linux hardware problem with Prana

Start with the symptom. Check what Linux exposes on this machine before
suggesting a fix. Tell the user which readings support your explanation,
what information is missing and how to check whether the change helped.

## Tier 0. Inspect the machine

```sh
prana status --json
prana explain --json
```

Check the issues, evidence and `observability_gaps`. Choose the next probe
based on the symptom. Avoid collecting unrelated data.

| Question | Commands |
| --- | --- |
| What else needs attention? | `prana doctor --only-issues --json` |
| Why is the battery draining? | `prana probe-burst --seconds 3 --json`, `prana gpu clients --json` |
| Which settings are available? | `prana ctl status --json`, `prana profile list` |
| Which panel or mode is active? | `prana display status --json` |
| Why is the audio missing or muffled? | `prana audio health --json`, `prana audio sinks --json`, `prana audio bt --json` |
| What firmware or protections are present? | `prana tables --json`, `prana esrt --json`, `prana security --json` |
| When did this start? | `prana history --days 30 --json`, `prana timeline regress --json` |

For a short reading, use `prana watch --plain -c 3 --interval-ms 250 --json`.
Leave the interactive dashboard to the user. Keys can change power, charging
and audio settings immediately.

`non-target` refers to a Lenovo `83DN` check. Standard Linux settings can
work on other models. `needs_root` means a permission is missing. If the
control itself is absent, extra permissions won't create it. Never use
`--force` to work around missing hardware.

### Interpret the result

`status` and `explain` return `schema_version: 2` in v0.3.0. Reports from
`gpu clients` and `ctl status` omit this field. `watch --json` writes one
object per line. Check each command's `--help` before using `--json`.
Don't pass it to `mcp` or `completions`.

| Exit | Next step |
| --- | --- |
| `0` | Read the report. A check may have skipped a step or found a warning. |
| `1` | Inspect the failed operation, blocked check or verification result. |
| `2` | Check arguments, values and IDs. |
| `3` | Stop. A write needs more access. |
| `4` | Check the model or read the current value again. Don't retry blindly. |

### Save evidence only as needed

Snapshots, bundles and trace recordings create local files. Choose a fresh
path. Use `prana snapshot --out DIR` or `prana bundle --out DIR`, replacing
`DIR` with the intended destination. Use `prana diff BASE CURRENT` to compare
two snapshots or traces. A final `/` selects the running machine.

For an offline reproduction, record and inspect a trace.

```sh
prana trace record laptop.prana-trace --mode doctor
prana trace audit laptop.prana-trace
prana trace replay laptop.prana-trace
prana trace profile-draft laptop.prana-trace
```

Keep data local unless the user authorizes sharing it. Require a passing
audit with zero hits before sharing a trace. Review reports, paths, process
arguments and any `prana passport --markdown` output for private details.

## Tier 1. Preview and verify a change

Stay within the user's request. Read the original value and preview the
smallest change that would test the explanation. Explain how to undo it.

- `prana fix --json` and `prana setup` already preview. Neither accepts
  `--dry-run`. Limit `fix --apply-safe` with `--id` and `setup --apply` with
  `--components`. Setup writes user files. To preview linking this skill at
  `~/.agents/skills/prana`, use `prana setup --components skill`.
- Preview controls with commands such as `prana ctl preset quiet --dry-run`.
  For supported writes, pass `--expect-previous` with the value you just read.
  Add `--verify-seconds` to monitor for changes by another power manager.
  The extra monitoring period defaults to zero.
- Preview profiles with `prana profile apply travel --dry-run`. Profiles
  accept `--verify-seconds` but reject `--expect-previous`. Use `--ttl-ms`
  with a running daemon only for profiles made up of sysfs controls.
- Use `--dry-run` for `display ac-switch`, `hook battery-low`, `audio set`
  and `audio bt codec`. Live refresh changes require Hyprland. Check whether
  an audio change would restart services or interrupt a call.

After applying an authorized change, read the setting again. If verification
fails, check whether rollback completed. Report any remaining difference
before trying another change.

## Tier 2. Get explicit approval

Never automate privileged changes. Explain what would change, the risk
and any recovery limits. Get explicit approval for the specific operation,
including during a post-reboot session.

- Never stage or cancel firmware automatically. `prana fw stage FILE` and
  `prana fw unstage` preview by default. Verify model, version, digest, power
  and the EFI partition. Stop on a blocked check. Leave `--apply` to the
  person reviewing the update. Cancellation can't undo an installed update.
- Require approval for root access, system binaries, udev rules, kernel
  parameters, `/etc/modprobe.d/`, changes to `thermald`, a full PipeWire
  restart or a model override. Lenovo conservation, camera, Fn lock, USB
  charging and charge type have a model check.
- Never edit `/usr/share/omarchy/` or run `omarchy-update-firmware`. Don't
  install Arch packages or add `fwupd`, `innoextract`, `cabextract` or `7z`.

For an approved privileged ESRT inspection on Omarchy, confirm the executable
is trusted and root-owned before requesting authentication.

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT"
pkexec /usr/local/bin/prana esrt --json
```

Before a reboot, `prana reboot-verify --bundle DIR` saves a snapshot and
instructions. Even `--dry-run` writes files. Only add `--register` if the
user wants Omarchy to resume the session. Afterward, compare the saved
`pre-reboot-snapshot` with `/` and inspect `prana esrt`.

## MCP and the user daemon

`prana mcp` exposes 20 read-only tools by default. Start with `prana_status`
and `prana_explain`. Use `prana_plan_tier2` to describe privileged steps.
The server cannot stage firmware or override model checks.

With `--allow-write`, seven additional tools become available.

- Only `prana_ctl_set` and `prana_audio_set` preview by default. The audio
  tool supports `music` and `dynamic`. Use the CLI for `off` or a custom preset.
- `prana_lease_extend`, `prana_lease_revert` and `prana_lease_commit` act
  immediately. Committing keeps the setting and cancels automatic restoration.
- `prana_bundle` and `prana_reboot_verify` create local files.

Use `prana daemon status` and `prana daemon lease list` to inspect existing
automation. Review `policies.json` before starting a daemon. Enabled rules
can change settings. History accumulates while the daemon runs.
