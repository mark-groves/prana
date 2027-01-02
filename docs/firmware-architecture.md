# Check and stage a firmware update

Prana can look for BIOS and other UEFI updates from Linux without installing
`fwupd`. It can also inspect some Windows installers without running them.
Whether you can install an update depends on the package, your exact model
and the update methods your firmware supports.

**Staging** puts an update on the EFI System Partition for the next boot.
The machine's firmware performs the update when you restart. A successful
staging report tells you the package is ready. Check the result after reboot.

> [!WARNING]
> A failed firmware update can leave the machine unable to boot. Back up
> important files, read the vendor's instructions and release notes, and
> connect reliable AC power. On a laptop, charge the battery first. Never
> interrupt an update in progress.

## Check for an update

```sh
prana fw check
```

Read `Provider`, `Model` and `Current BIOS`. Verify that the model matches
your machine. Check the proposed version and eligibility for each component.
If there is no applicable update, stop here.

- **Linux Vendor Firmware Service (LVFS).** On supported systems, including
  ThinkPads, Prana matches signed catalog data against the entries in the
  UEFI system resource table (ESRT). Run `prana esrt` to see those entries.
- **Lenovo.** Prana looks up the Lenovo catalog for the Yoga Pro 9 16IMH9
  (`83DN`) and selected consumer models. Some models fall back to LVFS.
- **Local capsule only.** Prana has no download provider for this machine.
  Only consider a file supplied by the vendor for your exact model.

If the report says `needs_root`, some firmware information is restricted.
For privileged checks use a trusted, administrator-owned installation of
Prana. The per-user install in the README is intended for unprivileged use.

## Download and inspect the package

If the check identified one applicable update, download it.

```sh
prana fw download
```

For multiple LVFS choices, add `--component` followed by the component
identifier in brackets from `fw check`. Use `--out DIR` to choose a download
directory. The default is `$XDG_CACHE_HOME/prana/fw` or `~/.cache/prana/fw`.

Find the **Path** and **SHA** for the installer or cabinet in the download
report. A Lenovo download can also include a readme. Read that file, then
use the installer's path and digest for the next steps.

Paste the full package path when prompted, without surrounding quotes.
Keep this terminal open for the remaining steps.

```sh
printf 'Package path: ' &&
  IFS= read -r package &&
  prana fw inspect "${package:?Enter the package path}"
```

Inspection accepts supported Lenovo `.exe` installers, LVFS `.cab` files,
Insyde `.fd` images and UEFI `.cap` files. For a local package, use the digest
from a trusted vendor source. A checksum calculated from an unknown file
alone cannot establish where it came from.

## Preview staging

If the package matches your model and the version you expect, run the
preview in the same terminal. Paste the expected SHA-256 digest when prompted.

```sh
printf 'Expected SHA-256: ' &&
  IFS= read -r digest &&
  prana fw stage "${package:?Enter the package path}" \
    --expected-sha256 "${digest:?Enter the expected SHA-256}"
```

The preview checks the file without scheduling an update. Look at the
reported component, version, target partition and final `Verdict`.

| Verdict | What to do |
| --- | --- |
| `dry_run_ready` | Review the package and all checks before deciding whether to stage |
| `needs_root` | Repeat the preview with an administrator-owned binary and elevated access |
| `blocked` | Stop and address the failed check. Do not try to bypass it |

If Prana cannot find the mounted EFI System Partition, supply its verified
mount point with `--esp DIR`. Use the same partition for preview, staging
and cancellation.

## Save a baseline

Before staging, you can save current readings in a new directory so you can
check what changed after the restart.

```sh
prana reboot-verify --bundle "$HOME/prana-before-reboot"
```

This creates `pre-reboot-snapshot/` and `post-reboot.md` inside the directory.
On Omarchy, add `--register` to schedule the instructions with
`omarchy agent resume`. Even with `--dry-run` Prana writes the files. That flag
skips registration.

## Stage for the next boot

**This step changes the next boot.** Continue only after a `dry_run_ready`
preview. Use a trusted root-owned executable and repeat the same arguments,
including the expected digest. The example assumes the system installation
is at `/usr/bin/prana` and the partition was detected automatically.

```sh
sudo /usr/bin/prana fw stage "${package:?Enter the package path}" \
  --expected-sha256 "${digest:?Enter the expected SHA-256}" --apply
```

Check for `staged` and `armed=true`. If Prana reports an error, review the
reported state before restarting. When ready, restart on AC power and allow
the vendor update process to finish.

### Cancel before restarting

Run `prana fw unstage` first to inspect pending files. If you decide to cancel
a staged update, use `sudo /usr/bin/prana fw unstage --apply` with the same
installation and partition. Confirm the result with `prana fw unstage`.
Cancellation removes pending Prana capsules. It cannot undo an update the
firmware has already installed.

## Check the result after restarting

If you saved a baseline, compare it with the running system. Then check the
firmware's update report and look for any remaining capsules.

```sh
prana diff "$HOME/prana-before-reboot/pre-reboot-snapshot" /
prana esrt
prana fw unstage
```

Check the new version and last update status. Review any changes to charging
or power settings. If a capsule remains pending, investigate before trying
again. The last command is a preview.

### Live hardware verification

On a Lenovo Yoga Pro 9 16IMH9 (`83DN`), the BIOS changed from `NKCN32WW` to
`NKCN35WW` and the embedded controller from 1.29 to 1.30. UEFI reported
`Capsule0000` status `0` (success), consumed the file and cleared the delivery
flag. The comparison also caught a side effect. The controller had reset the
battery charging mode to `Fast`.

## How Prana verifies an update

Prana uses host tools for the steps below. You only need the tools for the
operations you use.

| Task | Tools |
| --- | --- |
| Download metadata and packages over HTTPS | `curl` |
| Verify file digests | `sha256sum` |
| Verify LVFS metadata signatures | `openssl` |
| Extract supported archives | `bsdtar` |
| Check the partition, free space and EFI variables | `findmnt`, `lsblk`, `df`, `lsattr`, `chattr` |

### Where the package comes from

For LVFS, Prana verifies the catalog's PKCS#7 signature against a pinned
certificate. It matches the firmware identifiers in the catalog against the
ones your machine reports, then checks the cabinet's SHA-256 digest.
During inspection, it checks the package requirements in `firmware.metainfo.xml`
and looks for a matching payload entry in `firmware.jcat`.

For Lenovo, Prana uses the model prefix to look up the vendor's catalog and
checks the installer against the advertised hash. It can extract a supported
Insyde image from a Windows installer and check its embedded model and
version information. When the payload needs a UEFI capsule header, Prana
adds one and leaves the original image intact.

### What gets written

Before writing, Prana checks the component identifier and version, capsule
delivery support, power, battery charge where applicable, and the mounted
EFI System Partition. It requires space for the capsule plus 64 MiB.

Prana writes a temporary file under `EFI/UpdateCapsule/`, syncs it and
renames it to `prana-<fw_class>.cap`. It reads back the file and checks the
digest before setting the UEFI `OsIndications` delivery flag. When
canceling, it checks for other pending capsules before clearing that flag.
See [how staging is tested](architecture-and-blood.md#firmware-staging).
