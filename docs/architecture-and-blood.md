# Architecture and why prana is built in Blood

Linux already exposes rich power, thermal, display, and firmware interfaces under `/sys`, `/proc`, and UEFI variables, yet most hardware utilities either drag in heavy runtime stacks or hide critical writes behind opaque daemons. `prana` takes a different route: it is written in [Blood](https://github.com/anomalyco/blood) `0.0.30` and compiles to a single ~5 MiB native binary whose only hard runtime dependency is `libc.so.6`.

There are zero `unsafe` blocks and zero direct C FFI bindings anywhere in the codebase. Choosing Blood is not a gimmick; its language features map directly to the failure modes that make Linux hardware and firmware tooling brittle:

| Blood feature | What it guarantees for `prana` users |
| --- | --- |
| Algebraic capabilities (`Read`, `AccessProbe`, `Write`) | Diagnostic probes and read-only MCP tools cannot invoke hardware writers at compile time |
| Linear types (`Permit`, `StagedCapsule`) | Firmware staging cannot skip preflight gates or forget to roll back on error |
| Allocation budgets (`@budget(max_heap_allocs: 0)`) | Hot binary parsers (EDID, SMBIOS, ACPI, Insyde, EFI) stay zero-allocation |
| Built-in tape fuzzing (`blood test --fuzz 100`) | 18 property fuzz targets hammer parsers, udev output, and daemon state in CI |

## Portable hardware discovery across 15 OEM backends

`prana` never installs kernel drivers. Instead, it discovers what your running kernel already exposes, checks permissions, and combines live device topology with narrowly scoped model quirks.

`src/hw/discovery.blood` recognizes 15 OEM platform backends plus standard ACPI `platform-profile` and desktop fallbacks:

| Vendor family | Detected kernel interfaces |
| --- | --- |
| Lenovo (IdeaPad/Yoga, ThinkPad, Legion) | `ideapad_acpi`, `thinkpad_acpi`, `legion-laptop`, `lenovo-wmi-other` |
| Mainstream laptops (ASUS, Dell, HP, Acer, LG, Samsung, MSI) | `asus-nb-wmi`, `dell-laptop`, `hp-wmi`, `acer-wmi`, `lg-laptop`, `samsung-galaxybook`, `msi-ec`/`msi-wmi` |
| Linux-first & handheld (Framework, System76, Tuxedo/Clevo, ChromeOS EC, Steam Deck) | `framework_laptop`, `system76_acpi`, `tuxedo_keyboard`/`clevo_acpi`/`uniwill_acpi`, `cros_ec`, `steamdeck` |

Model-specific workarounds live cleanly in `src/hw/quirks.blood` across 6 vendor profiles plus a generic fallback, so an exception for one laptop never hides good data on another. For example, skipping the hanging `acpitz` thermal zone and filtering the DPTF `SEN4` placeholder sentinel apply strictly to the Lenovo Yoga Pro 9 16IMH9 (`83DN`).

- `src/hw/corpus_tests.blood` replays simulated multi-vendor hardware trees (Yoga Pro 9, AMD ThinkPad, Framework Laptop 13, ASUS ROG Zephyrus G14, Dell XPS 15, and a desktop workstation).
- The [Yoga BIOS update log](firmware-architecture.md#live-hardware-verification) documents end-to-end verification on physical hardware. On another model, start with [missing controls and permissions](troubleshooting.md#missing-controls-and-permissions).

## Compile-time read and write isolation

In `src/sysfs.blood`, reading sysfs, checking permissions, and changing settings are separate Blood capabilities checked by the compiler:

| Capability | Permitted operations |
| --- | --- |
| `Read` | Read live `/sys` and `/proc` files or replay recorded `.prana-trace` snapshots |
| `AccessProbe` | Check whether a control path is `writable`, `needs_root`, or `missing` |
| `Write` | Perform mutations through the live, dry-run, or journaled writer |

Diagnostic commands, read-only MCP tools, and background telemetry probes only receive `Read` and `AccessProbe`. They literally cannot call a writer without failing compilation, and multiple probes can share read access in parallel. Interactive mutations in the [live dashboard](cli-reference.md#live-dashboard) flow through a dedicated write path.

When `prana` changes multiple knobs (such as a preset or a `--verify-seconds` guard), a journal records each previous value and restores them in LIFO order if a later step or health check fails. Because a kernel driver can reject a restore or another service can change a knob mid-flight, `prana` always verifies readback and reports any incomplete rollback clearly.

## Firmware staging

Staging a BIOS update crosses two worlds: Linux writes the capsule to the EFI System Partition, and UEFI flashes it on the next boot. A sudden power cut between writing the file and setting `OsIndications` must never leave UEFI armed to flash a half-written image.

In `src/fw/stage.blood`, two linear types make the safe sequence impossible to bypass:

- `Permit` is a sealed linear value minted only when every hard preflight gate passes. Callers must consume it exactly once via `Permit.discard` or `apply_with_permit`.
- `StagedCapsule` is returned once the capsule is synced and renamed on the ESP. Every control-flow path must consume it either via `commit_armed` (only after post-rename SHA-256 and `OsIndications` readback succeed) or `rollback` (deleting the file and disarming the efivar).

In `src/fw/stage_tests.blood`, `SimDisk` and `SimFs` inject simulated power loss, short writes, full disks, and I/O failures across every write, sync, and rename barrier to prove `prana` never leaves an incomplete capsule armed. See [how prana verifies an update](firmware-architecture.md#how-prana-verifies-an-update) for the user workflow and host tools.

## Zero-allocation parsers, capabilities, and fuzzing

`package.blood` explicitly declares the runtime capabilities `prana` can access (`Fs`, `Net`, `Process`, `Env`, `Stdio`, `Clock`, `Scheduler`, `Tty`), while delegating heavy network, signature, and archive tools (`curl`, `openssl`, `sha256sum`, `bsdtar`) to standard host utilities only during firmware operations.

Binary parsers for EDID/DisplayID, SMBIOS, ACPI tables, Insyde firmware markers, and EFI signature lists are guarded by `@budget(max_heap_allocs: 0)` tests to enforce zero heap allocations on hot paths. Alongside unit tests, CI runs 18 tape-based property fuzz targets (`blood test --fuzz 100`) covering:

- Binary parsers: EDID and DisplayID extensions, SMBIOS, ACPI (FADT, BGRT, WSMT, DMAR, IVRS, TPM2), Insyde images and SIMD marker scans, UEFI capsules and FMP headers, EFI GUIDs, and EFI signature lists.
- Formats and safety invariants: compressed trace decoding, multi-vendor topology and adversarial udev-injection safety, and stateful `DaemonCore` lease and threshold model checks under write faults.

## Measurements for v0.3.0

The published Linux x86-64 release binary (`v0.3.0`) is 4,989,000 bytes after extraction, and a local Blood `0.0.30` release build is 5,351,896 bytes. Running `ldd` lists `libc.so.6` as the sole shared library dependency.

```sh
BLOOD_CPU=generic blood build --opt z --lto thin -o prana
blood bench --samples 3 --warmup-ms 20 --min-ms 20
```

The numbers below are in-memory `blood bench` microbenchmarks measured on fixed inputs on an Intel Core Ultra 9 185H running Linux. Real-world commands talking to live kernel drivers, ACPI methods, and hardware sensors take much longer.

| Operation (in-memory microbenchmark) | Median per iteration |
| --- | ---: |
| Parse display EDID data | 143 ns |
| Parse an SMBIOS table | 206 ns |
| Dispatch a daemon request | 1.39 µs |
| Scan for an Insyde firmware marker | 1.65 µs |
| Pack and unpack a compressed trace | 6.34 µs |
| Run `doctor` against an in-memory filesystem | 216 µs |

Want to run the test and fuzz suites locally or add support for your laptop? Check [CONTRIBUTING.md](../CONTRIBUTING.md) or [report a hardware quirk](troubleshooting.md#report-a-hardware-quirk).
