# How Prana reads and controls Linux hardware

When a laptop maker ships a Windows utility, the same settings may already
be available through a Linux driver. A battery driver might expose a charge
limit under `/sys/class/power_supply/`, for example. Prana looks for those
interfaces, checks access and translates the values into settings you can
read or change. It doesn't install a kernel driver.

## From a model name to a reading

Prana combines model information from DMI with the devices, drivers and
sensors it finds on the running system. A model match can tell Prana to skip
an unreliable sensor. It can't tell Prana whether your kernel exposes a
charge limit. That requires checking the actual device.

For example, on the Lenovo Yoga Pro 9 16IMH9 (`83DN`), reading the `acpitz`
thermal zone can hang. Prana skips that read and filters a placeholder
temperature from the DPTF `SEN4` sensor. Applying those workarounds to every
laptop could hide good readings.

The discovery code recognizes 15 platform families. They include Lenovo
IdeaPad/Yoga, ThinkPad and Legion, as well as ASUS, Dell, HP, System76, MSI,
Acer, LG, Samsung, Framework, Tuxedo/Clevo, ChromeOS EC and Steam Deck. Prana
also checks standard ACPI interfaces and handles desktops without batteries.
Intel, AMD and NVIDIA graphics can appear in different combinations on
machines in the same family.

- `src/hw/discovery.blood` builds the inventory. `src/hw/quirks.blood`
  holds the model-specific exceptions.
- `src/hw/corpus_tests.blood` simulates a Yoga Pro 9, an AMD ThinkPad,
  a Framework Laptop 13, an ASUS ROG Zephyrus G14, a Dell XPS 15 and a
  desktop workstation. These tests cover specific configurations.
- The [Yoga BIOS update](firmware-architecture.md#live-hardware-verification)
  documents a test on physical hardware. For another machine, start with
  [the controls Linux exposes](troubleshooting.md#missing-controls-and-permissions).

## Why the probes can run without write access

Prana uses [Blood](https://github.com/anomalyco/blood) 0.0.30. In
`src/sysfs.blood`, reading a file, checking permissions and changing a
setting are separate capabilities.

| Capability | What a caller can do |
| --- | --- |
| `Read` | Read live files or replay the contents of a trace |
| `AccessProbe` | Check whether a setting is writable |
| `Write` | Request a change through the live, dry-run or journal implementation |

A probe that only receives `Read` and `AccessProbe` can't call a function
that requires `Write`. The compiler checks this boundary. Several probes can
share read access and run in parallel. The interactive dashboard also has a
separate path for [shortcuts that change settings](cli-reference.md#live-dashboard).

For a change involving several files, a journal records previous values.
Prana can then try to restore them if a later step fails. A driver can reject
a restore or another process can change a value. Check the rollback report
and read the settings again if restoration was incomplete.

## Firmware staging

A firmware update spans two systems. Prana prepares a file while Linux is
running. UEFI reads it on a later boot. The order of operations matters
because a power cut can happen between writing the file and asking UEFI to
install it.

In `src/fw/stage.blood`, the preflight checks produce a `Permit`. Staging
consumes it and returns a `StagedCapsule`. These linear types require the
caller to handle the result once, either committing or rolling back the
operation. Prana checks the file on disk before requesting delivery.

The tests in `src/fw/stage_tests.blood` use `SimDisk` and `SimFs` to simulate
power loss, short writes, full disks and I/O errors around writes, syncs and
renames. They check that Prana doesn't arm delivery of an incomplete capsule.
The vendor's firmware still controls what happens on reboot.

See the [firmware guide](firmware-architecture.md#how-prana-verifies-an-update)
for the package checks, host tools and steps to take before restarting.

## Binary formats and dependencies

The project uses safe Blood without `unsafe` blocks or direct C bindings.
The package declares which Blood services it can use. These include file,
network and process access. Prana can run host programs such as `curl`,
`openssl`, `sha256sum` and `bsdtar` for firmware operations.

Tests use `@budget(max_heap_allocs: 0)` to check allocation limits on display
and firmware table parsers. Fuzz tests feed unexpected input to these
parsers and to the capsule, signature list and trace readers. Other tests
cover generated permission rules and daemon state changes.

## Measurements for v0.3.0

The published Linux x86-64 executable was 4,989,000 bytes after
extraction. A local x86-64 Linux build with Blood 0.0.30 produced 5,351,896
bytes. `ldd` listed `libc.so.6` as the only shared library dependency for
that build. The optional host programs above are separate executables.

```sh
BLOOD_CPU=generic blood build --opt z --lto thin -o prana
blood bench --samples 3 --warmup-ms 20 --min-ms 20
```

These sample medians came from the separate optimized benchmark build on
an Intel Core Ultra 9 185H running Linux. The tests use fixed input in
memory. A real sensor or a slow driver can take much longer to respond.

| Operation | Median per iteration |
| --- | ---: |
| Parse display identification data (EDID) | 143 ns |
| Parse an SMBIOS table | 206 ns |
| Scan for an Insyde firmware marker | 1.65 µs |
| Dispatch a daemon request | 1.39 µs |
| Pack and unpack a trace | 6.34 µs |
| Run `doctor` against the in-memory filesystem | 216 µs |

See [Contributing](../CONTRIBUTING.md) to run the full suite or
[report a hardware quirk](troubleshooting.md#report-a-hardware-quirk) to
help reproduce a problem on another model.
