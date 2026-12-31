# Contributing

## Prerequisites

- Blood `v0.0.27` (pinned in `package.blood` at `version: "0.2.0"` / `toolchain: "0.0.27"` and matched in `.github/workflows/ci.yml`)
- Host `clang`, `curl`, `sha256sum`, `bsdtar`, and `jq`

Do not add Arch package installation steps or dependencies on `fwupd`, `innoextract`, or `cabextract`. Keep `package.blood` pinned to the compile-time zero-FFI capability sandbox (`caps: [.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler]`).

## Local Verification

Run the same gate used in CI before opening a pull request:

```sh
blood check \
  && blood lint \
  && blood lint --dead \
  && blood test \
  && blood test --release \
  && blood test --guard \
  && blood test --asan \
  && blood test --ubsan \
  && blood test --fuzz 100 \
  && blood bench --samples 3 --warmup-ms 20 --min-ms 20 \
  && BLOOD_CPU=generic blood build --opt z -o prana
```

`blood-lint.json` enables strict lexicon checking (`{"lexicon": true}`) with **zero `allow` suppressions** — both `blood lint` (`0 warnings, 0 advice`) and `blood lint --dead` (`0 dead`) are hard-gating in CI. The automated verification suite runs **362 tests** across `--dev`, `--release`, `--guard`, `--asan`, and `--ubsan`, plus seeded `--fuzz 100` property targets and **4 `blood bench` microbenchmarks** in `src/bench.blood`.

## Testing Guidelines

- Keep hardware, efivars, network, and archive tests deterministic using `std.sys.MemFs`, `std.sim.SimDisk`/`SimFs` (including cut sweeps verifying `std.sys.AtomicFile.commit_durable_staged`), `prana.sysfs.Read.Replay` (O(1) `Map`-indexed), test instrumentation layers (`AccessProbe.Record`/`Replay` and `Read.Audit` in `src/sysfs_tests.blood`), mock `Transport` layers, and mock `ArchiveExtractor` layers.
- Never require live network access, `sudo`, or writes to `/sys`, `/boot`, or `/usr/share/omarchy/` in unit tests.
- Add `std.Tape` property tests for parsers touching untrusted binary inputs, and keep the microbenchmark suite in `src/bench.blood` fast and deterministic.

## Pull Request Workflow

1. Branch from `main`.
2. Make signed commits with clear conventional prefixes (`feat:`, `fix:`, `chore:`, `docs:`).
3. Open a pull request against `main`, resolve review threads, and ensure **Blood CI** passes before merging.
