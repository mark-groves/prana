# Security Policy

## Reporting a Vulnerability

Please report security issues privately using GitHub Security Advisories for `mark-groves/prana`:
https://github.com/mark-groves/prana/security/advisories/new

Do not open public issues for suspected vulnerabilities involving firmware parsing, privilege boundaries, or package verification.

## Security Boundaries

- **Userspace only:** `prana` does not ship kernel modules, SPI flashers, or modprobe overrides.
- **Zero `unsafe` Blood:** All parsers, probes, controls, MCP server, and daemon code are written in pure safe Blood with explicit bounds and overflow checks, compile-time `prana.sysfs.Read`/`prana.sysfs.Write` capability separation, and linear firmware staging permits (`prana.fw.stage.Permit` / `StagedCapsule`).
- **No unaudited Blood TLS/crypto on firmware paths:** HTTPS fetches and SHA-256 verification delegate to host `curl --proto =https --tlsv1.2` and `sha256sum` behind the `Transport` capability service. Archive extraction delegates to host `bsdtar` with path-traversal, symlink, and size checks.
- **No Arch package installs:** `prana` never invokes `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, or `cabextract`.
- **Fail-closed & read-only by default:** Diagnostic commands are strictly read-only, `fw stage` and `fw unstage` default to dry-run (`--apply` is Tier-2 human-gated), and `prana ctl udev-rules` generates dynamic, device-scoped `90-prana.rules` tailored strictly to discovered hardware. Standard Linux knobs (`platform_profile`, `cpu_epp`, `charge-start-threshold` `0..=99` and `charge-end-threshold` `1..=100` with `start < end` validation, `*:kbd_backlight`, `preset`, `auto-power`) work without `--force`, while IdeaPad ACPI toggles (`conservation`, `camera`, `fn-lock`, `usb-charging`) and `prana ctl charge-type` (`set_charge_type_checked_cap`) enforce the `LENOVO / 83DN` DMI guard unless `--force` is passed.
- **Statically isolated MCP server (`prana mcp`):** Exposes **11** strictly read-only `prana.sysfs.Read` (+ `prana.sysfs.AccessProbe`) tools by default (`prana_status`, `prana_doctor`, `prana_explain`, `prana_esrt`, `prana_ctl_status`, `prana_audio_status`, `prana_gpu_clients`, `prana_thermal`, `prana_omarchy`, `prana_edid`, `prana_tables`) with `@derive(std.JsonSchema)` derived schemas, MCP tool `annotations` (`openWorldHint: false`), strict unknown-field rejection on all tools (plus client-supplied `assets_dir`/`config_dir` refusal), and `StderrWarnLog` routing warnings/errors to `stderr` without polluting JSON-RPC `stdout`. Opt-in Tier-1 write tools (`prana_ctl_set`, `prana_audio_set`) require `--allow-write`, default to `dry_run: true`, enforce `start < end` charge-threshold validation, and return a non-executing `ApprovalPlan` for Tier-2 or `--force` requests.
- **Authenticated local daemon & strict-argv notifications:** `prana daemon` binds a `0600` Unix domain socket with fail-closed `std.sys.Unix.peer` UID verification (refusing to start if its own UID cannot be probed via `Unix.peer`, and rejecting any peer whose credentials are unavailable or whose UID does not match the daemon owner / root) and routes warnings/errors to `stderr` via `StderrWarnLog`. `prana notify` prefers `omarchy-notification-send` and falls back cleanly to `notify-send --` (`--` prevents option injection from title/body, with zero shell interpolation).
