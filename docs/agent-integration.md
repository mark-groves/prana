# Agent Integration, MCP Server, and User Daemon

`prana` is designed to work cleanly with scripts and AI coding agents. Every command produces versioned JSON, enforces clear safety tiers, and can be exposed locally through an MCP server and user daemon.

## JSON Output and Exit Codes

Add `--json` (`-j`) to any command to get `schema_version: 2` JSON on `stdout`, including when a command fails:

```json
{
  "schema_version": 2,
  "ok": false,
  "command": "prana ctl preset",
  "error": {
    "code": "STATE_CONFLICT",
    "message": "Previous value did not match expected state",
    "detail": "expected=balanced actual=performance",
    "privilege": null
  }
}
```

Normalized exit codes make scripting predictable:

| Code | Meaning |
| --- | --- |
| `0` | Success (including `warn`, read-only `needs_root`, `dry_run_ready`, `nothing_staged`) |
| `1` | Diagnostic failure, unhealthy audio, verification rollback, refused fix, blocked gate, or I/O error |
| `2` | Invalid flag, argument, value, preset, audio mode, unknown fix ID, or out-of-range level |
| `3` | `needs_root` on a write command |
| `4` | Model guard rejection (`NotTargetModel`) or concurrency conflict (`StateConflict` via `--expect-previous`) |

## Safety Tiers

`prana` divides every operation into three tiers so agents know what is safe to run automatically and what requires a human:

- **Tier 0 (Read-only / observe):** Safe to run anytime without asking. Includes `status`, `doctor`, `explain`, `probe-burst`, `security`, `passport`, `display status`, `audio list|status|sinks|health|bt`, `profile list|show`, `tables`, `esrt`, `gpu clients`, `history`, `timeline`, `snapshot`, `diff`, `bundle`, `trace`, and any `--dry-run` preview.
- **Tier 1 (Reversible controls):** User-owned or `wheel`-writable settings that can be previewed and undone. Includes `ctl` power/brightness/charge controls, restart-free `audio set` and Bluetooth codec switching, `display ac-switch`, `profile apply`, `fix --apply-safe`, `setup --apply` (user files only), and timed daemon leases. Always preview with `--dry-run`, pass `--expect-previous` to avoid races, and use `--verify-seconds` when another daemon might fight the change.
- **Tier 2 (Human-gated):** Never run automatically by `prana mcp`, `prana daemon`, `prana setup --apply`, or `prana fix --apply-safe`. Includes `fw stage --apply`, `fw unstage --apply`, `/etc/udev/rules.d/*`, root `/usr/local/bin/prana`, kernel/modprobe changes, full PipeWire restarts, and `--force` model overrides.

### Useful Commands for Agents

Start with read-only commands to understand the system before proposing any change:

```sh
prana status --json
prana doctor --only-issues --json
prana explain --json
prana probe-burst --seconds 3 --json
prana security --json
prana bundle --out /tmp/prana-incident --json
```

See the [CLI Reference](cli-reference.md) for the full list of commands and flags.

### Requesting Root Approval on Omarchy

If the user explicitly approves a privileged command on an Omarchy desktop, announce it via `omarchy.polkit` before running `pkexec`:

```sh
omarchy-shell omarchy.polkit expect /usr/local/bin/prana "Inspect ESRT and GPU clients"
pkexec /usr/local/bin/prana esrt --json
```

## MCP Server (`prana mcp`)

`prana mcp` runs a local stdio JSON-RPC 2.0 MCP server (supports protocol versions `2024-11-05`, `2025-03-26`, and `2025-06-18`, defaulting to `2025-06-18`). All tool inputs use strict schemas that reject unknown fields, and warnings go to `stderr`.

### Default Mode (Read-Only)

Without flags, `prana mcp` cannot write to hardware. It exposes:

- **20 read-only tools:**
  - Core diagnostics: `prana_status`, `prana_doctor`, `prana_explain`, `prana_probe_burst`, `prana_security`
  - Hardware detail: `prana_thermal`, `prana_gpu_clients`, `prana_edid`, `prana_tables`, `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_omarchy`
  - History, diffs, and planning: `prana_history`, `prana_diff`, `prana_plan_tier2`
  - Daemon inspection: `prana_daemon_status`, `prana_daemon_ring`, `prana_daemon_leases`, `prana_policy_explain`
- **5 subscribable resources** (with live update notifications when connected to the daemon):
  `prana://status`, `prana://explain`, `prana://daemon/ring`, `prana://daemon/leases`, `prana://history/summary`
- **5 guided prompts:**
  `diagnose_battery_drain`, `triage_dgpu_wakelock`, `investigate_thermal_clamp`, `safe_bios_update_plan`, `post_reboot_firmware_verify`

### Opt-In Write Mode (`--allow-write`)

Passing `--allow-write` adds **7 reversible Tier-1 tools** (27 total):

- `prana_ctl_set`: Adjusts any of the 11 standard controls (including screen brightness and presets).
- `prana_audio_set`: Switches between `"music"` and `"dynamic"` modes (use the CLI `prana audio set` for `"off"` or custom presets).
- `prana_lease_extend`, `prana_lease_revert`, `prana_lease_commit`: Manage timed daemon leases.
- `prana_bundle`, `prana_reboot_verify`: Create incident bundles or pre-reboot verification snapshots.

All write tools default to `dry_run: true` and strictly refuse Tier-2 actions or `--force`.

## User Hardware Daemon (`prana daemon`)

The background user daemon listens on a mode-`0600` Unix socket (`$XDG_RUNTIME_DIR/prana.sock`) and verifies the connecting user's UID on every connection.

What it provides:

- **Rolling telemetry buffer:** Keeps recent readings and discrete GPU wakeup events in memory for `prana watch --daemon`, `prana bundle`, and `prana mcp`.
- **Auto-reverting leases:** Temporary Tier-1 setting changes (`create`, `extend`, `revert`, `commit`) backed by a write-ahead log so changes revert safely even after a crash or restart.
- **Declarative policies:** Optional rules in `$XDG_CONFIG_HOME/prana/policies.json` (`status`, `dry-run`, `history`, `reload`) with cooldowns and automatic yielding when a human changes a setting manually.
- **Live event stream:** `prana daemon events [--filter TYPES]` streams NDJSON events as hardware state changes.
- **Systemd user unit:** Run `prana daemon unit` (or `prana setup --apply --components daemon-unit`) to generate a hardened `systemd --user` service.

## Installing the Agent Skill

Install the bundled [SKILL.md](../skill/SKILL.md) as a user symlink so Omarchy updates preserve it:

```sh
prana setup --apply --components skill
# Or manually:
ln -sfn "$PWD/skill" ~/.agents/skills/prana
```

## Related Docs

- [CLI Reference](cli-reference.md) for all command flags
- [Security Policy](../SECURITY.md) for threat model and trust boundaries
- [Architecture & Blood](architecture-and-blood.md) for how compile-time read/write isolation works
