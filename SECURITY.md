# Security policy

`prana` separates read-only hardware diagnostics, user-level settings, and privileged system operations so you always know what a command can touch before you run it.

## Report a vulnerability

Please [report suspected vulnerabilities privately on GitHub](https://github.com/mark-groves/prana/security/advisories/new). Use private advisories for issues involving firmware parsing, capsule or archive verification, privilege boundaries, or disclosure of private data, and keep sensitive details out of public issues and pull requests.

Include your `prana` version, how you installed it, the affected command, and the smallest reproducer you have. Maintainers aim to acknowledge reports within 72 hours and coordinate a fix before public disclosure.

## Which commands can change your machine

Read-only commands (`prana status`, `doctor`, `explain`, `probe-burst`, `security`, `esrt`, `tables`, `gpu clients`, `display status`, `audio health`, `audio sinks`, `audio bt`, `history`, `timeline list`, `diff`, and `trace replay`) inspect hardware without modifying system settings.

For continuous read-only monitoring, use `prana watch --plain`. The interactive [live dashboard](docs/cli-reference.md#live-dashboard) (`prana watch` in a TTY) binds hotkeys that act immediately:

- `1`, `2`, and `3` switch power presets (`quiet`, `balanced`, `performance`).
- `c` toggles battery conservation on supported machines.
- `a` cycles speaker tuning (refuses unless a restart-free filter unit is installed).
- `s` saves a redacted diagnostic bundle under `$XDG_STATE_HOME/prana/bundles/`.

| Command | Behavior |
| --- | --- |
| `prana setup` | Previews by default. `--apply` writes only user-owned files and never modifies `/etc/udev/rules.d`, `/usr/local/bin`, or `/usr/share/omarchy`. |
| `prana fix` | Previews by default. `--apply-safe` runs eligible safe fixes immediately (limit with `--id`). |
| `prana ctl` setters and `prana profile apply` | Apply hardware settings immediately unless `--dry-run` is passed. |
| `prana display ac-switch`, `prana hook battery-low`, `prana audio bt codec`, `prana notify` | Act on the live session immediately unless `--dry-run` is passed. |
| `prana audio set` | Applies tuning immediately unless `--dry-run` is passed. Restarts PipeWire services unless a restart-free filter unit is installed or `--no-restart` is set. |
| `prana fw stage` and `prana fw unstage` | Preview by default. `--apply` updates `EFI/UpdateCapsule` and the `OsIndications` UEFI variable. |
| `prana reboot-verify` | Always writes a snapshot and `post-reboot.md` into the bundle directory, even with `--dry-run`; `--dry-run` only skips Omarchy `--register`. |

Always check the exit code and post-change readings. Verified writes attempt automatic rollback if a guard trips; if rollback fails, inspect `prana ctl status` before retrying.

## Administrator and udev access

The optional [udev rules](docs/udev-rules.md) (`90-prana.rules`) grant every member of the `wheel` group passwordless write access to selected sysfs controls (`charge_type` is excluded by default). Any process running under a `wheel` account can write those controls directly, so review the generated rules before installing them.

The optional auto-power rule (`91-prana-auto-power.rules`) runs `/usr/local/bin/prana` as root when AC power changes. Keep that binary and its parent directories root-owned and never point a root udev rule or service at an executable inside a user home directory.

`prana` runs entirely in user space and does not install kernel modules or edit `/etc/modprobe.d/`. Five Lenovo-specific controls (`conservation`, `camera`, `fn-lock`, `usb-charging`, and `charge-type`) enforce a `LENOVO / 83DN` model check; `--force` bypasses that check but never grants extra permissions or makes unsupported hardware safe.

## Firmware risks

A failed UEFI firmware update can leave a machine unable to boot. Before running `prana fw stage --apply`, follow your vendor's instructions, back up important data, connect AC power, and review every dry-run preflight gate. See [the firmware architecture guide](docs/firmware-architecture.md) for capsule verification, linear staging permits, rollback, and unstaging.

## MCP server and user daemon trust boundaries

The [MCP server](docs/agent-integration.md#allow-changes-from-a-trusted-client) starts read-only with 20 diagnostic tools and cannot stage firmware or pass `--force`. Enable `--allow-write` only for clients you trust:

- Only `prana_ctl_set` and `prana_audio_set` default to `dry_run: true`.
- `prana_lease_extend`, `prana_lease_revert`, and `prana_lease_commit` act immediately.
- `prana_bundle` and `prana_reboot_verify` write local files immediately under `$XDG_STATE_HOME/prana/bundles/<slug>` (`prana_reboot_verify` never registers with Omarchy).

The user daemon binds its Unix socket (`$XDG_RUNTIME_DIR/prana.sock` or `$XDG_STATE_HOME/prana/prana.sock` inside a mode `0700` directory) and lease write-ahead log (`<socket>.leases`) with mode `0600` and verifies peer credentials. Because any process running as your user can query the socket or request temporary leases, review `$XDG_CONFIG_HOME/prana/policies.json` carefully before starting the daemon or reloading policies.

## Sharing diagnostics

`prana` omits common hardware identifiers by default (GPU UUID, battery serial, DMI serials and UUID, and EDID serial), and `prana passport` adds redaction for MAC addresses, usernames, home paths, EFI X.509 certificates, TPM PCR digests, and Thunderbolt unique IDs, failing closed if its self-check fails. Even so, diagnostic captures can still reveal your laptop model, kernel version, running processes, or file paths.

1. Share only what is needed to reproduce an issue (often `prana doctor --only-issues` is enough).
2. Before sharing a `.prana-trace` file, run `prana trace audit FILE` and verify it exits `0` with zero hits across `serial`, `uuid`, `mac`, `username`, and `secret`.
3. Manually review any terminal output, `passport --markdown` summary, or non-trace files in a diagnostic bundle before posting them publicly.

See [architecture and Blood](docs/architecture-and-blood.md) for how `prana` separates read and write effects, enforces linear firmware permits, and tests safety boundaries offline.
