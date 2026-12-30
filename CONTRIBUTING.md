# Contributing

## Prerequisites

- Blood `v0.0.26` (matching CI in `.github/workflows/ci.yml`)
- Host `clang`, `curl`, `sha256sum`, `bsdtar`, and `jq`

Do not add Arch package installation steps or dependencies on `fwupd`, `innoextract`, or `cabextract`.

## Local Verification

Run the same gate used in CI before opening a pull request:

```sh
blood check && blood lint && blood test && blood test --fuzz 10 && blood build --opt z -o prana
```

`blood-lint.json` allows `unwired_export` for reusable library/public APIs across `prana` namespaces, while keeping all correctness and safety warnings hard-gating.

## Testing Guidelines

- Keep hardware, efivars, network, and archive tests deterministic using `std.sys.MemFs`, `std.sim.SimDisk`/`SimFs`, mock `Transport` layers, and mock `ArchiveExtractor` layers.
- Never require live network access, `sudo`, or writes to `/sys`, `/boot`, or `/usr/share/omarchy/` in unit tests.
- Add `std.Tape` property tests for parsers touching untrusted binary inputs.

## Pull Request Workflow

1. Branch from `main`.
2. Make signed commits with clear conventional prefixes (`feat:`, `fix:`, `chore:`, `docs:`).
3. Open a pull request against `main`, resolve review threads, and ensure **Blood CI** passes before merging.
