# Why Blood? Performance & Safety Architecture

`prana` (`v0.2.0`) is written from scratch in pure safe **[Blood](https://github.com/anomalyco/blood)** (`v0.0.28`) — **~47,000+ lines of Blood with zero `unsafe` blocks** across the entire codebase, including raw binary firmware parsers, multi-device sysfs discovery and controls, a stdio MCP server, and a multiplexed non-blocking Unix-socket daemon.

This document explains the concrete engineering advantages Blood brings to Linux hardware tooling, backed by live measurements on Linux `x86_64` and CI verification across the full test, sanitizer, fuzzer, and microbenchmark matrix.

---

## Measured Footprint & Performance

Measured on the portable release binary built with `BLOOD_CPU=generic blood build --opt z -o prana` (Blood `v0.0.28`, Linux `x86_64`):

| Metric | Measured Value | Notes |
| --- | --- | --- |
| **Binary size** | **~3.22 MB** | Portable `BLOOD_CPU=generic` single native executable (CLI + multi-device discovery + parsers + causal engine + zstd FlightRecorder + MCP server + multiplexed Unix daemon) |
| **Shared library dependencies** | **`libc.so.6` only** | Verified with `ldd` — no Python, Node, JVM, `libssl`, `libzstd`, or `libcurl` runtime dependencies |
| **Compile-time sandbox** | **Zero FFI** | `package.blood` pins `version: "0.2.0"`, `toolchain: "0.0.28"`, and `caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler]` |
| **Resident memory (`VmRSS`)** | **~4.3 MB** | Measured via `/proc/<pid>/status` during live `prana watch` |
| **Private heap + stack (`RssAnon`)** | **~276 KB** | Over 90% of `VmRSS` is shared read-only libc/binary pages |
| **Zero-alloc binary parser (`prana tables --json`)** | **~0.7 ms** median | Parses raw SMBIOS & ACPI tables with zero heap allocations |
| **Fast status probes (`prana audio status --json`)** | **~0.9 ms** median | Sub-millisecond startup and probe |
| **Control probe (`prana ctl status --json`)** | **~4.4 ms** median | Reads all knobs and write-access bits across CPUs and platform devices |
| **Full atomic snapshot (`prana status --json`)** | **~38 ms** median | Reads power, thermals, fans, dGPU, audio, profile drift, controls, and issues in one call |
| **`unsafe` blocks & lint** | **0 `unsafe` / 0 lint / 0 dead** | Strict `blood-lint.json` (`{"lexicon": true}`, zero `allow` suppressions); `blood lint` = `0 warnings, 0 advice`, `blood lint --dead` = `0 dead` |
| **Automated verification** | **363 tests + 4 `blood bench` microbenchmarks** | CI runs `blood check`, `blood lint`, `blood lint --dead`, `blood test` (`--dev`, `--release`, `--guard`, `--asan`, `--ubsan`), `blood test --fuzz 100`, `blood bench`, and `BLOOD_CPU=generic blood build --opt z` |

---

## Six Things Blood v0.0.28 Lets `prana` Do That Are Hard Elsewhere

### 1. Read-Only Mode & Zero-FFI Sandbox Enforced by the Compiler (`caps` & `needs { ... }`)

In most languages (C, Go, Python, Rust), "this command is read-only" or "this binary never calls raw C FFI" is a convention checked by humans during code review. Any function can quietly open a file for writing.

In `prana`, `package.blood` enforces a package-wide compile-time zero-FFI capability sandbox (`caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler]`), and [src/sysfs.blood](../src/sysfs.blood) splits hardware filesystem access into distinct algebraic capability services:
- `shareable service prana.sysfs.Read` (with batched `read_text_batch`) — read-only inspection backed by `Read.FromFs` on live hosts, O(1) `Map`-indexed `Read.Replay` offline, or the test-only `Read.Audit` instrumentation layer in [src/sysfs_tests.blood](../src/sysfs_tests.blood). Because `prana.sysfs.Read` and `AccessProbe` are `shareable`, [src/doctor.blood](../src/doctor.blood) fans out subsystem probes concurrently via `std.tasks.PoolTasks`.
- `prana.sysfs.Write` — mutating writes to `/sys` backed by `Write.FromFs`, write-proof `Write.DryRun` (requires **no** `prana.sysfs.Write` dependency at all, making dry-run writes impossible by type), or `Write.Journal`.
- `AccessProbe` — permission checks backed by `AccessProbe.FromFs`, `AccessProbe.ReadOnly`, or the test-only `AccessProbe.Record` / `AccessProbe.Replay` instrumentation layers in [src/sysfs_tests.blood](../src/sysfs_tests.blood) for deterministic offline testing.

Every hardware probe module in `src/hw/*`, `doctor`, `status`, `explain`, `ctl status`, `audio status`, and all **11 read-only MCP tools** (`dispatch_ro_tool` in [src/mcp.blood](../src/mcp.blood)) execute strictly under `needs { prana.sysfs.Read, prana.sysfs.AccessProbe }`. If someone accidentally calls a sysfs write, subprocess, or network call inside a diagnostic probe or read-only MCP handler, **the compiler rejects the build** with a capability wiring error.

### 2. True Linear Types & Crash-Safe Atomic Staging for Firmware (`linear struct`)

Staging a UEFI BIOS update is a high-stakes multi-step sequence:
1. Verify all 14 safety gates (DMI model, mounted GPT ESP, live ESRT GUID/version match, AC power, battery level, free disk space, UEFI Capsule-on-Disk support).
2. Stage the capsule durably into `/boot/EFI/UpdateCapsule/` using `std.sys.AtomicFile.commit_durable_staged` (temp write, fsync, atomic rename, directory sync) and re-hash from FAT32.
3. Arm UEFI `OsIndications` (`0x04`) and read it back — or roll back cleanly if any step fails.

Even in Rust, types are *affine* (a guard can be dropped silently on an early `?`, and `Drop` cannot propagate errors). Blood provides **true `linear struct` types sealed to their home namespace** ([src/fw/stage.blood](../src/fw/stage.blood)):
- `prana.fw.stage.Permit` can only be minted inside `prana.fw.stage` after all hard gates pass; external code cannot forge one.
- `StagedCapsule` **must** be explicitly consumed by `commit_armed(move s)` or `rollback(move s)` on every control-flow path. Dropping it on an early error is a compile error (`linear_not_consumed`), eliminating forgotten cleanup paths by construction.

### 3. Exhaustive Power-Loss Crash Simulation Inside `blood test`

Testing whether a firmware staging routine survives a sudden power cut usually requires root privileges, virtual machines, or Linux `dm-flakey` block device rigs.

Blood's standard library ships deterministic disk and filesystem simulation (`std.sim.SimDisk`, `std.sys.SimFs`, and `std.sim.sim_fs_cut_sweep()`). In [src/fw/stage_tests.blood](../src/fw/stage_tests.blood), `prana` runs the **real** `stage_firmware` implementation (including `std.sys.AtomicFile.commit_durable_staged`) against `SimDisk` and automatically cuts power before and after every write, sync, and rename barrier — alongside fault injection (`eio_at`, `short_write_at`, out-of-space) — proving in milliseconds during CI that:

> After a power loss at any barrier, either UEFI `OsIndications` is unarmed, or the exact SHA-256-verified capsule is durably synced on the ESP.

### 4. Compiler-Verified Zero-Allocation Parsers, Fuzzing & Microbenchmarks

Firmware images, EDID blocks, SMBIOS tables, and ACPI tables are untrusted binary formats full of offsets and length fields. `prana` parses them with:
- **`@budget(max_heap_allocs: 0)`** in [src/hw/edid.blood](../src/hw/edid.blood) and [src/hw/tables.blood](../src/hw/tables.blood) — the compiler statically verifies zero heap allocations.
- **Zero-copy `mmap_ro_os`** in [src/fw/inspect.blood](../src/fw/inspect.blood) and **SIMD `std.simd.u8x32` marker scanning** in [src/fw/insyde.blood](../src/fw/insyde.blood) for fast inspection of multi-megabyte firmware binaries.
- **Built-in `std.Tape` property fuzzing** (`blood test --fuzz 100` in CI) plus sanitizer runs (`--guard`, `--asan`, `--ubsan`) ensuring malformed binary inputs never trap or overflow.
- **4 built-in `blood bench` microbenchmarks** in [src/bench.blood](../src/bench.blood) (`bench_edid_parse`, `bench_smbios_parse`, `bench_flight_prnt_roundtrip`, `bench_redact_path`) tracked continuously in CI.

### 5. Composable Effect Middleware, Typed CLI, MCP & Multiplexed Daemon

Because I/O, parsing, and event loops sit on first-class Blood v0.0.28 stdlib primitives, production behaviors compose cleanly without ad-hoc glue:
- **Write-proof dry-run & LIFO journal rollback:** `prana.sysfs.Write.DryRun` intercepts `--dry-run` writes in [src/ctl/ctl.blood](../src/ctl/ctl.blood) with zero `prana.sysfs.Write` capability dependency; `prana.sysfs.Write.Journal` snapshots prior values and provides automatic LIFO `rollback()` on mid-flight multi-CPU/preset failures and `apply_and_verify` regressions (including restoring distinct per-CPU values when `cpu_epp` was `"mixed"`).
- **Deterministic FlightRecorder & test-module instrumentation:** `prana.sysfs.Read.Record` / O(1) `Map`-indexed `prana.sysfs.Read.Replay` ([src/flight.blood](../src/flight.blood)) capture redacted sessions into zstd-compressed `PRNT` bundles (`bind.Pack` + `std.compress.zstd`) that replay deterministically on `std.sys.Fs.Empty` with zero host access, while test-only instrumentation layers (`AccessProbe.Record`/`Replay` and `Read.Audit`) live cleanly in [src/sysfs_tests.blood](../src/sysfs_tests.blood).
- **Typed CLI (`@derive(cli.Command)`):** [src/cli.blood](../src/cli.blood) uses struct flattening for shared control flags, declarative `conflicts:` rules (for example `--apply` vs `--dry-run`), and `cli.ErrorStyle.Json` so `--json` flag errors emit structured JSON.
- **Derived-schema stdio MCP server:** [src/mcp.blood](../src/mcp.blood) uses `@derive(std.JsonSchema)`, zero-alloc `std.json.{Cursor, Writer}`, and `std.io.{StdinLineReader, StdoutWriter}` with protocol version negotiation (`2024-11-05` / `2025-03-26` / `2025-06-18`), tool `annotations` (`openWorldHint: false`), strict unknown-field rejection on all tools, static `prana.sysfs.Read` + `AccessProbe` isolation on read-only tools, and `StderrWarnLog` routing warnings/errors to `stderr` so `stdout` JSON-RPC framing stays clean.
- **Multiplexed Unix daemon with fail-closed peer authentication & stderr logging:** [src/daemon.blood](../src/daemon.blood) handles concurrent non-blocking clients over a `0600` Unix socket via `Poll` + `TimerHeap`, enforces fail-closed `std.sys.Unix.peer` UID verification (failing startup if self UID cannot be probed via `Unix.peer` and rejecting any peer with missing credentials or mismatched non-root UID), and routes `Warn`/`Error` events to `stderr` via `StderrWarnLog`.

### 6. Multi-Device Discovery & Declarative Quirk Isolation

To support heterogeneous Linux hardware without polluting generic probes with laptop-specific workarounds:
- **Single-pass `SysfsInventory` ([src/hw/discovery.blood](../src/hw/discovery.blood)):** Walks `/sys/bus/pci/devices`, `/sys/class/hwmon`, `/sys/class/power_supply`, `/sys/class/drm`, `/sys/class/leds`, and platform backends once per probe, supporting AMD (`amd-pstate-epp`, `k10temp`, `amdgpu`), Intel (`i915`, `xe`), NVIDIA multi-GPU, dual & µAh batteries, battery-less desktops, and `thinkpad_acpi` / `asus-nb-wmi` / `dell-laptop` / `cros_ec` / `ideapad_acpi` ECs.
- **Declarative quirk table ([src/hw/quirks.blood](../src/hw/quirks.blood)):** Isolates Lenovo Yoga Pro 9 16IMH9 (`83DN`) workarounds (such as `acpitz` hang skip, `DPTF` sentinel filtering, `TAS2781` I2C PM slot, and `NKCN` firmware catalog handling) so other Linux systems run cleanly with standard Linux knobs (`platform_profile`, `cpu_epp`, `charge_control_{start,end}_threshold` with `0..=99` / `1..=100` and `start < end` cross-threshold validation, `*:kbd_backlight`, `preset`, `auto-power`) without `--force`, dynamic device-scoped `90-prana.rules`, and strict `LENOVO / 83DN` DMI gating preserved on IdeaPad ACPI toggles and `prana ctl charge-type` (`set_charge_type_checked_cap`).

---

## Pragmatic Security Boundaries

`prana` pairs Blood's compile-time guarantees with a strict rule on cryptography and external tools:
- **No unaudited Blood TLS or crypto on firmware paths:** HTTPS fetches and SHA-256 verification delegate to pre-installed host `curl --proto =https --tlsv1.2` and `sha256sum` behind a testable `Transport` capability service.
- **Zero Arch package dependencies:** Archive inspection and ESP verification reuse only pre-installed Linux utilities (`bsdtar`, `findmnt`, `lsblk`, `df`, `lsattr`, `chattr`).
- **Never modifies `/usr/share/omarchy/`** and never invokes `pacman`, `yay`, `paru`, or `fwupd`.
