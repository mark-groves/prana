# Phase 2 Design Note: Firmware Updates Without Arch Packages

This note documents how `prana` inspects, validates, downloads, and stages UEFI firmware updates on the Lenovo Yoga Pro 9 16IMH9 (`83DN`) **without installing any Arch packages** (`fwupd`, `innoextract`, `cabextract`, `gcab`, `7z`, etc.).

## Verified System Capabilities (2026-12-24)

### Already Installed Tools
- `bsdtar` (`libarchive 3.8.11` built with `archive_read_support_format_cab`, `MSZIP`, `LZX`, and `7z`)
- `curl`, `sha256sum`, `openssl`, `unzip 6.0`, `tar`, `gzip`, `xz`, `zstd`
- `efibootmgr 18`, `bootctl`, `busctl`, `jq`, `python3`, `objcopy`, `sbsign`, `sbctl 0.18-2`

### Absent (Must Not Be Installed via Arch Packages)
- `fwupd`, `fwupdmgr`, `innoextract`, `cabextract`, `gcab`, `7z`/`7zz`, `mokutil`, `wine`

### Bootloader & ESP Layout
- Bootloader: **Limine 12.12.0-1** with `ENABLE_UKI=yes` (`CUSTOM_UKI_NAME="omarchy"`).
- ESP (`/boot`): `/dev/nvme0n1p1`, 2.0G `vfat` (1.2G used, **865M free**), mounted `fmask=0077,dmask=0077` (`700 root:root`).
- Secure Boot: `SecureBoot=00` (disabled), `SetupMode=00`.

### UEFI Capsule-on-Disk Support (World-Readable Efivars)
- `/sys/firmware/efi/efivars/OsIndicationsSupported-8be4df61-93ca-11d2-aa0d-00e098032b8c`: `attr=0x06`, value **`0x7f`**:
  - `0x04` `EFI_OS_INDICATIONS_FILE_CAPSULE_DELIVERY_SUPPORTED`: **YES**
  - `0x08` `EFI_OS_INDICATIONS_FMP_CAPSULE_SUPPORTED`: **YES**
  - `0x10` `EFI_OS_INDICATIONS_CAPSULE_RESULT_VAR_SUPPORTED`: **YES**
  - `0x80` JSON capsule delivery: NO
- `/sys/firmware/efi/efivars/OsIndications-8be4df61-93ca-11d2-aa0d-00e098032b8c`: `attr=0x07`, value `0x00` (unarmed).
- Capsule result variables (`39b68c46-f7fb-441b-b6ec-16b0f69821f3`): `CapsuleLast` and `CapsuleXXXX` parsed by `prana.hw.efivars`.

## Verified Lenovo `83DN` Catalog & Real Package Structure (2026-12-24)

1. **Official Catalog Endpoint (HTTPS, no WAF block):**
   - `https://download.lenovo.com/catalog/83DN_Win11.xml` (UTF-8 with optional BOM) returns 23 `<package>` entries including `BIOS UEFI`.
   - BIOS entry points to `https://download.lenovo.com/consumer/mobiles/nkcn35ww_2_.xml` with a SHA-256 checksum verified by `sha256sum`.
   - Note: `pcsupport.lenovo.com/us/en/api/v4/downloads/drivers` returns HTTP 403 behind Akamai WAF; `download.lenovo.com/catalog/83DN_Win11.xml` is the canonical endpoint.
2. **Real `nkcn35ww.exe` Container Format:**
   - **7-Zip SFX** (NOT Inno Setup): PE stub + `;!@Install@!UTF-8!\r\nRunProgram="H2OFFT-W.exe -sfx7z %%S "...` + `7z\xbc\xaf\x27\x1c` archive at `0x25a6a`.
   - Host `bsdtar` extracts the 7z slice directly (zero new packages).
3. **Real `WinNKCN35WW.fd` Format:**
   - **Insyde `isFlashApp` Authenticode-signed PE32+ x64 UEFI Application** (`machine=0x8664`, `subsystem=10 EFI_APPLICATION`, PE Security Directory cert table at end of file).
   - It does **not** start with a raw `EFI_CAPSULE_HEADER`.
   - Embeds `$BVDT` metadata (`NKCN35WW`, `Yoga Pro 9 16IMH9`, `05.53.41`) and `$_IFLASH_*` chunks (`_DRV_IMG`, `_BIOSIMG` containing UEFI `_FVH` at `+0x28`, `_INI_IMG`, `_BIOSCER`, `_ME_IMG_`, `_OEM_ID_`).
   - Companion `platform.ini` specifies `[AC_Adapter] BatteryBound=30` and `[SecureUpdate] viaESP=3`.

## Phase 2A Implemented (Strictly Read-Only)

- `prana.hw.efivars`: reads `OsIndicationsSupported`, `OsIndications`, `CapsuleLast`, and `CapsuleXXXX` result vars (integrated into `prana doctor`).
- `prana.fw.transport`: `Transport` capability service backed by `curl --proto =https --tlsv1.2` + `sha256sum` (never uses unaudited Blood `pkg/tls` or `std.crypto`). Strict allowlist for `https://download.lenovo.com/`.
- `prana.fw.catalog`: parses `83DN_Win11.xml` and BIOS package descriptor XML (with XMLDSIG metadata, `<_Bios>` eligibility patterns, and `NKCNxxWW` revision comparison).
- `prana.fw.capsule`: pure-Blood `EFI_CAPSULE_HEADER` and FMP v1/v2/v3 + PKCS#7 + `MSS1` payload parser with overflow-safe bounds checks and `std.Tape` property tests.
- `prana.fw.insyde`: pure-Blood 7z-SFX detector, Insyde `isFlashApp` PE32+ / `$BVDT` / `$_IFLASH_*` / `_FVH` scanner, and `platform.ini` parser with `std.Tape` property tests.
- `prana.fw.inspect`: `ArchiveExtractor` service backed by host `bsdtar` (rejecting path traversal, symlinks, and oversized members) plus read-only preflight checks.
- CLI: `prana fw check [--json] [--sysroot DIR]` and `prana fw inspect <FILE> [--json] [--sysroot DIR]`.

## Verified Live ESRT & `$ESRT` Match (2026-12-24)

Live `sudo prana esrt` reported 14/14 readable entries prior to the update, all `last_attempt_status=Success`:
- `entry3` `[SystemFirmware]`: `be248459-caf2-4b09-af02-69b6a49974c1`, `ver=0x72055032` (`1912950834`, BCD `32` = `NKCN32WW`), `min=0x52430000` (`1380122624`), `flags=0x00000000`.
- `entry6` `[DeviceFirmware]`: `993bd1ce-03d4-7747-8565-7ebb67b714fe`, `ver=0x72055032`, `min=0x52430000`, `flags=0x00000000`.
- Inside `WinNKCN35WW.fd` at offset `0x6d0d14` (within `$BVDT..$ENDOFBVDT`), the `$ESRT` record carries `fw_version=0x72055035` (`NKCN35WW`) and mixed-endian `EfiGuid` `be248459-caf2-4b09-af02-69b6a49974c1`.
- For UEFI Capsule-on-Disk, `prana.fw.capsule.wrap_capsule_header` prepends a standard 28-byte `EFI_CAPSULE_HEADER` (`capsule_guid = be248459-caf2-4b09-af02-69b6a49974c1`, `header_size = 28`, effective `flags = 0x00050000` `PERSIST_ACROSS_RESET | INITIATE_RESET` when ESRT `capsule_flags == 0`, `capsule_image_size = 28 + payload.len()`) directly ahead of the unmodified Authenticode-signed `WinNKCN35WW.fd`.

## Phase 2B Implemented & Live-Verified (2026-12-29)

- `prana.fw.insyde`: parses `$ESRT` (`fw_version`, `fw_class`) inside `$BVDT..$ENDOFBVDT` into `BvdtInfo`.
- `prana.fw.capsule`: adds `wrap_capsule_header` with overflow bounds check (`payload.len() <= u32::MAX - 28`) and `std.Tape` round-trip tests.
- `prana.fw.transport`: extends `Transport` with `download_verified_file` (`curl --proto =https --tlsv1.2 --max-time 120 --max-filesize <max_bytes> -fsSL` + `sha256sum` + atomic move; reuses existing file if SHA-256 already matches).
- `prana.fw.inspect`: adds `inspect_and_load_file` and cross-checks Insyde `$ESRT` `fw_class` + `fw_version` against live ESRT (`esrt_match`, `esrt_version`, `needs_root`).
- `prana.fw.download`: downloads and SHA-256-verifies both installer and readme into `<out_dir>/<version>/` (`prana fw download [--out DIR] [--json] [--sysroot DIR]`).
- `prana.fw.stage`: adds `EspHost` (`LiveEspHost` backed by `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`), `stage_firmware` (all hard gates including DMI, mounted GPT ESP verification, live ESRT match, strict version, `OsIndicationsSupported` `0x04|0x08`, AC online, battery bound, ESP free space `capsule_size + 64 MiB`; dry-run default; `--apply` stages `.tmp` -> hash -> rename -> re-hash to `<esp>/EFI/UpdateCapsule/prana-<fw_class>.cap` and arms `OsIndications` bit `0x04` with read-back check and rollback on post-rename failure), and `unstage_firmware` (`prana fw unstage [--apply] [--esp DIR] [--json] [--sysroot DIR]`, validating the ESP mount, disarming `OsIndications` first when no unrelated files remain, cleaning `prana-*.cap` and leftover `.prana-*.tmp`, and syncing `EFI/UpdateCapsule`).
- **Live verification record (2026-12-29):** Executed end-to-end on real hardware (`LENOVO` / `83DN`) via `prana reboot-verify --register` + `sudo prana fw stage --apply`. On reboot, UEFI flashed BIOS `NKCN32WW` (`0x72055032`) → **`NKCN35WW`** (`0x72055035`) and EC `1.29` → **`1.30`**, recorded `Capsule0000` `status_code=0` (`Success`), consumed the capsule cleanly, and disarmed `OsIndications` (`armed=false`). Post-reboot `prana diff` and `omarchy agent resume` confirmed clean recovery and flagged EC `BAT0/charge_types` resetting to `Fast`. Never invoke `omarchy-update-firmware` (it installs `fwupd` via `omarchy-pkg-add`).

## Related Companion Docs (Phase 3 Implemented)

- Opt-in sysfs controls (`prana ctl status|conservation|camera|fn-lock|usb-charging|profile|epp|kbd|preset|auto-power|charge-type|charge-start-threshold|charge-end-threshold|udev-rules|auto-power-rules`) and dGPU client scanner (`prana gpu clients`) are implemented; see [udev-rules.md](udev-rules.md) for the minimal privilege boundary.
