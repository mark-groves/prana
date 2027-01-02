<!--
PR title: Conventional Commits, imperative, < 60 chars.
Examples: feat(audio): add sink idle guard, fix(edid): handle empty block, refactor(ctl): simplify status parsing
Rule: Never write a file-by-file diff recap. Reviewers can read the diff;
use this description for intent, concrete wins, tradeoffs, and proof.
-->

## Problem / Why

<!-- What was broken, slow, risky, or missing before? Link related issues if any. -->

## Value & Key Changes

<!-- Group by outcome/win (before -> after impact), not by file or symbol. -->

## Tradeoffs & Alternatives Considered

<!-- Why this approach over alternatives? Any known limits, breaking changes, or intentional follow-ups? Omit if trivial. -->

## Verification

<!-- Exact commands run and observed results/numbers. State anything skipped or not testable locally ("tests pass" alone is not enough). -->

## Visuals

<!-- Before/after screenshots, recordings, or sample CLI output if user-visible output changed. Otherwise one line: `No visible change: <reason>`. -->

## Checklist

- [ ] `blood check`, `blood lint`, and `blood lint --dead` pass
- [ ] `blood test` passes
- [ ] `blood test --fuzz 100` passes
- [ ] `BLOOD_CPU=generic blood build --opt z --lto thin -o prana` succeeds
- [ ] Zero Arch package installs / zero `unsafe` Blood / no unaudited Blood TLS or crypto used for firmware paths
- [ ] Hardware, filesystem, and network paths covered by deterministic `MemFs` or mock service tests
