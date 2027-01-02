# Scripts, AI agents and the user daemon

For a shell script, call the CLI directly. For an AI client that supports the
Model Context Protocol (MCP), start with the [read-only server](#connect-an-mcp-client).
Neither requires a daemon. [Run the daemon](#run-the-daemon) if you need
history, a live event stream or settings that expire.

## JSON output

```sh
prana status --json
prana doctor --only-issues --json
prana explain --json
```

Start with the `summary` and `issues` in `status`. To investigate an issue,
read the `chains` in `explain`. Each chain gives a possible explanation,
supporting evidence and suggested actions. Check `observability_gaps` before
drawing conclusions from missing data.

For example, if you have `jq`, this prints the findings and evidence without
executing any of the suggested actions.

```sh
prana explain --json | jq '.chains[] | {id, title, evidence}'
```

When scripting, check the [exit code](cli-reference.md#exit-codes) as well as
the report. A successful command can include warnings. A failing command may
still write useful JSON to standard output.

- `status` and `explain` return objects with `schema_version: 2` in v0.3.0.
  Other commands, including `ctl status` and `gpu clients`, return reports
  without that field. Parse the shape for the command you called.
- `watch --json` and `daemon events --json` stream one JSON object per line.
  Add `--count 3` to stop after three samples or events.
- Check `--help` for `-j` or `--json`. Commands that emit scripts or service
  files, and the MCP server itself, do not use this flag.

## Connect an MCP client

Run `prana setup --components mcp-config` to print a configuration. For clients
that use `mcpServers`, merge this entry into the existing configuration.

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

If your desktop client can't find Prana, use the absolute path printed by
`command -v prana` for `command`. Restart the client and ask it to run
`prana_status` and explain any warnings. The client launches the server and
communicates over standard input and output. No network listener is needed.

### Read-only tools

| Purpose | Tool names |
| --- | --- |
| Diagnose a problem | `prana_status`, `prana_doctor`, `prana_explain`, `prana_probe_burst` |
| Inspect devices | `prana_thermal`, `prana_gpu_clients`, `prana_edid`, `prana_audio_status` |
| Check controls and desktop settings | `prana_ctl_status`, `prana_omarchy` |
| Inspect firmware and security | `prana_tables`, `prana_esrt`, `prana_security` |
| Compare or plan | `prana_history`, `prana_diff`, `prana_plan_tier2` |
| Inspect automation | `prana_daemon_status`, `prana_daemon_ring`, `prana_daemon_leases`, `prana_policy_explain` |

`prana_plan_tier2` returns a plan for a person to review. It cannot install
system rules or stage firmware.

<details>
<summary>Protocol versions, resources and prompts</summary>

The server uses JSON-RPC 2.0. It supports MCP versions `2024-11-05`,
`2025-03-26` and `2025-06-18` (default). It rejects unknown input fields
and writes warnings to standard error.

Clients can subscribe to `prana://status`, `prana://explain`,
`prana://daemon/ring`, `prana://daemon/leases` and `prana://history/summary`.
Live notifications use the daemon connection.

The prompts are `diagnose_battery_drain`, `triage_dgpu_wakelock`,
`investigate_thermal_clamp`, `safe_bios_update_plan` and
`post_reboot_firmware_verify`.

</details>

### Allow changes from a trusted client

Adding `--allow-write` after `mcp` in the client's argument list exposes seven
more tools. Only the first two preview changes by default.

| Tool | What happens when called |
| --- | --- |
| `prana_ctl_set` | Previews a setting or power preset. Set `dry_run` to `false` to apply |
| `prana_audio_set` | Previews `music` or `dynamic` speaker tuning. Set `dry_run` to `false` to apply |
| `prana_lease_extend` | Immediately resets the time left on a temporary setting |
| `prana_lease_revert` | Immediately requests restoration of the previous setting |
| `prana_lease_commit` | Ends the lease and keeps the current setting |
| `prana_bundle` | Writes diagnostic files under the user's Prana state directory |
| `prana_reboot_verify` | Saves a snapshot and instructions, even in a dry run. Never registers with Omarchy |

For example, send these arguments to `prana_ctl_set` to preview quiet mode.

```json
{
  "knob": "preset",
  "preset": "quiet",
  "dry_run": true
}
```

For a real change, pass `expect_previous` with the value you just read.
If it differs, stop and check what changed. With `prana_ctl_set` you can
use `verify_seconds` to monitor the result or `lease_ttl_ms` for a temporary
setting. Choose one per request. Review the [permissions and risks](../SECURITY.md)
before enabling writes. The server does not offer a model override or a
firmware write tool.

## Run the daemon

The daemon samples the machine and records history for your user. A new
installation can show zero records in `prana history` until the daemon runs.
Review any existing `~/.config/prana/policies.json` first. Enabled rules can
change settings when the daemon starts.

To try it, run `prana daemon` in one terminal and use a second terminal for
these checks.

```sh
prana daemon ping
prana daemon status
prana daemon ring --limit 5
```

Use `prana daemon shutdown` to request a clean shutdown and restore active
leases. Stop this manual instance before starting a systemd service.

### Start at login with systemd

Preview the user service with `prana daemon unit`. The following commands
install the file for your account and reload the list of services.

```sh
prana setup --components daemon-unit --apply
systemctl --user daemon-reload
```

**Check the executable path before starting the service.** The v0.3.0 unit
runs `/usr/bin/prana daemon`. If you used the README installer, run
`systemctl --user edit prana-daemon.service` and save this override above the
editor's cutoff line. The empty `ExecStart=` clears the original command.

```ini
[Service]
ExecStart=
ExecStart=%h/.local/bin/prana daemon
```

For a different install location, substitute the absolute path to your
binary. Inspect the combined settings with
`systemctl --user cat prana-daemon.service`. Once the path is correct, start
the service and enable it at login.

```sh
systemctl --user enable --now prana-daemon.service
prana daemon status
```

To stop it and disable startup at login, run
`systemctl --user disable --now prana-daemon.service`.

### Samples, sockets and events

By default the daemon keeps 120 samples taken every 2 seconds. Use
`--ring N` and `--interval-ms MS` to change those values, `--max-ticks N` to
limit the run, or `--notify-alerts` to turn on desktop notifications.

The socket defaults to `$XDG_RUNTIME_DIR/prana.sock`. If that directory is
unset, Prana uses its state directory, normally `~/.local/state/prana/`.
Pass the same `--socket PATH` to the daemon and clients if you use a custom
location. Other processes running as your user can also use the socket.

`prana daemon events` follows events until interrupted. To watch charger
changes, use `prana daemon events --filter ac_changed`. The filter accepts
a comma-separated list of event types.

### Temporary changes

A lease records the old setting and requests its restoration when time runs
out. The daemon keeps a recovery log for use after a restart. Check the actual
setting after a failure.

For example, preview `prana ctl preset quiet --dry-run`. If you want to apply
it for 30 seconds, use `prana daemon lease create preset quiet --ttl-ms 30000`.
Creation takes effect immediately. Add `--expect-previous VALUE` to guard
against a change since your preview.

| Syntax | Effect |
| --- | --- |
| `prana daemon lease list` | Show leases and their IDs |
| `prana daemon lease extend ID --ttl-ms MS` | Set a new duration from now |
| `prana daemon lease revert ID` | Restore the previous value now |
| `prana daemon lease commit ID` | Keep the current value and cancel restoration |

### Automatic rules

The daemon reads `$XDG_CONFIG_HOME/prana/policies.json` by default. Use
`--policy-file FILE` to choose another file. Unknown fields are rejected.
Rules can request a notification, diagnostic bundle, preset or individual
control. A cooldown limits repeats. A manual change can cause a rule to yield.

- `prana daemon policy status` shows loaded rules and errors.
- `prana daemon policy dry-run` evaluates loaded rules once. It does not
  suspend the running daemon's normal evaluation.
- `prana daemon policy history` shows recent decisions.
- `prana daemon policy reload` loads the current file into the running daemon.

## Install the agent skill

The [skill](../skill/SKILL.md) tells agents how to investigate a problem and
when to ask for approval. You can use it independently of the MCP server.

The README installer copies only the executable. The published v0.3.0
archive includes older instructions that overstate which tools preview
changes. To use the revised instructions with a per-user install, run this
from the root of a checkout containing this guide. It replaces the skill
file for your user.

```sh
install -Dm644 skill/SKILL.md "$HOME/.local/share/prana/skill/SKILL.md"
```

Preview the link with `prana setup --components skill`. Check which source
Prana found, especially if you also have a system package installed.
If the source and destination look right, run
`prana setup --components skill --apply`. This links the skill at
`~/.agents/skills/prana` without enabling MCP writes.
