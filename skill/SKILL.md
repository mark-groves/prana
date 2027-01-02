---
name: prana
description: >
  Use prana to diagnose Linux laptop and desktop hardware issues such as
  battery drain, graphics cards staying awake, heat, sleep problems, missing
  controls, display refresh rates, and PipeWire or Bluetooth audio. Use it
  for platform security checks, power profiles, offline hardware traces, UEFI
  and LVFS firmware checks, and the prana MCP server and user daemon.
---

# Investigate a Linux hardware problem with prana

Start from the symptom and check what Linux exposes on this machine before suggesting any change. Tell the user which readings support your explanation, what evidence is missing, and how to verify whether a change helped.

## Tier 0: inspect the machine first

Begin with read-only structured output:

```sh
prana status --json
prana explain --json
```

Read `summary`, `issues`, `chains`, `evidence`, and `observability_gaps`. Choose only the follow-up probes that directly answer the user's question:

| Question | Commands |
| --- | --- |
| What else needs attention? | `prana doctor --only-issues --json` |
| Why is the battery draining? | `prana probe-burst --seconds 3 --json`, `prana gpu clients --json` |
| Which controls are available? | `prana ctl status --json`, `prana profile list` |
| Which panel or mode is active? | `prana display status --json` |
| Why is audio missing or muffled? | `prana audio health --json`, `prana audio sinks --json`, `prana audio bt --json` |
| What firmware or protections exist? | `prana tables --json`, `prana esrt --json`, `prana security --json` |
| When did a regression start? | `prana history --days 30 --json`, `prana timeline regress --json` |

For a short multi-sample reading, run `prana watch --plain -c 3 --interval-ms 250 --json`. Never launch the interactive `prana watch` dashboard on the user's behalf: its hotkeys (`1`/`2`/`3`, `c`, `a`) change power, conservation, and audio settings immediately, and `s` saves a bundle.

`non-target` means a Lenovo `83DN` model guard applied; standard Linux controls can still work on any machine. `needs_root` means write permissions are missing. If a control is absent, adding permissions will not create it. Never use `--force` to work around missing hardware.

### JSON shapes and exit codes

All `--json` error responses return an `ErrorEnvelope` with `schema_version: 2` and `ok: false`. Success reports from `status`, `doctor`, `explain`, `probe-burst`, `snapshot`, `diff`, `bundle`, `notify`, `reboot-verify`, `display`, `hook battery-low`, `setup`, `fix`, `profile`, `ctl udev-rules`, `ctl auto-power-rules`, `ctl preset --verify-seconds N`, `ctl auto-power --verify-seconds N`, `security`, `trace` (except `tables`/`edid` replay views), `history`, `timeline`, and `passport` also include `schema_version: 2`.

Reports from `ctl status`, single-knob `ctl` writes (with or without `--verify-seconds`), `ctl preset` and `ctl auto-power` without `--verify-seconds`, `gpu clients`, `esrt`, `tables`, `fw`, `audio`, and `daemon` RPCs omit `schema_version`. `watch --json` and `daemon events --json` stream one compact JSON object per line. Do not pass `--json` to `mcp`, `completions`, `audio unit`, or `daemon unit`.

| Exit | Meaning and next step |
| --- | --- |
| `0` | Completed. Still check for warnings, skipped steps, or missing readings. |
| `1` | Runtime failure, unhealthy finding, blocked check, or verification rollback. |
| `2` | Invalid arguments, values, flags, or remediation ID. |
| `3` | Stop: a write requires elevated permissions. |
| `4` | Safety guard refusal (`NOT_TARGET_MODEL`, `STATE_CONFLICT`, or `DMI_MISSING`). Re-read state instead of retrying blindly. |

### Save evidence only when needed

`snapshot`, `bundle`, and `trace record` write local files, so pick a fresh output path. Compare snapshots, traces, or the live system with `prana diff BASE CURRENT` (use `/` for the running machine).

For offline reproduction, record and audit a trace:

```sh
prana trace record laptop.prana-trace --mode doctor
prana trace audit laptop.prana-trace
prana trace replay laptop.prana-trace
prana trace profile-draft laptop.prana-trace
```

Keep diagnostics local unless the user explicitly asks to share them. Require `prana trace audit` to exit `0` with zero hits across all five categories (`serial`, `uuid`, `mac`, `username`, `secret`) before sharing a trace, and review text reports and `prana passport --markdown` output for private details.

## Tier 1: preview and verify safe changes

Stay within what the user asked for. Read the current value first, preview the smallest change that tests the hypothesis, and explain how to undo it.

- `prana fix --json` and `prana setup` preview by default and do not accept `--dry-run`. Scope mutations with `fix --apply-safe --id ID` or `setup --apply --components LIST` (`setup --apply` writes only user-owned files and never touches `/etc/udev/rules.d`, `/usr/local/bin`, or `/usr/share/omarchy`).
- Preview `ctl` writes with `--dry-run` (for example `prana ctl preset quiet --dry-run`). Pass `--expect-previous` with the value you just read, and optionally `--verify-seconds` (`1` to `300`, default `0`) to catch power-manager drift or power spikes and trigger automatic rollback.
- Preview profiles with `prana profile apply travel --dry-run`. Profiles support `--verify-seconds` but reject `--expect-previous`. Using `--ttl-ms` (`1000` to `86400000` ms) with a running daemon works only for custom scenes made exclusively of sysfs controls (`preset`, `brightness_pct`, `kbd_level`, `conservation`, `charge_start_threshold`, `charge_end_threshold`); it refuses scenes that set `display_hz`, `vrr`, or `audio_mode` (including all four built-in scenes).
- Preview `display ac-switch`, `hook battery-low`, `audio set`, and `audio bt codec` with `--dry-run`. Live refresh and VRR switching in `display ac-switch` works only on Hyprland and skips cleanly on KDE, wlroots, or headless hosts. Check whether `audio set` uses a restart-free filter unit or would restart PipeWire services (use `--no-restart` to defer restarts during a call).

After applying an authorized change, read the setting again. If verification fails, check whether rollback succeeded and report any discrepancy before trying another change.

## Tier 2: require explicit human approval

Never automate privileged or irreversible operations. Explain what will change, the risks, and recovery limits, and get explicit approval for the exact command (including during a post-reboot session).

- Never run `prana fw stage --apply` or `prana fw unstage --apply` automatically. Both commands preview by default. Verify model, version, digest, AC power, battery level, and EFI System Partition first; stop on any blocked gate and leave `--apply` to the user. Unstaging cannot undo an already-installed update.
- Require explicit approval for root access, system binaries, udev rules, kernel parameters, `/etc/modprobe.d/`, `thermald` changes, full PipeWire restarts, or `--force` overrides on the five Lenovo `83DN`-guarded controls (`conservation`, `camera`, `fn-lock`, `usb-charging`, `charge-type`).
- Never edit `/usr/share/omarchy/`, run `omarchy-update-firmware`, or install Arch packages such as `fwupd`, `innoextract`, `cabextract`, or `7z`.

For an approved privileged ESRT inspection on Omarchy, verify the binary is trusted and root-owned before requesting polkit authorization:

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT"
pkexec /usr/local/bin/prana esrt --json
```

Before a firmware reboot, `prana reboot-verify --bundle DIR` creates `DIR`, captures `pre-reboot-snapshot/`, and writes `post-reboot.md`. Even `--dry-run` writes those files; `--dry-run` only suppresses Omarchy registration when `--register` is passed. Only pass `--register` if the user wants Omarchy to resume the session after reboot. After rebooting, compare `DIR/pre-reboot-snapshot` against `/` with `prana diff` and inspect `prana esrt --json`.

## MCP server and user daemon

`prana mcp` exposes 20 read-only tools by default. Start with `prana_status` and `prana_explain`, and use `prana_plan_tier2` to describe privileged steps. The server never stages firmware or allows `--force`.

With `--allow-write`, 7 write tools become available:

- Only `prana_ctl_set` and `prana_audio_set` default to `dry_run: true`. `prana_audio_set` supports `music` and `dynamic` only (use the CLI for `off` or custom presets) and returns a Tier-2 `ApprovalPlan` if a full PipeWire restart is required without `no_restart`.
- `prana_lease_extend`, `prana_lease_revert`, and `prana_lease_commit` act immediately with no dry-run mode. Committing keeps the setting and cancels automatic restoration.
- `prana_bundle` and `prana_reboot_verify` write files immediately under `$XDG_STATE_HOME/prana/bundles/<slug>`. `prana_reboot_verify` rejects `register` and never registers with Omarchy.

Inspect active daemon state with `prana daemon status` and `prana daemon lease list`, and test temporary settings with `prana daemon lease create KNOB VALUE --ttl-ms 30000`. Always review `$XDG_CONFIG_HOME/prana/policies.json` before starting or reloading the daemon, since enabled rules can apply settings automatically.
