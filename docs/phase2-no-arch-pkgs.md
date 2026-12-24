# Phase 2 Design Note: Firmware Updates Without Arch Packages

This note documents how `prana` can safely inspect, validate, and stage UEFI firmware updates on the Lenovo Yoga Pro 9 16IMH9 (`83DN`) **without installing any Arch packages** (`fwupd`, `innoextract`, `cabextract`, `gcab`, `7z`, etc.).

## Verified System Capabilities (2026-12-24)

### Already Installed Tools
- `bsdtar` (`libarchive 3.8.11` built with `archive_read_support_format_cab`, `MSZIP`, and `LZX`)
- `unzip 6.0`, `tar`, `gzip`, `xz`, `zstd`
- `efibootmgr 18`, `bootctl`, `busctl`, `curl`, `openssl`, `jq`, `python3`, `objcopy`, `sbsign`, `sbctl 0.18-2`

### Absent (Must Not Be Installed via Arch Packages)
- `fwupd`, `fwupdmgr`, `innoextract`, `cabextract`, `gcab`, `7z`/`7zz`, `mokutil`, `wine`

### Bootloader & ESP Layout
- Bootloader: **Limine 12.12.0-1** with `ENABLE_UKI=yes` (`CUSTOM_UKI_NAME="omarchy"`).
- ESP (`/boot`): `/dev/nvme0n1p1`, 2.0G `vfat` (1.2G used, **865M free**), mounted `fmask=0077,dmask=0077` (`700 root:root`).
- Secure Boot: `SecureBoot=00` (disabled), `SetupMode=00`.

### UEFI Capsule-on-Disk Support
`OsIndicationsSupported-8be4df61-93ca-11d2-aa0d-00e098032b8c` (`attr=0x06`) reads **`0x7f`**:
- `0x04` `EFI_OS_INDICATIONS_FILE_CAPSULE_DELIVERY_SUPPORTED`: **YES**
- `0x08` `EFI_OS_INDICATIONS_FMP_CAPSULE_SUPPORTED`: **YES**
- `0x10` `EFI_OS_INDICATIONS_CAPSULE_RESULT_VAR_SUPPORTED`: **YES**
- `0x80` JSON capsule delivery: NO

`OsIndications` is currently `0x00` (`attr=0x07`), with no `Capsule*` result variables present yet.

### Why `omarchy update firmware` Is Skipped
`/home/grovr/omarchy/bin/omarchy-update-firmware` unconditionally runs `omarchy-pkg-add fwupd` (plus `fwupd-efi-omarchy-signed` when Secure Boot is enabled) before calling `fwupdmgr`. That violates the zero-Arch-package constraint and should not be invoked by `prana`.

## Planned Pure-Blood Phase 2 Architecture

1. **Archive Extraction (Zero New Packages):**
   - For LVFS `.cab` archives: extract using already-installed `bsdtar` (or an optional pure-Blood CAB/MSZIP reader).
   - For Lenovo `.exe` firmware packages: implement a bounded, pure-Blood Inno Setup offset scanner/extractor in safe Blood (or optionally accept a user-supplied standalone binary outside Arch packages).
2. **Capsule Parsing & Pre-flight Validation (Pure Blood, Read-Only):**
   - Reuse `prana.hw.esrt.EfiGuid.from_bytes_le` to parse `EFI_CAPSULE_HEADER` (mixed-endian UEFI GUID, header size, flags, `CapsuleImageSize`).
   - Match capsule GUID against live root ESRT `fw_class`.
   - Enforce `fw_version > current` and `fw_version >= lowest_supported_fw_version` (prevent unintended downgrades).
   - Verify FMP authentication envelope structure, ESP free space margin (against 865M available on `/boot`), AC adapter online, and battery charge threshold.
3. **Explicit Opt-In Root Staging Step (Never Automatic or Silent):**
   - Copy verified `.cap` file to `/boot/EFI/UpdateCapsule/` (`700 root:root`).
   - Preserve existing `OsIndications` attributes and bits while ORing `0x04` into `OsIndications-8be4df61-93ca-11d2-aa0d-00e098032b8c` (only clearing immutable bit if needed).
   - Verify readback of both the staged capsule file and `OsIndications`.
4. **Post-Reboot Verification:**
   - Extend `prana esrt` / `prana doctor` to read `Capsule0000` / `CapsuleLast` result variables alongside ESRT `last_attempt_status` and `fw_version`.
