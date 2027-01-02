# Scripts, AI agents, and the user daemon

`prana` gives shell scripts and AI assistants structured, read-only visibility into Linux hardware without needing root access or a background service. Shell scripts can parse `--json` directly from the CLI, and AI clients that speak the Model Context Protocol (MCP) can connect over standard input and output in seconds. When you want long-term telemetry history, live event streams, policy automation, or temporary settings that automatically roll back, add the lightweight user daemon.

## JSON output

Start with `status`, `doctor`, and `explain` to inspect a machine cleanly from any script:

```sh
prana status --json
prana doctor --only-issues --json
prana explain --json
```

In `status`, start with `summary` (`ok`, `warn`, `fail`, `needs_root`) and `issues`. In `explain`, read `chains` for causal hypotheses, supporting `evidence`, and typed `remediations`, and always check `observability_gaps` before drawing conclusions from missing sensors.

For example, an illustrative excerpt from `prana explain --json` (simulated output):

```json
{
  "schema_version": 2,
  "ok": false,
  "root": "/",
  "chains": [
    {
      "id": "dgpu_wake_on_battery",
      "title": "Dedicated GPU is staying awake on battery",
      "severity": "warn",
      "confidence_pct": 85,
      "evidence": ["dGPU runtime_status=active while discharging"],
      "remediations": []
    }
  ],
  "observability_gaps": []
}
```

With `jq`, you can pull out key fields from `status` or `explain` without running any suggested actions:

```sh
prana status --json | jq '{model, battery_pct, summary, issues}'
prana explain --json | jq '.chains[] | {id, title, evidence}'
```

Always check the [exit codes](cli-reference.md#exit-codes) alongside the JSON body. A command that exits `0` can still report warnings or skipped checks, and a failing command can still write structured JSON to standard output.

- All `--json` error responses return an `ErrorEnvelope` with `schema_version: 2` and `ok: false`.
- Success reports that include `schema_version: 2`: `status`, `doctor`, `explain`, `probe-burst`, `snapshot`, `diff`, `bundle`, `notify`, `reboot-verify`, `display`, `hook battery-low`, `setup`, `fix`, `profile`, `ctl udev-rules`, `ctl auto-power-rules`, `ctl preset --verify-seconds N`, `ctl auto-power --verify-seconds N`, `security`, `trace` (except `trace replay --view tables|edid`), `history`, `timeline`, and `passport`.
- Success reports that omit `schema_version`: `ctl status`, all single-knob `ctl` writes (with or without `--verify-seconds`), `ctl preset` and `ctl auto-power` without `--verify-seconds`, `gpu clients`, `esrt`, `tables`, `trace replay --view tables|edid`, all `fw` subcommands, all `audio` JSON subcommands, and all `daemon` client RPC subcommands. (MCP `prana_policy_explain` returns `schema_version: 1`.)
- `watch --json` and `daemon events --json` stream newline-delimited JSON (one compact object per line, without `schema_version` on streamed items). Add `--count 3` to stop after three samples or events.
- `audio unit`, `daemon unit`, `completions`, and `mcp` do not use `--json` output (check `--help` on any subcommand).

## Connect an MCP client

Run `prana setup --components mcp-config` to print a ready-to-merge client configuration. For clients that use `mcpServers`, merge this entry into your existing config:

```json
{
  "mcpServers": {
    "prana": {
      "command": "prana",
      "args": ["mcp"]
    }
  }
}
```

If a desktop client does not inherit your shell `PATH`, replace `"prana"` with the full path from `command -v prana`. Restart the client and ask it to call `prana_status` and explain any warnings. The client launches `prana mcp` over stdio using JSON-RPC 2.0 (1 MiB line limit), with no network listener opened.

### Read-only tools

By default, `prana mcp` exposes 20 read-only tools:

| Purpose | Tool names |
| --- | --- |
| Diagnostics | `prana_status`, `prana_doctor`, `prana_explain`, `prana_probe_burst` |
| Devices and audio | `prana_thermal`, `prana_gpu_clients`, `prana_edid`, `prana_audio_status` |
| Controls and desktop | `prana_ctl_status`, `prana_omarchy` |
| Firmware and security | `prana_tables`, `prana_esrt`, `prana_security` |
| History, diffs, and plans | `prana_history`, `prana_diff`, `prana_plan_tier2` |
| Daemon and policies | `prana_daemon_status`, `prana_daemon_ring`, `prana_daemon_leases`, `prana_policy_explain` |

`prana_plan_tier2` returns a structured plan for a human to review. The MCP server can never install system rules, override model checks with `--force`, or stage firmware.

The server negotiates MCP protocol versions `2024-11-05`, `2025-03-26`, and `2025-06-18` (default, enabling `outputSchema` and `structuredContent`). It rejects unknown input fields and writes warnings to standard error.

- Subscribable `application/json` resources (5): `prana://status`, `prana://explain`, `prana://daemon/ring`, `prana://daemon/leases`, and `prana://history/summary`.
- Built-in prompts (5): `diagnose_battery_drain`, `triage_dgpu_wakelock`, `investigate_thermal_clamp`, `safe_bios_update_plan`, and `post_reboot_firmware_verify`.

### Allow changes from a trusted client

Passing `--allow-write` after `mcp` unlocks 7 additional tools. Only the first two default to preview mode:

| Tool | Behavior when called |
| --- | --- |
| `prana_ctl_set` | Defaults to `dry_run: true`. Covers the 11 sysfs controls and `preset`; never allows `--force`. |
| `prana_audio_set` | Defaults to `dry_run: true`. Supports `music` and `dynamic` only; returns a Tier-2 `ApprovalPlan` if a full PipeWire restart would be needed and `no_restart` is not set. |
| `prana_lease_extend` | Acts immediately (no `dry_run`). Resets remaining time on an active lease. |
| `prana_lease_revert` | Acts immediately (no `dry_run`). Restores the previous value right away. |
| `prana_lease_commit` | Acts immediately (no `dry_run`). Keeps the current value and cancels automatic restoration. |
| `prana_bundle` | Writes redacted diagnostic files immediately (no `dry_run`) under `$XDG_STATE_HOME/prana/bundles/<slug>`. |
| `prana_reboot_verify` | Defaults to `dry_run: false`. Always writes the pre-reboot snapshot and `post-reboot.md` under `$XDG_STATE_HOME/prana/bundles/<slug>`; rejects `register` and never registers with Omarchy. |

For example, preview quiet mode with `prana_ctl_set`:

```json
{
  "knob": "preset",
  "preset": "quiet",
  "dry_run": true
}
```

When applying a change (`"dry_run": false`), pass `expect_previous` with the value you just read so the write aborts if something else changed the control first. With `prana_ctl_set`, you can pass `verify_seconds` to monitor the change or `lease_ttl_ms` for a daemon-managed temporary setting (if the daemon is not running, a leased request fails rather than falling back to a permanent write). Review [SECURITY.md](../SECURITY.md) before enabling `--allow-write`.

## Run the daemon

The user daemon runs unprivileged in your login session, collecting history (a fresh install shows zero records in `prana history` until the daemon runs), streaming live events, evaluating policies, and managing timed leases. Review `$XDG_CONFIG_HOME/prana/policies.json` before starting it if you already have rules configured.

To try the daemon interactively, start `prana daemon` in one terminal and query it from another:

```sh
prana daemon ping
prana daemon status
prana daemon ring --limit 5
prana daemon shutdown
```

A clean shutdown (`prana daemon shutdown`, `SIGINT`, or `SIGTERM`) restores all active leases automatically. Stop any manual instance before starting the systemd service.

### Start at login with systemd

Preview the service file with `prana daemon unit`, then install it for your user account and reload systemd:

```sh
prana setup --components daemon-unit --apply
systemctl --user daemon-reload
```

Check the executable path before starting the service. The v0.3.0 unit runs `ExecStart=/usr/bin/prana daemon`. If you installed `prana` to `~/.local/bin/prana`, run `systemctl --user edit prana-daemon.service` and add this override above the editor's comment line (the empty `ExecStart=` clears the default command):

```ini
[Service]
ExecStart=
ExecStart=%h/.local/bin/prana daemon
```

Verify the merged unit with `systemctl --user cat prana-daemon.service`, then enable and start it:

```sh
systemctl --user enable --now prana-daemon.service
prana daemon status
```

To stop the service and disable login startup, run `systemctl --user disable --now prana-daemon.service`.

### Samples, socket, and live events

By default, the daemon keeps a 120-sample ring sampled every 2 seconds. Tune it with `--ring N`, `--interval-ms MS`, `--max-ticks N`, or `--notify-alerts`.

The socket path defaults to `$XDG_RUNTIME_DIR/prana.sock`, falling back to `$XDG_STATE_HOME/prana/prana.sock` (inside a mode `0700` directory) or `~/.local/state/prana/prana.sock`. Both the socket and its lease write-ahead log (`<socket>.leases`) use mode `0600`. Pass the same `--socket PATH` to the daemon and clients when using a custom location.

Follow live events with `prana daemon events` or filter by a comma-separated list of up to 32 event types (for example `prana daemon events --filter ac_changed,dgpu_wake_burst,high_draw_alert`). Emitted event types are `sample`, `ac_changed`, `dgpu_wake_burst`, `thermal_clamp_changed`, `ppd_drift_changed`, `high_draw_alert`, `sleep_cycle_completed`, `lease_created`, `lease_extended`, `lease_expired`, `lease_reverted`, `lease_committed`, and `policy_bundle_triggered`.

### Timed leases

A lease records the previous setting and restores it automatically when the TTL expires or the daemon shuts down cleanly. Creation takes effect immediately, supports TTLs from `1` to `86400000` ms (default `30000`), accepts `--expect-previous`, and refuses `--force`. For example, preview `prana ctl preset quiet --dry-run`, then test it for 30 seconds with `prana daemon lease create preset quiet --ttl-ms 30000`.

| Command | Effect |
| --- | --- |
| `prana daemon lease list` | List active leases and their IDs |
| `prana daemon lease create KNOB VALUE --ttl-ms MS` | Apply a setting now and revert when the lease expires |
| `prana daemon lease extend ID --ttl-ms MS` | Reset the remaining duration from now |
| `prana daemon lease revert ID` | Restore the previous value immediately |
| `prana daemon lease commit ID` | Keep the current value and cancel automatic restoration |

### Policy automation

The daemon reads `$XDG_CONFIG_HOME/prana/policies.json` by default (`--policy-file FILE` overrides the path). Policy files require `version: 1`, reject unknown fields, and cap at 64 rules and 256 KiB. Rules match conditions under `when` (`ac_online`, `battery_pct_lte`, `pkg_temp_c_gte`, `dgpu_active_on_battery_s_gte`, `thermald_clamp`, `ppd_drift`, `external_display_connected`) with optional `hold_s` (`0` to `86400`) and `cooldown_s` (`0` to `604800`), triggering an `action.kind` of `knob`, `preset`, `notify`, or `bundle`.

- `prana daemon policy status` inspects loaded rules and validation errors.
- `prana daemon policy dry-run` evaluates rules once without changing hardware.
- `prana daemon policy history` shows recent policy decisions.
- `prana daemon policy reload` (or sending `SIGHUP`) reloads the policy file without restarting the daemon.

## Install the agent skill

The [agent skill](../skill/SKILL.md) teaches coding agents how to diagnose hardware step by step, respect preview defaults, and ask for explicit approval before privileged operations. It works alongside MCP or with plain CLI commands.

Preview where `prana` finds the skill and where it will link it, then apply the symlink at `~/.agents/skills/prana`:

```sh
prana setup --components skill
prana setup --components skill --apply
```

If you built from source or prefer a manual install, copy `skill/SKILL.md` into `$HOME/.local/share/prana/skill/SKILL.md` before running `prana setup --components skill --apply`, or symlink `skill/SKILL.md` directly into your agent's skills directory. Installing the skill never enables `--allow-write`.
