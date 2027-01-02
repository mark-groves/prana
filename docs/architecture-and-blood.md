# Architecture and Why Blood

`prana` is written from scratch in pure safe [Blood](https://github.com/anomalyco/blood) (`v0.0.30`). There are no `unsafe` blocks and no C FFI bindings anywhere in the ~142,600-line codebase, including the binary firmware and hardware table parsers, the interactive terminal dashboard, the MCP server, and the Unix socket daemon.

This page explains what that means in practice for binary size, speed, and safety.

## Measured Footprint and Speed

All numbers below come from the portable Linux `x86_64` release binary (`BLOOD_CPU=generic blood build --opt z --lto thin -o prana`):

| Metric | Measured Result | Details |
| --- | --- | --- |
| Binary size | 5.1 MiB (`5,351,896` bytes) | Single native binary containing the CLI, dashboard, firmware engine, trace tools, MCP server, and daemon |
| Runtime dependencies | `libc.so.6` only | Verified with `ldd`. No Python, Node, JVM, `libssl`, `libzstd`, `libncurses`, or `libcurl` libraries |
| Compile-time sandbox | Zero FFI | `package.blood` pins capabilities to `[.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]` |
| Peak memory (`blood bench`) | 3.0 to 4.1 MiB RSS | 3.0 MiB for binary parsers, 4.1 MiB for full `doctor` and daemon RPC |
| EDID / DisplayID parse | ~145 ns (~1.8 GB/s) | Zero heap allocations |
| SMBIOS table parse | ~210 ns (~1.4 GB/s) | Zero heap allocations |
| Insyde firmware marker scan | ~1.58 µs (~41.5 GB/s) | SIMD (`std.simd.u8x32`) scan |
| Daemon JSON-RPC dispatch | ~1.37 µs (~51 MB/s) | Zero-allocation JSON cursor |
| Trace compression round-trip | ~6.1 µs (~54 MB/s) | Binary packing + pure-std zstd |
| Code safety and lint | 0 `unsafe`, 0 lint, 0 dead code | Strict lexicon lint with zero `@allow` suppressions |
| Automated checks | 762 tests + 12 benchmarks | Covers VM, release, guard, ASan, TSan, and 18 fuzz targets (`--fuzz 100`) |

## How Blood Improves Reliability

### 1. Compiler-enforced read-only isolation

In [src/sysfs.blood](../src/sysfs.blood), hardware filesystem access is split into separate capability services:

- `prana.sysfs.Read` and `prana.sysfs.AccessProbe` (read-only and shareable across worker threads, allowing `doctor`, `status`, and `gpu clients` to probe hardware in parallel).
- `prana.sysfs.Write` (backed by real writes, write-proof `DryRun`, or `Journal` for automatic rollback).

Every diagnostic command and all 20 default MCP tools only receive read-only capabilities. If a code change accidentally tried to write to `/sys` inside a diagnostic probe, it would fail to compile.

Even the interactive full-screen dashboard (`prana watch` in [src/watch/cockpit.blood](../src/watch/cockpit.blood)) works without `ncurses` or FFI, using Blood's standard TTY, poll, signal, and timer APIs with guaranteed terminal restoration on exit.

### 2. Linear types for firmware staging

Firmware staging ([src/fw/stage.blood](../src/fw/stage.blood)) uses linear types (`Permit` and `StagedCapsule`). The compiler guarantees that:

- A capsule cannot be staged unless every pre-flight safety check succeeded and constructed a `Permit`.
- Once staged, a capsule cannot be silently forgotten on an error path without being either committed or rolled back.

### 3. Power-loss crash simulation in the test suite

In [src/fw/stage_tests.blood](../src/fw/stage_tests.blood), the real staging code runs against a simulated disk (`SimDisk` and `SimFs`) that injects power cuts, I/O errors, short writes, and disk-full conditions at every write, fsync, and rename boundary. This verifies that a sudden power loss never leaves UEFI armed to flash an incomplete or unverified capsule.

### 4. Zero-allocation parsers and fuzzing

Binary parsers for untrusted hardware data (EDID 1.4, CEA-861, DisplayID 1.3/2.0, SMBIOS Types 0/1/4/17, and ACPI tables) are verified at compile time with `@budget(max_heap_allocs: 0)` in [src/hw/edid_tests.blood](../src/hw/edid_tests.blood) and [src/hw/tables_tests.blood](../src/hw/tables_tests.blood).

18 property and fuzz targets (`blood test --fuzz 100`) test UEFI capsules, Insyde headers, EDID/DisplayID blocks, SMBIOS/ACPI tables, EFI signature lists, trace archives, udev rule generation, and daemon state transitions.

### 5. Clean multi-vendor hardware discovery

A single-pass inventory scanner ([src/hw/discovery.blood](../src/hw/discovery.blood)) paired with a declarative quirk table ([src/hw/quirks.blood](../src/hw/quirks.blood)) and offline hardware test corpus ([src/hw/corpus_tests.blood](../src/hw/corpus_tests.blood)) supports 15 laptop platform drivers (IdeaPad/Yoga, ThinkPad, Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC, Steam Deck), generic ACPI systems, and desktops without batteries.

### 6. Pragmatic external boundaries

`prana` avoids rolling its own cryptography on firmware paths:

- HTTPS downloads, SHA-256 verification, LVFS PKCS#7 signature checks, and archive extraction delegate to pre-installed host `curl` (TLS 1.2+), `sha256sum`, `openssl` (pinned to the official LVFS CA root), and `bsdtar` behind mockable service interfaces.
- `prana` never invokes package managers (`pacman`, `yay`, `paru`) or external firmware tools (`fwupd`, `innoextract`, `cabextract`, `7z`).
- User setup never writes to `/usr/share/omarchy/` and verifies canonical paths to block symlink escapes.

## Related Docs

- [Security Policy](../SECURITY.md) for the threat model and user risks
- [Firmware Updates](firmware-architecture.md) for the LVFS and Lenovo staging pipelines
- [Contributing](../CONTRIBUTING.md) for running tests, sanitizers, fuzzers, and benchmarks locally
