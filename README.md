# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)

Standalone hardware companion, diagnostics, opt-in firmware staging, and sysfs control CLI for the **Lenovo Yoga Pro 9 16IMH9** (`LENOVO` / `83DN`) running Omarchy Linux. Written in pure safe **Blood** (zero `unsafe`, zero Arch package dependencies, zero unaudited Blood TLS/crypto).

## Toolchain & Updates

- **Blood compiler:** `v0.0.23` installed in `~/.blood/toolchains/v0.0.23`, symlinked at `~/.local/bin/blood -> ~/.blood/bin/blood`.
- **Omarchy integration:** `~/.config/omarchy/hooks/post-update.d/blood-update` runs `"$BLOOD_BIN" update </dev/null` during `omarchy update`, skipping cleanly if absent and exiting `0` with a warning on offline/transient failure.
- **Zero Arch packages:** `prana` intentionally never installs or invokes `pacman`/`yay`/`paru`/`fwupd`/`innoextract`/`cabextract` or modifies `/usr/share/omarchy/`. Phase 2 uses only already-installed `curl`, `sha256sum`, `bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, and `chattr` behind testable Blood services.

## Build, Test, Lint

```sh
blood check
blood lint
blood test
blood build -o ./prana
```

## Usage

```sh
./prana --help
./prana --version

# Diagnostics & ESRT (read-only)
./prana doctor                         # human-readable diagnostics (incl. UEFI efivars)
./prana doctor --json                  # structured JSON report
./prana doctor --sysroot DIR           # inspect a snapshot directory instead of /
./prana esrt                           # inspect UEFI ESRT firmware table entries
./prana esrt --json
./prana gpu clients                    # list processes holding dGPU DRM / NVIDIA nodes
./prana gpu clients --json
./prana watch                          # live 1s power, fan, preset, and dGPU wake-lock monitor
./prana watch --interval-ms 2000 --count 5 --no-clear
./prana watch --json                   # stream newline-delimited JSON snapshots (NDJSON)

# Firmware (check/inspect/download + dry-run-default ESP staging)
./prana fw check                       # check Lenovo 83DN_Win11.xml catalog (HTTPS + SHA-256)
./prana fw check --json
./prana fw inspect <FILE>              # read-only inspect .exe (7z-SFX), .cab, .fd, or .cap
./prana fw inspect <FILE> --json
./prana fw download [--out DIR]        # download & SHA-256-verify package (default: $XDG_CACHE_HOME/prana/fw or $HOME/.cache/prana/fw)
./prana fw stage <FILE>                # dry-run gate check & capsule plan (default --esp /boot)
./prana fw stage <FILE> --apply        # opt-in: write ESP capsule & arm OsIndications (requires root)
./prana fw unstage                     # dry-run check for staged prana-*.cap files
./prana fw unstage --apply             # opt-in: remove prana-*.cap & clear OsIndications bit 0x04

# Hardware controls (opt-in sysfs writes; pass --dry-run to preview)
./prana ctl status [--json]            # read all knobs, active preset, and write-access status
./prana ctl preset <quiet|balanced|performance>
                                       # set platform_profile + CPU EPP together (fail-closed)
./prana ctl auto-power [--ac PRESET] [--battery PRESET]
                                       # apply AC or battery preset from live power supply state
./prana ctl conservation <on|off>      # battery conservation mode (also accepts 1|0|true|false)
./prana ctl camera <on|off>            # camera power killswitch
./prana ctl fn-lock <on|off>           # Fn-Lock toggle
./prana ctl usb-charging <on|off>      # always-on USB charging
./prana ctl profile <VALUE>            # ACPI platform_profile (validated against choices)
./prana ctl epp <VALUE>                # CPU energy_performance_preference (all CPUs; string or 0..=255)
./prana ctl kbd <LEVEL>                # keyboard backlight brightness (0..=max_brightness)
./prana ctl udev-rules                 # print minimal 90-prana-yoga-83dn.rules to stdout
./prana ctl auto-power-rules [--ac balanced] [--battery quiet]
                                       # print 91-prana-auto-power.rules for AC/battery auto-switching

# Speaker tuning (Lenovo Windows 11 Dolby PipeWire profiles; music / dynamic)
./prana audio status [--json]          # show active Dolby profile, available modes, and 4-amp status
./prana audio set <music|dynamic>      # switch Dolby speaker filter and reload PipeWire/WirePlumber
```

Control write commands accept `--dry-run`, `--force` (override non-`LENOVO / 83DN` DMI guard), `--json`, and `--sysroot DIR`. See [docs/udev-rules.md](docs/udev-rules.md) to optionally allow members of `wheel` to adjust only the seven managed sysfs attributes without `sudo`.

Privileged attributes (ESRT entry files, RAPL `energy_uj`, and `/sys/kernel/debug/pmc_core`) are reported as `needs_root` instead of failing when run unprivileged. Run with `sudo prana doctor`, `sudo prana esrt`, or `sudo prana fw inspect <FILE>` to inspect them directly.

Exit codes: `0` for `ok`/`warn`/`needs_root` (on `doctor`, `esrt`, `fw inspect`), `dry_run_ready`/`staged`/`unstaged`/`nothing_staged`, and successful control actions; `1` for `fail`/`blocked`, `needs_root` on `fw stage`/`unstage`, or command/I/O errors; `2` for invalid CLI arguments or invalid boolean `<STATE>`.

## Verified Live ESRT Target (Yoga Pro 9 16IMH9 / `83DN`)

- `entry3` `[SystemFirmware]`: `be248459-caf2-4b09-af02-69b6a49974c1`, current `0x72055032` (`NKCN32WW`) -> package `$ESRT` `0x72055035` (`NKCN35WW`), `min=0x52430000`, `flags=0x0` (wrapped with `0x00050000` `PERSIST_ACROSS_RESET | INITIATE_RESET`).

## Omarchy Bar Widget

A companion Omarchy shell bar widget (`markgroves.prana`) lives in its own repository at [mark-groves/omarchy-prana](https://github.com/mark-groves/omarchy-prana):

```sh
omarchy plugin add https://github.com/mark-groves/omarchy-prana --enable
omarchy bar put markgroves.prana --before omarchy.power
```

## Roadmap

- **Phase 0 (done):** Blood toolchain install, Omarchy `post-update` hook, `prana.sysfs` abstraction with `MemFs` tests.
- **Phase 1 (done):** Read-only hardware probes (`dmi`, `esrt`, `power`, `gpu`, `audio`, `sleep`), `prana doctor`, `prana esrt`, JSON output, and threshold diagnostics (including intentional TAS2781 `modprobe.d` blacklist and 2-vs-4-amp `2pa-byps.sh` verification).
- **Phase 2A (done, read-only):** `prana.hw.efivars` Capsule-on-Disk probe, `curl`+`sha256sum` Lenovo `83DN` catalog checker (`prana fw check`), pure-Blood UEFI capsule & Insyde SecureFlash `.fd`/7z-SFX parser (`bsdtar`), and read-only preflight inspector (`prana fw inspect`). See [docs/phase2-no-arch-pkgs.md](docs/phase2-no-arch-pkgs.md).
- **Phase 2B (implemented; live reboot flash not yet executed):** Insyde `$ESRT` parsing and live ESRT cross-check, 28-byte `EFI_CAPSULE_HEADER` wrapping, `prana fw download`, and dry-run-default `prana fw stage`/`unstage` with full hard gates and read-back verification. Live `--apply` Capsule-on-Disk reboot flashing has **not** been executed on hardware.
- **Phase 3 (done):** Opt-in sysfs tuning controls (`prana ctl status|preset|auto-power|conservation|camera|fn-lock|usb-charging|profile|epp|kbd|udev-rules|auto-power-rules`), Dolby speaker profile switching (`prana audio status|set`), live wattage & dGPU wake-lock monitor (`prana watch`), minimal udev guide ([docs/udev-rules.md](docs/udev-rules.md)), and dGPU client scanner (`prana gpu clients`).

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
