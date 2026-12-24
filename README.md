# prana

Standalone read-only hardware companion and diagnostics CLI for the **Lenovo Yoga Pro 9 16IMH9** (`LENOVO` / `83DN`) running Omarchy Linux. Written in pure safe **Blood** (zero `unsafe`, zero Arch package dependencies).

## Toolchain & Updates

- **Blood compiler:** `v0.0.21` installed in `~/.blood/toolchains/v0.0.21`, symlinked at `~/.local/bin/blood -> ~/.blood/bin/blood`.
- **Omarchy integration:** `~/.config/omarchy/hooks/post-update.d/blood-update` runs `"$BLOOD_BIN" update </dev/null` during `omarchy update`, skipping cleanly if absent and exiting `0` with a warning on offline/transient failure.
- **Zero Arch packages:** `prana` intentionally never installs or invokes `pacman`/`yay`/`paru`/`fwupd`/`innoextract`/`cabextract` or modifies `/usr/share/omarchy/`.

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
./prana doctor                 # human-readable diagnostics and threshold checks
./prana doctor --json          # structured JSON report
./prana doctor --sysroot DIR   # inspect a snapshot directory instead of /
./prana esrt                   # inspect UEFI ESRT firmware table entries
./prana esrt --json
```

Privileged attributes (ESRT entry files, RAPL `energy_uj`, and `/sys/kernel/debug/pmc_core`) are reported as `needs_root` instead of failing when run unprivileged. Run with `sudo prana doctor` or `sudo prana esrt` to inspect them directly.

Exit codes: `0` for `ok`/`warn`/`needs_root`, `1` for `fail` or I/O errors.

## Roadmap

- **Phase 0 (done):** Blood toolchain install, Omarchy `post-update` hook, `prana.sysfs` abstraction with `MemFs` tests.
- **Phase 1 (done):** Read-only hardware probes (`dmi`, `esrt`, `power`, `gpu`, `audio`, `sleep`), `prana doctor`, `prana esrt`, JSON output, and threshold diagnostics.
- **Phase 2 (planned):** Zero-Arch-package UEFI Capsule-on-Disk inspection and explicit opt-in staging — see [docs/phase2-no-arch-pkgs.md](docs/phase2-no-arch-pkgs.md).
- **Phase 3 (planned):** Explicit opt-in sysfs tuning controls (`conservation_mode`, `platform_profile`, EPP, keyboard backlight) via `prana.sysfs.write_sysfs`.
