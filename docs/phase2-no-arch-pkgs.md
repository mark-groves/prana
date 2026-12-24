# Phase 2 Design Note: Firmware Updates Without Arch Packages

This note documents how `prana` inspects, validates, and (in a future opt-in Phase 2B) can safely stage UEFI firmware updates on the Lenovo Yoga Pro 9 16IMH9 (`83DN`) **without installing any Arch packages** (`fwupd`, `innoextract`, `cabextract`, `gcab`, `7z`, etc.).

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

## Phase 2B (Deferred Until `sudo prana esrt` Output Is Confirmed)

Before implementing any opt-in root staging to `/boot/EFI/UpdateCapsule/` or `OsIndications`:
- Inspect live `sudo prana esrt` output to confirm the SystemFirmware `fw_class` GUID and current `fw_version` / `lowest_supported_fw_version` / `capsule_flags`.
- Decide how `WinNKCN35WW.fd` (Insyde `isFlashApp` PE32+ image rather than raw `EFI_CAPSULE_HEADER`) should be wrapped or delivered safely.
- Never invoke `/home/grovr/omarchy/bin/omarchy-update-firmware` (it runs `omarchy-pkg-add fwupd`).
