# Check and stage a firmware update

Updating a laptop BIOS from Linux usually means either installing the full `fwupd` stack or keeping a Windows partition around just for vendor `.exe` installers. With `prana`, you can check catalogs, inspect Lenovo Windows installers or LVFS `.cab` archives, verify cryptographic signatures and checksums, and stage a UEFI capsule straight from a single command-line binary.

Staging places the verified update capsule on your EFI System Partition (ESP) and tells UEFI to install it on the next boot. Linux handles the download, verification, and staging; your machine's firmware performs the actual flash after you restart.

> [!WARNING]
> A failed firmware update can prevent your machine from booting. Back up important files, read the vendor's release notes, plug into reliable AC power, and make sure a laptop battery is well charged before restarting. Never interrupt a firmware update once it begins.

## Check for an update

Start by checking which firmware provider matches your hardware and whether a newer BIOS or UEFI component is available:

```sh
prana fw check
```

Verify that `Provider`, `Model`, and `Current BIOS` match your machine, then check the proposed version and eligibility for each listed component. If nothing newer applies, stop here.

`prana` selects one of three providers automatically:

- **LVFS (`lvfs_generic`).** On supported systems such as ThinkPads, Framework, and Dell laptops, `prana` downloads the signed LVFS catalog (cached for 4 hours in `$XDG_CACHE_HOME/prana/lvfs`) and matches entries against your machine's UEFI System Resource Table (ESRT). Run `prana esrt` to inspect those table entries directly.
- **Lenovo catalog (`lenovo_83dn` / `lenovo_catalog`).** For the Lenovo Yoga Pro 9 16IMH9 (`83DN`) and supported Lenovo consumer models, `prana` checks the vendor's `<MTM4>_Win11.xml` catalog. Unsupported Lenovo models fall back to LVFS or local capsule mode.
- **Local capsule only (`local_capsule_only`).** When no online catalog applies, `prana` makes zero network requests and lets you inspect and stage a vendor-supplied capsule file locally.

If `fw check` reports `needs_root`, some firmware metadata is restricted to root. Re-run privileged firmware commands using a trusted, root-owned system binary (such as `/usr/bin/prana`) rather than a user-writable copy in `$HOME`.

## Download and inspect the package

When `fw check` finds an applicable update, download it:

```sh
prana fw download
```

If LVFS lists multiple components, select one with `--component <GUID>` using the component identifier from `fw check`. Pass `--out <DIR>` to change the download directory (default: `$XDG_CACHE_HOME/prana/fw` or `~/.cache/prana/fw`).

Note the downloaded file path and SHA-256 digest in the report. Lenovo downloads may also fetch a vendor readme; read it before continuing. Then inspect the package without modifying anything:

```sh
prana fw inspect ~/.cache/prana/fw/update.cab
```

`prana fw inspect` understands LVFS `.cab` archives, supported Lenovo `.exe` installers (extracting embedded Insyde images without executing anything), raw Insyde `.fd` images, and UEFI `.cap` files. For a manually downloaded local file, always take the expected SHA-256 digest from the vendor's official page rather than hashing an unverified file.

## Preview staging

Before touching the ESP or EFI variables, run `prana fw stage` in its default read-only preview mode with the expected SHA-256 digest:

```sh
prana fw stage ~/.cache/prana/fw/update.cab \
  --expected-sha256 <SHA256>
```

Check the target component, version jump, detected ESP mount point, and final `Verdict`:

| Verdict | What it means |
| --- | --- |
| `dry_run_ready` | Every preflight gate passed; safe to review and proceed to `--apply` |
| `needs_root` | Repeat the preview with `sudo` and a root-owned `prana` binary |
| `blocked` | One or more safety gates failed; fix the cause instead of trying to bypass it |

`prana` auto-discovers mounted ESPs at `/boot`, `/efi`, and `/boot/efi`. If yours is mounted elsewhere, pass `--esp <DIR>` consistently across preview, staging, and cancellation.

## Save a baseline

Before staging an update, capture a pre-reboot hardware snapshot so you can spot every firmware, EC, or power-setting change after the flash:

```sh
prana reboot-verify --bundle "$HOME/prana-before-reboot"
```

This creates `pre-reboot-snapshot/` and a post-reboot checklist at `post-reboot.md` inside that directory. On Omarchy, add `--register` to queue the checklist with `omarchy agent resume`. Note that `--dry-run` still writes the snapshot and checklist files; it only skips registering with Omarchy.

## Stage for the next boot

Continue only after a `dry_run_ready` preview. Run `--apply` with a trusted, root-owned binary and the exact same file path and SHA-256 digest:

```sh
sudo /usr/bin/prana fw stage ~/.cache/prana/fw/update.cab \
  --expected-sha256 <SHA256> --apply
```

Confirm the output reports `staged` and `armed=true`. If `prana` reports an error, inspect the reported state before rebooting. Once armed, reboot on AC power and let the vendor firmware screen finish uninterrupted.

### Cancel before restarting

If you change your mind before rebooting, preview pending staged capsules first, then unstage with the same root-owned binary:

```sh
prana fw unstage
sudo /usr/bin/prana fw unstage --apply
prana fw unstage
```

Cancellation disarms the UEFI delivery flag (unless unrelated non-`prana` capsules are also pending in `EFI/UpdateCapsule/`) and removes `prana-*.cap` files. It only cancels pending updates; it cannot roll back firmware that has already flashed.

## Check the result after restarting

Once Linux boots back up, compare the live machine against your pre-reboot baseline, inspect the ESRT status, and verify no staged capsules remain:

```sh
prana diff "$HOME/prana-before-reboot/pre-reboot-snapshot" /
prana esrt
prana fw unstage
```

Confirm the new firmware version, check that the last update status succeeded, and review any settings that reset during the flash. The final `prana fw unstage` call is a read-only check that confirms `EFI/UpdateCapsule/` is clean.

### Live hardware verification

This full workflow was verified end-to-end on a Lenovo Yoga Pro 9 16IMH9 (`83DN`). The update moved the BIOS from `NKCN32WW` to `NKCN35WW` and the embedded controller from `1.29` to `1.30`. After reboot, UEFI reported `Capsule0000` status `0` (success), consumed the staged capsule, and cleared the `OsIndications` delivery flag. Running `prana diff` also caught a real firmware side effect: the EC update had reset the battery charging mode back to `Fast`.

## How prana verifies an update

`prana` keeps its own binary small and dependency-free by calling standard host utilities only when you run firmware commands:

| Task | Host tools |
| --- | --- |
| HTTPS catalog and package downloads (allowlisted prefixes, max 3 redirects) | `curl` |
| SHA-256 verification of archives and staged capsules | `sha256sum` |
| PKCS#7 signature checks on LVFS metadata against the embedded LVFS CA | `openssl` |
| Bounded two-pass extraction of `.cab` and Lenovo `.exe` archives | `bsdtar` |
| ESP filesystem/GPT GUID validation, free space checks, and efivar attributes | `findmnt`, `lsblk`, `df`, `lsattr`, `chattr` |

### Provider and package validation

For LVFS packages, `prana` verifies the catalog's PKCS#7 signature with `openssl cms -verify` pinned solely to its embedded LVFS certificate, checks the downloaded `.cab` SHA-256 digest, validates `firmware.metainfo.xml` requirements and `org.uefi.capsule` protocol, and confirms the payload entry in `firmware.jcat`.

For Lenovo packages, `prana` validates the installer hash against the vendor catalog, extracts supported Insyde payloads with traversal and symlink checks, and verifies embedded model (BVDT) and version metadata. If a raw payload needs a UEFI capsule header, `prana` wraps it without altering the underlying image.

### Preflight gates and crash-safe staging order

Every hard preflight gate must report `ok` before `prana` will arm an update: model match, verified FAT/GPT ESP mount, ESRT component match, strictly newer monotonic version, `OsIndicationsSupported` capsule-on-disk bits (`0x04` and `0x08`), AC power online, battery above the firmware's minimum threshold (from `platform.ini` or default 30%; desktops are exempt), free ESP space covering the capsule plus a 64 MiB safety margin, valid `OsIndications` state, and the expected SHA-256 digest.

During `--apply`, `prana` follows a strict crash-safe sequence:

1. Write the capsule to a temporary file inside `EFI/UpdateCapsule/` on the ESP, flush it to stable storage, and close it.
2. Atomically rename the file to `prana-<fw_class>.cap` and sync the directory.
3. Re-read the renamed file on the FAT32 ESP and verify both its size and SHA-256 digest.
4. Only after readback succeeds, set `OsIndications` bit `0x04` (clearing the efivar immutable flag first if needed) and read the variable back to confirm it armed cleanly.

If any step fails, `prana` rolls back the staged file and disarms `OsIndications`. See [firmware staging internals](architecture-and-blood.md#firmware-staging) for how linear types and simulated power-loss tests enforce this sequence.
