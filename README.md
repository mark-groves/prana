# prana

[![CI](https://github.com/mark-groves/prana/actions/workflows/ci.yml/badge.svg)](https://github.com/mark-groves/prana/actions/workflows/ci.yml)

Standalone read-only hardware companion and diagnostics CLI for the **Lenovo Yoga Pro 9 16IMH9** (`LENOVO` / `83DN`) running Omarchy Linux. Written in pure safe **Blood** (zero `unsafe`, zero Arch package dependencies, zero unaudited Blood TLS/crypto).

## Toolchain & Updates

- **Blood compiler:** `v0.0.21` installed in `~/.blood/toolchains/v0.0.21`, symlinked at `~/.local/bin/blood -> ~/.blood/bin/blood`.
- **Omarchy integration:** `~/.config/omarchy/hooks/post-update.d/blood-update` runs `"$BLOOD_BIN" update </dev/null` during `omarchy update`, skipping cleanly if absent and exiting `0` with a warning on offline/transient failure.
- **Zero Arch packages:** `prana` intentionally never installs or invokes `pacman`/`yay`/`paru`/`fwupd`/`innoextract`/`cabextract` or modifies `/usr/share/omarchy/`. Read-only Phase 2A uses only already-installed `curl`, `sha256sum`, and `bsdtar` behind testable Blood services.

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
./prana doctor                         # human-readable diagnostics (incl. UEFI efivars)
./prana doctor --json                  # structured JSON report
./prana doctor --sysroot DIR           # inspect a snapshot directory instead of /
./prana esrt                           # inspect UEFI ESRT firmware table entries
./prana esrt --json
./prana fw check                       # check Lenovo 83DN_Win11.xml catalog (HTTPS + SHA-256)
./prana fw check --json
./prana fw inspect <FILE>              # read-only inspect .exe (7z-SFX), .cab, .fd, or .cap
./prana fw inspect <FILE> --json
```

Privileged attributes (ESRT entry files, RAPL `energy_uj`, and `/sys/kernel/debug/pmc_core`) are reported as `needs_root` instead of failing when run unprivileged. Run with `sudo prana doctor`, `sudo prana esrt`, or `sudo prana fw inspect <FILE>` to inspect them directly.

Exit codes: `0` for `ok`/`warn`/`needs_root`, `1` for `fail`/`blocked` or I/O errors.

## Roadmap

- **Phase 0 (done):** Blood toolchain install, Omarchy `post-update` hook, `prana.sysfs` abstraction with `MemFs` tests.
- **Phase 1 (done):** Read-only hardware probes (`dmi`, `esrt`, `power`, `gpu`, `audio`, `sleep`), `prana doctor`, `prana esrt`, JSON output, and threshold diagnostics.
- **Phase 2A (done, read-only):** `prana.hw.efivars` Capsule-on-Disk probe, `curl`+`sha256sum` Lenovo `83DN` catalog checker (`prana fw check`), pure-Blood UEFI capsule & Insyde SecureFlash `.fd`/7z-SFX parser (`bsdtar`), and read-only preflight inspector (`prana fw inspect`). See [docs/phase2-no-arch-pkgs.md](docs/phase2-no-arch-pkgs.md).
- **Phase 2B (planned):** Explicit opt-in staging after `sudo ./prana esrt` confirms the SystemFirmware `fw_class` GUID.
- **Phase 3 (planned):** Explicit opt-in sysfs tuning controls (`conservation_mode`, `platform_profile`, EPP, keyboard backlight) via `prana.sysfs.write_sysfs`.

## License

[MIT](LICENSE) — Copyright (c) 2026 Mark Groves.
