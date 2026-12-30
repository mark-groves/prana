# Why Blood? Performance & Safety Architecture

`prana` is written from scratch in pure safe **[Blood](https://github.com/anomalyco/blood)** (`v0.0.27`) — **~38,000 lines of Blood with zero `unsafe` blocks** across the entire codebase, including raw binary firmware parsers, sysfs controls, a stdio MCP server, and a Unix-socket daemon.

This document explains the concrete engineering advantages Blood brings to Linux hardware tooling, backed by live measurements on the Lenovo Yoga Pro 9 16IMH9 (`83DN`).

---

## Measured Footprint & Performance

Measured on the release binary built with `blood build --opt z -o prana` (Blood `0.0.26`, Linux `x86_64`; binary size and `libc.so.6`-only `ldd` re-verified on Blood `0.0.27`):

| Metric | Measured Value | Notes |
| --- | --- | --- |
| **Binary size** | **2.6 MB** | Single self-contained native executable (CLI + parsers + causal engine + zstd FlightRecorder + MCP server + Unix daemon) |
| **Shared library dependencies** | **`libc.so.6` only** | Verified with `ldd` — no Python, Node, JVM, `libssl`, `libzstd`, or `libcurl` runtime dependencies |
| **Resident memory (`VmRSS`)** | **~4.3 MB** | Measured via `/proc/<pid>/status` during live `prana watch` |
| **Private heap + stack (`RssAnon`)** | **~276 KB** | Over 90% of `VmRSS` is shared read-only libc/binary pages |
| **Zero-alloc binary parser (`prana tables --json`)** | **~0.7 ms** median | Parses raw SMBIOS & ACPI tables with zero heap allocations |
| **Fast status probes (`prana audio status --json`)** | **~0.9 ms** median | Sub-millisecond startup and probe |
| **Control probe (`prana ctl status --json`)** | **~4.4 ms** median | Reads all knobs and write-access bits across CPUs and platform devices |
| **Full atomic snapshot (`prana status --json`)** | **~38 ms** median | Reads power, thermals, fans, dGPU, audio, profile drift, controls, and issues in one call |
| **`unsafe` blocks in `src/`** | **0** | Pure safe Blood end-to-end |
| **Automated verification** | **228 tests (including 9 fuzzers)** | Unit tests, `SimDisk` crash-barrier sweeps, and `std.Tape` property fuzzers |

---

## Five Things Blood Lets `prana` Do That Are Hard Elsewhere

### 1. Read-Only Mode Enforced by the Compiler (`needs { ... }`)

In most languages (C, Go, Python, Rust), "this command is read-only" is a convention checked by humans during code review. Any function can quietly open a file for writing.

In `prana`, [src/sysfs.blood](../src/sysfs.blood) splits filesystem access into distinct algebraic capability services:
- `SysfsRead` — read-only inspection (backed by `SysfsRead.FromFs` on live hosts, `SysfsRead.Audit` in MCP, or `SysfsRead.Replay` offline)
- `SysfsWrite` — mutating writes to `/sys` (backed by `SysfsWrite.FromFs`, `SysfsWrite.DryRun`, or `SysfsWrite.Journal`)
- `AccessProbe` — permission checks (backed by `AccessProbe.FromFs` or `AccessProbe.ReadOnly` in `SysfsRead`-only contexts)

Every hardware probe module in `src/hw/*`, `doctor`, `status`, `explain`, `ctl status`, `audio status`, and all 8 read-only MCP tools (`dispatch_ro_tool` in [src/mcp.blood](../src/mcp.blood)) execute directly under `needs { prana.sysfs.SysfsRead }`. If someone accidentally calls a sysfs write inside a diagnostic probe or read-only MCP handler, **the compiler rejects the build** with a capability wiring error.

### 2. True Linear Types for Firmware Safety (`linear struct`)

Staging a UEFI BIOS update is a high-stakes multi-step sequence:
1. Verify all 14 safety gates (DMI model, mounted GPT ESP, live ESRT GUID/version match, AC power, battery level, free disk space, UEFI Capsule-on-Disk support).
2. Write the capsule to a temporary file, fsync, rename into `/boot/EFI/UpdateCapsule/`, sync the directory, and re-hash from FAT32.
3. Arm UEFI `OsIndications` (`0x04`) and read it back — or roll back cleanly if any step fails.

Even in Rust, types are *affine* (a guard can be dropped silently on an early `?`, and `Drop` cannot propagate errors). Blood provides **true `linear struct` types sealed to their home namespace** ([src/fw/stage.blood](../src/fw/stage.blood)):
- `StagePermit` can only be minted inside `prana.fw.stage` after all hard gates pass; external code cannot forge one.
- `StagedCapsule` **must** be explicitly consumed by `commit_armed(move s)` or `rollback(move s)` on every control-flow path. Dropping it on an early error is a compile error (`linear_not_consumed`), eliminating forgotten cleanup paths by construction.

### 3. Exhaustive Power-Loss Crash Simulation Inside `blood test`

Testing whether a firmware staging routine survives a sudden power cut usually requires root privileges, virtual machines, or Linux `dm-flakey` block device rigs.

Blood's standard library ships deterministic disk and filesystem simulation (`std.sim.SimDisk`, `std.sys.SimFs`, and `std.sim.sim_fs_cut_sweep()`). In [src/fw/stage_tests.blood](../src/fw/stage_tests.blood), `prana` runs the **real** `stage_firmware` implementation against `SimDisk` and automatically cuts power before and after every write, sync, and rename barrier — alongside fault injection (`eio_at`, `short_write_at`, out-of-space) — proving in milliseconds during CI that:

> After a power loss at any barrier, either UEFI `OsIndications` is unarmed, or the exact SHA-256-verified capsule is durably synced on the ESP.

### 4. Compiler-Verified Zero-Allocation Parsers & Built-In Fuzzing

Firmware images, EDID blocks, SMBIOS tables, and ACPI tables are untrusted binary formats full of offsets and length fields. `prana` parses them with:
- **`@budget(max_heap_allocs: 0)`** in [src/hw/edid.blood](../src/hw/edid.blood) and [src/hw/tables.blood](../src/hw/tables.blood) — the compiler statically verifies zero heap allocations.
- **Zero-copy `mmap_ro_os`** in [src/fw/inspect.blood](../src/fw/inspect.blood) and **SIMD `std.simd.u8x32` marker scanning** in [src/fw/insyde.blood](../src/fw/insyde.blood) for fast inspection of multi-megabyte firmware binaries.
- **Built-in `std.Tape` property fuzzing** (`blood test --fuzz 10` in CI) ensuring malformed binary inputs never trap or overflow.

### 5. Composable Effect Middleware & Deterministic Offline Replay

Because all hardware I/O flows through Blood capability services, production behaviors compose as clean middleware layers instead of ad-hoc workarounds:
- `SysfsWrite.DryRun` — intercepts `--dry-run` writes in [src/ctl/ctl.blood](../src/ctl/ctl.blood) and records `PlannedWrite` entries without touching `/sys`
- `SysfsWrite.Journal` — snapshots prior values and provides automatic LIFO `rollback()` on mid-flight multi-CPU/preset failures and `apply_and_verify` regressions (including restoring distinct per-CPU values when `cpu_epp` was `"mixed"`)
- `SysfsRead.Audit` — audits read-only MCP tool invocations in [src/mcp.blood](../src/mcp.blood)
- `SysfsRead.Record` / `SysfsRead.Replay` ([src/flight.blood](../src/flight.blood), wired into `prana trace record`/`replay` in [src/main.blood](../src/main.blood)) — captures a live redacted hardware session into a zstd-compressed `PRNT` bundle (`bind.Pack` + `std.compress.zstd`) that replays deterministically on `std.sys.Fs.Empty` with zero host access.

---

## Pragmatic Security Boundaries

`prana` pairs Blood's compile-time guarantees with a strict rule on cryptography and external tools:
- **No unaudited Blood TLS or crypto on firmware paths:** HTTPS fetches and SHA-256 verification delegate to pre-installed host `curl --proto =https --tlsv1.2` and `sha256sum` behind a testable `Transport` capability service.
- **Zero Arch package dependencies:** Archive inspection and ESP verification reuse only pre-installed Linux utilities (`bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`).
- **Never modifies `/usr/share/omarchy/`** and never invokes `pacman`, `yay`, `paru`, or `fwupd`.
