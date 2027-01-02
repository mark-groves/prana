# Security policy

## Report a vulnerability

[Report a suspected vulnerability privately on GitHub](https://github.com/mark-groves/prana/security/advisories/new).
Use this route for problems with firmware parsing, package verification,
permissions or disclosure of private data. Keep sensitive details out of
public issues.

Include the Prana version, how you installed it, the affected command and
the smallest example that reproduces the problem. Maintainers aim to
acknowledge reports within 72 hours and coordinate a fix before disclosure.

## Which commands can change my machine?

`prana status`, `doctor`, `explain` and `security` inspect the system without
changing hardware settings. For continuous monitoring, use `prana watch --plain`.
The interactive [dashboard](docs/cli-reference.md#live-dashboard) also has
shortcuts that change power, conservation and audio settings.

| Command | What to expect |
| --- | --- |
| `prana setup` | Preview optional files. `--apply` installs or refreshes user files, leaving administrator steps to you |
| `prana fix` | Preview recommendations. `--apply-safe` can perform several eligible changes without another prompt |
| `prana ctl` setters and `prana profile apply` | Change settings immediately unless you specify `--dry-run` |
| `prana display ac-switch`, `prana hook battery-low` and `prana audio bt codec` | May change the live session. Add `--dry-run` to preview |
| `prana audio set` | May restart audio services and interrupt a call. Preview first or use `--no-restart` to defer a restart |
| `prana fw stage` and `prana fw unstage` | Preview by default. `--apply` changes the pending firmware update |

Check the result of each change. Some operations attempt to restore previous
values when verification fails. If restoration fails, read the actual state
with `prana ctl status` before retrying.

### Administrator access

The optional [udev rules](docs/udev-rules.md) grant **every member of
`wheel`** write access to selected hardware controls without `sudo`. Programs
running under those accounts can also write the controls directly. Review
the generated file before installing it.

The rules for automatic power switching run a command as root. Keep the
executable and its parent directories under administrator control. Never
point a root service or rule at a binary in a user's home directory.

Prana runs in user space. It doesn't install kernel modules or change module
options. It checks the machine model before writing certain Lenovo settings.
`--force` bypasses that check. It does not grant permissions or make a
setting compatible with your hardware.

### Firmware

A failed update can leave a machine unable to boot. Review the vendor's
instructions, back up your files and connect AC power before staging.
[The firmware guide](docs/firmware-architecture.md) explains how to check
a package, preview staging, cancel a pending update and verify the result.

### Agents and background services

The [MCP server](docs/agent-integration.md#allow-changes-from-a-trusted-client)
starts read-only. Only enable `--allow-write` for a client you trust.

- `prana_ctl_set` and `prana_audio_set` preview changes by default.
- Extending, reverting or committing a lease takes effect immediately.
- Bundle and reboot verification tools write files. They can contain
  information about this machine.

The daemon limits its socket to the owning user (mode `0600`) and checks the
connecting user ID. **Any process running as that user** can request readings
and temporary changes. Review automation rules before starting the daemon
or reloading its policy file.

## Sharing diagnostics

Prana filters common identifiers such as hardware serial numbers when
capturing diagnostics. A recording can still reveal the model, kernel and
details of your setup. Regular terminal output may include paths, application
names or command lines.

1. Share only what is needed to reproduce the issue. A short excerpt from
   `prana doctor --only-issues` may be enough.
2. For a trace, run `prana trace audit my-laptop.prana-trace`. Stop if the
   audit fails or reports any hits. The audit covers only the trace. Review the other
   files in a diagnostic bundle separately.
3. Review the text and files you plan to share. Remove personal information
   and secrets. If uncertain, leave the attachment out of a public report.

See [how Prana separates reads and writes](docs/architecture-and-blood.md)
for the implementation and tests.
