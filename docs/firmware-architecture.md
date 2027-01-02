# Zero-`fwupd` Firmware Architecture (LVFS & Lenovo UEFI Capsule-on-Disk)

`prana` inspects, verifies, downloads, and stages UEFI firmware updates across both **direct LVFS** (`https://cdn.fwupd.org/`) and **Lenovo's official catalog** (`https://download.lenovo.com/`) without installing `fwupd`, `innoextract`, `cabextract`, `gcab`, or `7z`.

> **Safety reminder:** Updating UEFI/BIOS firmware carries inherent bricking risk on power loss or defective OEM firmware. `prana fw stage` and `prana fw unstage` always default to **dry-run**; `--apply` is strictly **Tier-2 human-gated**. Verify AC power, battery charge, backups, and vendor release notes before passing `--apply`.

---

## Host Tool Reuse & Trust Boundaries

`prana` never uses unaudited Blood TLS or crypto primitives on firmware paths and never installs packages. All external boundaries sit behind mockable capability services:

| Responsibility | Host Tool / Boundary | Guardrails |
| --- | --- | --- |
| HTTPS metadata & package fetch | `curl --proto =https --tlsv1.2 --max-time 120 --max-filesize <cap> -fsSL` | Strict URL allowlist (`https://cdn.fwupd.org/`, `https://download.lenovo.com/`) via `PolicyCurlTransport` |
| Integrity verification | `sha256sum` | Mandatory SHA-256 verification on catalog descriptors, LVFS metadata/cabinets, and post-rename FAT32 capsule read-back |
| LVFS cryptographic signatures | `openssl cms -verify` | Verifies Jcat PKCS#7 (`JCAT_KIND_PKCS7`) signatures against the pinned official LVFS CA root (`LVFS_CA_PEM` in `src/fw/lvfs.blood`) |
| Archive extraction (`.cab`, 7z-SFX `.exe`) | `bsdtar` (`libarchive`) | Rejects path traversal, symlinks, hardlinks, device nodes, and oversized members |
| ESP inspection & efivar arming | `findmnt`, `lsblk`, `df`, `lsattr`, `chattr` (`EspHost`) | Verifies mounted GPT ESP, free-space margin (`capsule_size + 64 MiB`), and immutable efivar attribute handling |

---

## Two Supported Firmware Pipelines

### 1. Generic Direct LVFS Pipeline (`src/fw/lvfs.blood`, `src/fw/capsule.blood`)

Works on any Linux laptop or desktop exposing UEFI ESRT entries (`/sys/firmware/efi/esrt/entries/*`) whose firmware GUIDs appear in LVFS:

1. **Metadata fetch & signature verification (`prana fw check`):**
   - Fetches `firmware.xml.zst` and `firmware.xml.zst.jcat` from `https://cdn.fwupd.org/downloads/` (with local cache reuse under `$XDG_CACHE_HOME/prana/`).
   - Verifies Jcat PKCS#7 signature via `openssl cms -verify` against pinned `LVFS_CA_PEM` and checks SHA-256 before decompressing with pure-`std` `std.compress.zstd`.
   - Matches LVFS `<component type="firmware">` entries against live UEFI ESRT `fw_class` GUIDs, evaluating version requirements (`ge`/`lt`/`eq`) and update protocol (`org.uefi.capsule`).
2. **Cabinet download & inspection (`prana fw download [--component GUID]`, `prana fw inspect <FILE>`):**
   - Downloads the `.cab` archive over `PolicyCurlTransport`, verifies its SHA-256 checksum, extracts via `ArchiveExtractor` (`bsdtar`), parses `firmware.jcat` + `firmware.metainfo.xml`, and parses the payload with the pure-Blood `EFI_CAPSULE_HEADER` / FMP v1–v3 (`MSS1` + PKCS#7) parser (`src/fw/capsule.blood`).
3. **Capsule-on-Disk staging (`prana fw stage <FILE> [--expected-sha256 HEX] [--esp DIR] [--apply]`):**
   - Validates all preflight gates and stages the verified FMP capsule into `<esp>/EFI/UpdateCapsule/` through the linear staging pipeline below.

### 2. Lenovo Official Catalog & Insyde `isFlashApp` Pipeline (`src/fw/catalog.blood`, `src/fw/insyde.blood`)

Designed for Lenovo laptops whose BIOS updates ship on Lenovo's download CDN (end-to-end verified on **Lenovo Yoga Pro 9 16IMH9 (`83DN`)**):

1. **Catalog lookup (`prana fw check`):**
   - Queries `https://download.lenovo.com/catalog/<MTM4>_Win11.xml` (4-character Lenovo MTM prefix derived from DMI, e.g. `83DN_Win11.xml`) and parses the BIOS package descriptor XML (SHA-256 checksum, XMLDSIG metadata, `<_Bios>` eligibility patterns, and revision comparison).
2. **Container & Insyde payload inspection (`prana fw inspect <FILE>`):**
   - Detects 7-Zip SFX `.exe` installers via zero-copy `mmap_ro_os` and extracts the embedded 7z slice with host `bsdtar`.
   - Scans Authenticode-signed Insyde `isFlashApp` PE32+ `.fd` payloads using SIMD `std.simd.u8x32` (`src/fw/insyde.blood`) to parse `$BVDT` metadata, `$ESRT` (`fw_class` GUID + `fw_version`), `$_IFLASH_*` chunks (`_BIOSIMG` / `_FVH`), and `platform.ini` (`BatteryBound`, `viaESP`).
   - Cross-checks `$ESRT` `fw_class` and `fw_version` directly against live UEFI ESRT entries.
3. **Capsule header wrapping (`prana.fw.capsule.wrap_capsule_header`):**
   - Prepends a standard 28-byte `EFI_CAPSULE_HEADER` (`capsule_guid = fw_class`, `header_size = 28`, effective `flags = 0x00050000` `PERSIST_ACROSS_RESET | INITIATE_RESET` when ESRT `capsule_flags == 0`) directly ahead of the unmodified Authenticode-signed `.fd` image, with overflow-checked bounds (`payload.len() <= u32::MAX - 28`).

---

## Linear Typestate & Crash-Safe Staging (`src/fw/stage.blood`)

Both LVFS FMP capsules and Lenovo Insyde capsules flow through the exact same fail-closed staging engine:

1. **Hard preflight gates (all required before a linear `Permit` is constructed):**
   - Matching hardware/ESRT identity (`fw_class` match and strict version progression, plus `LENOVO / 83DN` DMI guard where applicable).
   - Optional operator-pinned `--expected-sha256 HEX` verification on the input file.
   - `OsIndicationsSupported` bits `0x04` (`EFI_OS_INDICATIONS_FILE_CAPSULE_DELIVERY_SUPPORTED`) and `0x08` (`EFI_OS_INDICATIONS_FMP_CAPSULE_SUPPORTED`) present via `src/hw/efivars.blood`.
   - AC mains online, battery charge above minimum threshold (`platform.ini` `BatteryBound` or conservative default), mounted GPT ESP verified via `findmnt`/`lsblk`, and free space `>= capsule_size + 64 MiB`.
2. **Linear typestates (`Permit` → `StagedCapsule`):**
   - Namespace-sealed `linear struct Permit` and `linear struct StagedCapsule` ensure at compile time that no code path can stage without passing preflight gates or drop a staged file without either committing or rolling back.
3. **Durable staging & verification:**
   - Writes `<esp>/EFI/UpdateCapsule/prana-<fw_class>.cap` via `std.sys.AtomicFile.commit_durable_staged` (durable temp write → fsync → atomic rename → parent directory sync) followed by post-rename FAT32 `sha256sum` read-back.
   - Arms `OsIndications` bit `0x04` (`EFI_OS_INDICATIONS_FILE_CAPSULE_DELIVERY`) only **after** durable capsule verification, reads back `OsIndications`, and rolls back on any error.
   - Exhaustively crash-tested in `src/fw/stage_tests.blood` against `std.sim.SimDisk` + `std.sys.SimFs` + `std.sim.sim_fs_cut_sweep()` (power-cut simulation at every write, sync, and rename barrier with `eio_at` / `short_write_at` fault injection).
4. **Clean unstaging (`prana fw unstage [--apply] [--esp DIR]`):**
   - Validates the ESP mount, disarms `OsIndications` first when no unrelated capsules remain, removes `prana-*.cap` and leftover `.prana-*.tmp`, and syncs `EFI/UpdateCapsule`.

---

## Verified Live Hardware Reference (`LENOVO / 83DN`)

End-to-end Capsule-on-Disk staging was verified on real hardware (`Lenovo Yoga Pro 9 16IMH9`, `83DN`) using `prana reboot-verify --register` followed by `sudo prana fw stage <FILE> --apply`:
- On reboot, UEFI flashed BIOS `NKCN32WW` (`0x72055032`) → `NKCN35WW` (`0x72055035`) and EC `1.29` → `1.30`, recorded `Capsule0000` `status_code=0` (`Success`), consumed the capsule cleanly, and disarmed `OsIndications` (`armed=false`).
- Post-reboot `prana diff` verified the new BIOS/ESRT versions and flagged EC `BAT0/charge_types` resetting to `Fast`.

## Related Docs

- [CLI Reference](cli-reference.md) — full `prana fw`, `prana ctl` (including `brightness` and battery charge thresholds), and `prana reboot-verify` syntax.
- [Minimal udev Rules](udev-rules.md) — minimal privilege boundary for opt-in `prana ctl` writes.
- [Security Policy](../SECURITY.md) — full threat model and risk boundaries.
