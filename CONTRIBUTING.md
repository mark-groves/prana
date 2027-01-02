# Contributing

Thanks for helping improve `prana`. This guide covers local prerequisites, verification checks, and how pull requests work.

## Prerequisites

- [Blood](https://github.com/anomalyco/blood) `v0.0.30` (pinned in `package.blood` and matched in CI)
- Standard host tools: `clang`, `lld`, `curl`, `sha256sum`, `bsdtar`, `openssl`, and `jq`

Please keep these project constraints in mind:

- Do not add package-manager install steps (`pacman`, `yay`, `paru`) or dependencies on `fwupd`, `innoextract`, or `cabextract`.
- Keep `package.blood` restricted to the compile-time zero-FFI capability set (`[.Fs, .Net, .Process, .Env, .Stdio, .Clock, .Scheduler, .Tty]`).
- Keep the codebase free of `unsafe` blocks and `@allow` lint suppressions.

## Running Checks Locally

Run the same verification suite that CI runs before opening a pull request:

```sh
blood check \
  && blood lint --offline \
  && blood lint --dead --offline \
  && BLOOD_TEST_VM=1 blood test \
  && blood test --release \
  && blood test --guard --timeout 180 \
  && blood test --asan --timeout 180 \
  && blood test --tsan --timeout 180 \
  && blood test --fuzz 100 \
  && blood bench --samples 3 --warmup-ms 20 --min-ms 20 \
  && BLOOD_CPU=generic blood build --opt z --lto thin -o prana
```

Both `blood lint --offline` and `blood lint --dead --offline` must pass with zero warnings, zero advice, and zero dead code.

## Testing Guidelines

- Keep all tests deterministic and offline. Never require live internet access, `sudo`, or writes to `/sys`, `/boot`, or `/usr/share/omarchy/`.
- Use the existing fake filesystem and mock service layers (`std.sys.MemFs`, `SimDisk`/`SimFs` for crash testing, `prana.sysfs.Read.Replay`, and mock `Transport` / `ArchiveExtractor` services).
- Add property/fuzz tests (`std.Tape`) for any parser that reads untrusted binary input.
- Keep benchmarks in `src/bench.blood` fast and deterministic.

See [Architecture & Blood](docs/architecture-and-blood.md) for an overview of the internal architecture and test suites.

## Pull Request Workflow

1. Branch from `main`.
2. Use Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`) and sign your commits.
3. Open a pull request against `main` using the repository template, focusing on why the change matters and how you verified it.
4. Make sure CI passes and review threads are resolved before merging.
