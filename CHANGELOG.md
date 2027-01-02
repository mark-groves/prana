# Changelog

Prana follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2027-01-02

Prana now recognizes more laptop families and can use standard Linux
controls on machines outside the original Lenovo model. Run `prana ctl status`
to see [what your machine supports](docs/troubleshooting.md#missing-controls-and-permissions).

### Added

- `prana watch` opens a [live dashboard](docs/cli-reference.md#live-dashboard)
  in a terminal. You can see trends, inspect a power spike and switch modes
  from the keyboard. Use `--plain` to monitor without control shortcuts.
- [Record a trace](docs/troubleshooting.md#report-a-hardware-quirk) so someone
  else can reproduce a reading offline. Use `prana timeline` to narrow down
  when a problem started or `prana history` to see longer trends.
- `prana passport --markdown` prepares a hardware summary for sharing.
  `prana security` checks boot protections, device isolation and privacy switches.
- [Check for firmware updates](docs/firmware-architecture.md) through the
  Linux Vendor Firmware Service (LVFS) as well as Lenovo's catalog.
- Preview optional integrations with `prana setup` and suggested fixes with
  `prana fix`. [Profiles](docs/cli-reference.md#profiles) group settings you
  use together, such as brightness and power mode for travel.
- Check display modes, change brightness and switch refresh rates on Hyprland.
  The [Omarchy low-battery hook](docs/omarchy-hooks.md) can do this automatically.
- [Audio checks](docs/cli-reference.md#audio) help diagnose missing outputs,
  dropouts and headset mode. You can also select a Bluetooth codec or switch
  off speaker tuning.
- The [user daemon](docs/agent-integration.md#run-the-daemon) supports policies,
  live events and recovery of temporary settings after a crash.
- Releases include shell completions and a manual page. An AUR package recipe,
  a Nix flake and release provenance attestations are available.

### Changed

- `prana probe-burst` now samples CPU idle states, interrupts, wakeups and
  process activity to help explain power use.
- Hardware controls share a verification and rollback mechanism. You can
  request extra monitoring with `--verify-seconds`.
- The MCP server now offers 20 tools by default, seven more with
  `--allow-write`, five resources and five diagnostic prompts.
- Setup looks for packaged agent instructions and suggests device-specific
  udev commands. Hardware probes can run in parallel. Builds use Blood 0.0.30.

### Security

- Generated udev rules validate device names. Setup checks for symlinks that
  lead outside the intended installation directories.
- The dashboard filters terminal control sequences in displayed data.
- Profile files, daemon policies and MCP tool arguments reject unknown fields.

## [0.2.0] - 2026-12-29

- Added `status`, `explain`, `probe-burst` and `watch` for power diagnostics,
  along with versioned JSON reports and consistent exit codes.
- Added snapshots, comparisons, bundles, notifications and post-reboot checks.
- Introduced a local MCP server and a user daemon for recent readings and
  temporary settings.
- Added power presets, charger-based switching, checks for concurrent changes,
  verification and rollback. Added a PipeWire service and optional Omarchy
  hooks and agent instructions.
- Separated hardware reads from writes, added simulated power failures to
  firmware tests and improved the hardware table and firmware parsers.

## [0.1.0] - 2026-12-28

- First release. Check laptop hardware, inspect UEFI resources and find
  processes using the dedicated GPU.
- Added Lenovo `83DN` firmware downloads and capsule staging, hardware
  controls and generated udev rules.

[0.3.0]: https://github.com/mark-groves/prana/releases/tag/v0.3.0
[0.2.0]: https://github.com/mark-groves/prana/tree/v0.2.0
[0.1.0]: https://github.com/mark-groves/prana/tree/v0.1.0
