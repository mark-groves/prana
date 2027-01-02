# Contributing to Prana

If a reading looks wrong or your laptop has a control Prana missed, you can
help without building anything.

- [Report a hardware quirk](docs/troubleshooting.md#report-a-hardware-quirk)
  to let us replay the checks offline. Tell us what you expected to work.
- [Report a bug](https://github.com/mark-groves/prana/issues/new?template=bug_report.yml)
  with the command, what happened and your Prana version. Remove private
  details from output before posting.
- [Report a vulnerability privately](SECURITY.md). Keep sensitive details out
  of public issues and pull requests.

Please follow the [code of conduct](CODE_OF_CONDUCT.md) when you participate.

## Improve the documentation

Start with the task someone is trying to complete. Show the command, the part
of the result that matters and what to try next. Say which machine produced
sample output or label it as simulated.

Use `sh` or `bash` blocks for commands people can run and `text` for output.
Put syntax with placeholders in a table or in prose. Keep commands that
apply changes separate from previews. Check relative links in the rendered
Markdown, run `git diff --check` and test examples with a temporary home and
simulated hardware where possible.

## Build from source

Use [Blood](https://github.com/anomalyco/blood) 0.0.30, the version pinned
in `package.blood`. The build uses `clang` and `lld`. The release checks and
firmware tools also use `curl`, `sha256sum`, `bsdtar`, `openssl` and `jq`.

Run these commands from the repository root.

```sh
BLOOD_CPU=generic blood build --opt z --lto thin -o prana
./prana --version
```

## Test a code change

Keep tests deterministic and offline. They must run without `sudo` or access
to live hardware. Never write to `/sys`, `/boot` or `/usr/share/omarchy/`
in a test.

- Use `std.sys.MemFs` for fake devices and `prana.sysfs.Read.Replay` for
  recorded readings. Use `SimDisk` and `SimFs` for failures during staging.
- Replace network and archive operations with mock `Transport` and
  `ArchiveExtractor` services.
- Add `std.Tape` property tests for parsers of untrusted data. Keep benchmarks
  in `src/bench.blood` fast and repeatable.

Start with the compiler, both lint checks and the VM suite. Resolve all
warnings, advice and dead code before submitting a change.

```sh
blood check
blood lint --offline
blood lint --dead --offline
BLOOD_TEST_VM=1 blood test
```

The full suite also covers optimized builds, guard checks, sanitizers,
fuzz tests and benchmarks.

```sh
blood test --release
blood test --guard --timeout 180
blood test --asan --timeout 180
blood test --tsan --timeout 180
blood test --fuzz 100
blood bench --samples 3 --warmup-ms 20 --min-ms 20
```

See [how Prana works](docs/architecture-and-blood.md) for the design behind
these tests. Keep the capabilities in `package.blood` unchanged. Avoid
`unsafe`, foreign function bindings and `@allow` lint suppressions. Don't add
package manager calls or dependencies on `fwupd`, `innoextract` or `cabextract`.

## Open a pull request

1. Branch from `main`. Keep each pull request focused on one problem.
2. Sign your commits. Use an imperative Conventional Commit subject under
   60 characters, such as `docs: explain how to check a charge limit`.
3. Target `main` and fill out the pull request template. Explain who benefits,
   what changed for them, the tradeoffs and what you tested. Include the
   commands and results, along with anything you couldn't verify.
4. Check that CI passes and resolve review threads before merging.
