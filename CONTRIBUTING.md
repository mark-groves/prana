# Contributing to prana

Contributions of every kind are welcome, and many of the most valuable ones do not require writing any code. Because `prana` records and replays hardware telemetry offline, an audited trace from your laptop lets us support new drivers and hardware quirks without borrowing your machine.

## Ways to help

- [Share a hardware quirk trace](docs/troubleshooting.md#report-a-hardware-quirk) if a control is missing or a reading looks wrong on your laptop.
- [Report a bug](https://github.com/mark-groves/prana/issues/new?template=bug_report.yml) with the exact command, relevant output, exit code, and `prana --version` (scrub personal details first).
- Improve the documentation by keeping guides task-focused, separating previews from mutating commands, labeling simulated output clearly, checking relative links, and running `git diff --check`.
- Contribute code for new OEM backends, causal explain chains, CLI ergonomics, or offline tests.
- [Report security vulnerabilities privately](SECURITY.md) instead of opening a public issue.

## Prerequisites and building from source

`prana` is written in [Blood](https://github.com/anomalyco/blood) `0.0.30` (pinned in `package.blood`). Building requires `clang` and `lld`. Optional runtime features and release checks also use `curl`, `sha256sum`, `bsdtar`, `openssl`, and `jq`. If you use Nix, `nix develop` provides those host tools while expecting Blood `0.0.30` on your `PATH`.

Build a portable release binary from the repository root:

```sh
BLOOD_CPU=generic blood build --opt z --lto thin -o prana
./prana --version
```

## Testing guidelines

All tests must be deterministic and completely offline. They run without `sudo` or live hardware access and must never write to `/sys`, `/boot`, or `/usr/share/omarchy/`.

- Use `std.sys.MemFs` for synthetic sysfs trees, `prana.sysfs.Read.Replay` for recorded traces, and `SimDisk`/`SimFs` to exercise firmware staging failure paths.
- Mock network and archive operations with `Transport` and `ArchiveExtractor` services instead of shelling out in tests.
- Add `std.Tape` property tests for any parser handling untrusted binary or text input, and keep microbenchmarks in `src/bench.blood` fast and repeatable.
- Keep the capabilities declared in `package.blood` unchanged. Avoid `unsafe`, raw FFI bindings, `@allow` lint suppressions, package manager calls, or external dependencies on `fwupd`, `innoextract`, or `cabextract`.

See [architecture and Blood](docs/architecture-and-blood.md) for how effect handlers and linear types structure these tests.

## Local CI checks

Run the core compiler, lint, and VM test gates first and resolve every warning, lint notice, or dead-code item:

```sh
blood check
blood lint --offline
blood lint --dead --offline
BLOOD_TEST_VM=1 blood test
```

Before opening a pull request, run the full release, sanitizer, fuzz, and benchmark suite matching CI:

```sh
blood test --release
blood test --guard --timeout 180
blood test --asan --timeout 180
blood test --tsan --timeout 180
blood test --fuzz 100
blood bench --samples 3 --warmup-ms 20 --min-ms 20
```

## Pull request workflow

1. Branch from `main` and keep each pull request focused on a single problem.
2. Sign your commits and use imperative Conventional Commit subjects under 60 characters (for example, `docs: clarify daemon systemd override`).
3. Target `main` and fill out `.github/pull_request_template.md`, focusing on motivation, concrete user outcomes, tradeoffs, and the exact verification commands and results.
4. Confirm CI passes and resolve review feedback before merging.
