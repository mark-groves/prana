# Why Blood? Performance & Safety Architecture

`prana` (`v0.3.0`) is written from scratch in pure safe **[Blood](https://github.com/anomalyco/blood)** (`v0.0.30`) — **~142,600 lines of Blood with zero `unsafe` blocks and zero FFI** across the entire codebase, including raw binary firmware/SMBIOS/ACPI/EDID/DisplayID parsers, an interactive `std.sys.Tty` terminal cockpit, LVFS & capsule staging engines, multi-device sysfs discovery and controls, a PipeWire/Wayland display & audio layer, a stdio MCP 2025-06-18 server, and a multiplexed non-blocking Unix-socket daemon.

---

## Measured Footprint & Performance

Measured on the portable release binary built with `BLOOD_CPU=generic blood build --opt z --lto thin -o prana` (Blood `v0.0.30`, Linux `x86_64`):

| Metric | Measured Value | Notes |
| --- | --- | --- |
| **Binary size** | **5.1 MiB** (`5,351,896` bytes) | Portable `BLOOD_CPU=generic` single native executable containing the full CLI, interactive cockpit, LVFS/capsule engine, Time Machine, MCP server, and Unix daemon |
| **Shared library dependencies** | **`libc.so.6` only** | Verified with `ldd` — no Python, Node, JVM, `libssl`, `libzstd`, `libncurses`, or `libcurl` runtime dependencies |
| **Compile-time sandbox** | **Zero FFI** | `package.blood` pins `version: "0.3.0"`, `toolchain: "0.0.30"`, and `caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]` |
| **Peak RSS (`blood bench`)** | **3.0 – 4.1 MiB** | Across all 12 microbenchmarks (`3.0 MiB` binary table parsers, `4.1 MiB` full `doctor` & daemon RPC) |
| **EDID / DisplayID 2.0 parse** | **~145 ns** (`~1.8 GB/s`) | Zero-allocation pure Blood (`@budget(max_heap_allocs: 0)`) |
| **SMBIOS Type 0/1/4/17 parse** | **~210 ns** (`~1.4 GB/s`) | Zero-allocation pure Blood (`@budget(max_heap_allocs: 0)`) |
| **Insyde `$` SIMD marker scan** | **~1.58 µs** (`~41.5 GB/s`) | `std.simd.u8x32` vectorized scan over firmware buffers |
| **Daemon JSON-RPC dispatch** | **~1.37 µs** (`~51 MB/s`) | Zero-alloc `std.json.Cursor` request parsing |
| **FlightRecorder PRNT roundtrip** | **~6.1 µs** (`~54 MB/s`) | `bind.Pack` + pure-`std` `std.compress.zstd` |
| **`unsafe` code & lint** | **0 `unsafe` / 0 lint / 0 dead** | Strict `blood-lint.json` (`{"lexicon": true}`, zero `@allow` suppressions); `blood lint --offline` = `0 warnings, 0 advice`, `blood lint --dead --offline` = `0 dead` |
| **Automated verification** | **762 tests (incl. 18 fuzz targets) + 12 benchmarks** | Verified across `BLOOD_TEST_VM=1`, `--release`, `--guard`, `--asan`, `--tsan`, `--fuzz 100`, `blood bench`, and portable release smoke suite |

---

## Six Things Blood v0.0.30 Lets `prana` Do That Are Hard Elsewhere

### 1. Read-Only Mode & Zero-FFI Sandbox Enforced by the Compiler (`caps` & `needs { ... }`)

`package.blood` enforces a package-wide compile-time zero-FFI capability sandbox:
```blood
caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]
```
Even the interactive full-screen `prana watch` cockpit (`src/watch/cockpit.blood`) requires **zero FFI and zero `ncurses`**, using pure-`std` `std.sys.Tty`, `std.sys.Poll`, `std.sys.Signals`, and `std.sys.TimerHeap` with LIFO `defer` restoration and linear Zero-FFI `TtyFd` handles (`/proc/self/fd/{0,1}` → `/dev/tty` → `std.os.Fd.virtual`).

Meanwhile, [src/sysfs.blood](../src/sysfs.blood) splits hardware filesystem access into distinct algebraic capability services:
- `shareable service prana.sysfs.Read` — read-only inspection backed by `Read.FromFs` on live hosts, O(1) `Map`-indexed `Read.Replay` offline, or `Read.Record` for FlightRecorder capture. Because `Read` and `AccessProbe` are `shareable`, [src/doctor.blood](../src/doctor.blood), [src/status.blood](../src/status.blood), and [src/hw/gpu_clients.blood](../src/hw/gpu_clients.blood) fan out subsystem probes concurrently via `std.tasks.PoolTasks`.
- `prana.sysfs.Write` — mutating writes backed by `Write.FromFs`, write-proof `Write.DryRun` (requires no `Write` capability at all), or `Write.Journal` (automatic LIFO rollback).
- `shareable service prana.sysfs.AccessProbe` — read-only permission probing.

Every diagnostic probe (`src/hw/*`, `doctor`, `status`, `explain`, `security`, `passport`, `tables`, `ctl status`, `audio status`) and all **20 read-only MCP tools** execute strictly under read-only capabilities; accidental writes fail at compile time.

### 2. True Linear Types & Crash-Safe Atomic Staging for Firmware (`linear struct`)

In [src/fw/stage.blood](../src/fw/stage.blood), firmware staging uses namespace-sealed `linear struct` types (`Permit`, `StagedCapsule`) so staging cannot skip safety gates or drop an uncommitted capsule on an error path, paired with `std.sys.AtomicFile.commit_durable_staged` and post-rename FAT32 `sha256sum` read-back. Both generic LVFS FMP capsules and Lenovo `<MTM4>_Win11.xml` / Insyde `isFlashApp` capsules share this exact linear staging pipeline.

### 3. Exhaustive Power-Loss Crash Simulation Inside `blood test`

In [src/fw/stage_tests.blood](../src/fw/stage_tests.blood), `prana` executes the real `stage_firmware` code against `std.sim.SimDisk` + `std.sys.SimFs` + `std.sim.sim_fs_cut_sweep()` with fault injection (`eio_at`, `short_write_at`, out-of-space), proving that a power cut at any write, sync, or rename barrier never leaves `OsIndications` armed without the exact verified capsule durably synced on the ESP.

### 4. Compiler-Verified Zero-Allocation Parsers, Fuzzing & Microbenchmarks

- **`@budget(max_heap_allocs: 0)`** verified wrappers in [src/hw/edid_tests.blood](../src/hw/edid_tests.blood) and [src/hw/tables_tests.blood](../src/hw/tables_tests.blood) cover EDID 1.4, CEA-861, DisplayID 1.3/2.0, SMBIOS Types 0/1/4/17, and ACPI `FACP`/`BGRT`/`WSMT`/`DMAR`/`IVRS`/`TPM2`.
- **Zero-copy `mmap_ro_os`** in [src/fw/inspect.blood](../src/fw/inspect.blood) and **SIMD `std.simd.u8x32`** marker scanning in [src/fw/insyde.blood](../src/fw/insyde.blood).
- **18 `std.Tape` fuzz/property targets** (`blood test --fuzz 100`) spanning UEFI capsules, Insyde headers, EDID/DisplayID 2.0, SMBIOS/ACPI tables, EFI signature lists, PRNT v1/v2 traces, multi-vendor udev injection matrices, and stateful `DaemonCore` model checks.
- **12 `blood bench` microbenchmarks** in [src/bench.blood](../src/bench.blood) tracking parser throughput, discovery/doctor/GPU-client serial vs parallel latency, FlightRecorder round-trips, redaction speed, and daemon RPC latency.

### 5. Composable Effect Middleware, Typed CLI, MCP 2025-06-18 & Multiplexed Daemon

- **Atomic reversible scenes (`src/profile.blood`) & safe fixes (`src/setup.blood`):** Compose `prana.ctl.Knob` (11 canonical Tier-1 knobs including `BacklightBrightness`), `prana.sysfs.Write.Journal` LIFO rollback, multi-sample `VerifyGuard`, targeted `prana.display.apply_scene_display` + `restore_scene_display`, and composite auto-reverting daemon leases (`--ttl-ms`).
- **PRNT v2 FlightRecorder & Time Machine (`src/flight.blood`, `src/history.blood`, `src/passport.blood`):** Zstd-compressed `PRNT v2` traces with privacy audit, offline quirk-profile drafting, direct trace diffing, longitudinal JSONL ledger, bounded timeline regression bisection, and self-verified Hardware Passports.
- **Typed CLI (`src/cli.blood`):** `@derive(cli.Command)` with struct flattening, `conflicts:`, `allow_non_letter_hyphens`, shell completion generation (`bash`, `zsh`, `fish`), and `cli.ErrorStyle.Json`.
- **MCP 2025-06-18 (`src/mcp.blood`):** 20 RO tools (`27` with `--allow-write`), 5 subscribable resources (`notifications/resources/updated`), 5 prompts, `@derive(std.JsonSchema)` input schemas (plus `outputSchema` on 7 core tools), and strict unknown-field rejection.
- **Multiplexed Unix daemon (`src/daemon/*`):** Mode-`0600` socket, fail-closed `std.sys.Unix.peer` UID checks, WAL-backed crash-recoverable leases, declarative `policies.json` engine with hysteresis and human-priority yielding, NDJSON `subscribe` streams, and hardened `systemd --user` unit generation.

### 6. Multi-Device Discovery & Declarative Quirk Isolation

Single-pass `SysfsInventory` ([src/hw/discovery.blood](../src/hw/discovery.blood)) + declarative quirk table ([src/hw/quirks.blood](../src/hw/quirks.blood)) + hardware corpus tests ([src/hw/corpus_tests.blood](../src/hw/corpus_tests.blood)) cleanly support **15 OEM/EC platform backends** (IdeaPad/Yoga, ThinkPad, Legion, ASUS, Dell, HP, System76, MSI, Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC, Steam Deck) plus `GenericAcpi` and battery-less desktops, alongside multi-vendor smart-amps (`TAS2781`, Cirrus `CS35L41`/`CS35L56`, SOF/Realtek).

---

## Pragmatic Security Boundaries

- **No unaudited Blood TLS or crypto on firmware paths:** HTTPS fetches, SHA-256 checksums, and LVFS Jcat PKCS#7 signature verification (`openssl cms -verify` against pinned `LVFS_CA_PEM`) delegate to pre-installed host `curl --proto =https --tlsv1.2`, `sha256sum`, `openssl`, and `bsdtar` behind mockable capability services.
- **Zero extra package dependencies:** Never invokes `pacman`, `yay`, `paru`, `fwupd`, `innoextract`, `cabextract`, or `7z`.
- **Never modifies `/usr/share/omarchy/`** and enforces canonical realpath + parent-symlink containment in `prana setup --apply`.
