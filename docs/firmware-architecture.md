# Firmware Updates Without `fwupd`

`prana` can check for, inspect, download, verify, and stage UEFI/BIOS firmware updates directly from **LVFS** (`https://cdn.fwupd.org/`) and **Lenovo's official catalog** (`https://download.lenovo.com/`) without installing `fwupd`, `innoextract`, `cabextract`, `gcab`, or `7z`.

> [!WARNING]
> Updating BIOS/UEFI firmware always carries a risk of bricking your system if power is lost or the vendor firmware is defective. `prana fw stage` and `prana fw unstage` always default to dry-run. Before passing `--apply`, plug into AC power, verify adequate battery charge, back up important data, and read the vendor's release notes.

## Typical Workflow

```sh
# 1. Check for available updates against your system's UEFI firmware table
prana fw check

# 2. Download and verify the update package (SHA-256 and LVFS signature)
prana fw download [--component GUID]

# 3. Inspect the downloaded file (read-only)
prana fw inspect <FILE>

# 4. Preview staging (dry-run by default)
prana fw stage <FILE>

# 5. Optional: save a pre-reboot snapshot so you can diff after reboot
prana reboot-verify --register

# 6. Stage the firmware capsule for the next reboot (requires root and explicit --apply)
sudo prana fw stage <FILE> --apply
```

If you change your mind before rebooting, unstage cleanly with:

```sh
sudo prana fw unstage --apply
```

## Two Supported Sources

### 1. Direct LVFS (Any UEFI System with ESRT)

Works on any Linux laptop or desktop whose UEFI firmware exposes entries under `/sys/firmware/efi/esrt/entries/*` that match LVFS:

1. **Metadata and signature check (`prana fw check`):** Downloads `firmware.xml.zst` and its `.jcat` signature from `https://cdn.fwupd.org/downloads/` (cached in `$XDG_CACHE_HOME/prana/`), verifies the PKCS#7 signature against the pinned official LVFS CA root using `openssl`, checks SHA-256, decompresses the catalog, and matches entries against your machine's firmware GUIDs and version rules.
2. **Download and inspect (`prana fw download`, `prana fw inspect`):** Downloads the `.cab` archive, verifies its checksum, extracts it safely with `bsdtar`, checks the cabinet's `firmware.jcat` and `firmware.metainfo.xml`, and validates the UEFI capsule header.
3. **Stage (`prana fw stage`):** Runs all safety checks and writes the verified capsule into `<ESP>/EFI/UpdateCapsule/`.

### 2. Lenovo Official Catalog and Insyde Updates

Built for Lenovo laptops whose BIOS updates are hosted on Lenovo's download server (verified end-to-end on the Lenovo Yoga Pro 9 16IMH9, model `83DN`):

1. **Catalog lookup (`prana fw check`):** Looks up `https://download.lenovo.com/catalog/<MTM4>_Win11.xml` using your laptop's 4-character Lenovo model prefix and compares available BIOS revisions and checksums.
2. **Installer inspection (`prana fw inspect`):** Reads 7-Zip SFX `.exe` installers via read-only memory mapping, extracts the payload with `bsdtar`, scans Insyde `isFlashApp` `.fd` images for metadata (`$BVDT`, `$ESRT`, `platform.ini`), and cross-checks firmware GUID and version against your live UEFI ESRT table.
3. **Capsule wrapping:** Prepends a standard 28-byte UEFI capsule header ahead of the unmodified Authenticode-signed `.fd` image before staging.

## Safety Checks and Crash-Safe Staging

Both LVFS and Lenovo updates go through the exact same fail-closed staging pipeline:

1. **Pre-flight checks (all must pass before any write happens):**
   - Matching hardware and UEFI firmware GUID, with strict version checks.
   - Optional `--expected-sha256 HEX` verification on the input file.
   - UEFI firmware reports capsule-on-disk delivery support (`OsIndicationsSupported` bits `0x04` and `0x08`).
   - AC power connected and battery above the required minimum charge.
   - Valid mounted GPT EFI System Partition (ESP) with at least `capsule_size + 64 MiB` of free space.
2. **Compile-time staging guards:** In Blood, the staging permit and staged capsule are linear types, which means the compiler prevents any code path from staging without passing pre-flight checks or leaving a staged file orphaned on error.
3. **Crash-safe write order:**
   - Writes `<ESP>/EFI/UpdateCapsule/prana-<fw_class>.cap` via a temporary file, fsync, atomic rename, and directory sync, then reads the file back from FAT32 and verifies its SHA-256 checksum.
   - Only arms the UEFI `OsIndications` delivery flag after the capsule is verified on disk, reads the variable back to confirm, and rolls back on any error.
   - Tested against simulated power loss at every write, sync, and rename step (`SimDisk`/`SimFs` crash sweeps in the test suite).
4. **Clean unstaging (`prana fw unstage --apply`):** Disarms `OsIndications` first (if no other capsules are staged), deletes `prana-*.cap` and any temporary files, and syncs the directory.

## System Tools Used

`prana` does not implement custom TLS or firmware cryptography. It delegates network, signature, archive, and mount checks to pre-installed host tools behind strict allowlists:

| Task | Host Tool | Guardrails |
| --- | --- | --- |
| HTTPS downloads | `curl` | TLS 1.2+, timeouts, size caps, and URL allowlist (`cdn.fwupd.org`, `download.lenovo.com`) |
| Checksums | `sha256sum` | Verified on downloads and again after writing to the FAT32 ESP |
| LVFS signatures | `openssl cms -verify` | Pinned to the official LVFS CA root certificate |
| Archive extraction | `bsdtar` | Rejects path traversal, symlinks, hardlinks, device nodes, and oversized files |
| ESP checks and efivars | `findmnt`, `lsblk`, `df`, `lsattr`, `chattr` | Verifies GPT ESP mount, free space, and immutable efivar flags |

## Live Hardware Verification

End-to-end UEFI Capsule-on-Disk staging was verified on real hardware (Lenovo Yoga Pro 9 16IMH9 `83DN`):

- Before reboot, `prana reboot-verify --register` saved a baseline snapshot and `sudo prana fw stage <FILE> --apply` staged the update.
- On reboot, UEFI flashed BIOS `NKCN32WW` to `NKCN35WW` and EC `1.29` to `1.30`, recorded `Capsule0000` status `0` (`Success`), removed the capsule file, and cleared `OsIndications`.
- After reboot, `prana diff` confirmed the new BIOS/ESRT versions and noticed that the EC had reset `BAT0/charge_types` back to `Fast`.

## Related Docs

- [CLI Reference](cli-reference.md) for all `prana fw` and `prana reboot-verify` flags
- [udev Rules](udev-rules.md) for non-root `prana ctl` permissions
- [Security Policy](../SECURITY.md) for the full threat model
