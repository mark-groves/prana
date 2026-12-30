<!--
PR title: Conventional Commits format, imperative, < 60 chars.
Examples: feat(audio): add sink idle guard, fix(edid): handle empty block, refactor(ctl): simplify status parsing
One problem per PR. Lead with why the change is needed, not a file-by-file diff recap.
-->

## Why & What Changed

<!-- 1-2 sentences on the problem or motivation, followed by a concise bullet list of behavioral changes. Link related issues if any. -->

## Verification

<!-- Exact commands run and manual checks performed, with what you observed. State anything skipped or not testable locally ("tests pass" alone is not enough). -->

## Visuals

<!-- Before/after screenshots, recordings, or sample CLI output if user-visible output changed. Otherwise one line: `No visible change: <reason>`. -->

## Risks / Notes

<!-- Optional: breaking changes, migration steps, follow-ups, or areas you want reviewers to focus on. Omit if none. -->

## Checklist

- [ ] `blood check` passes
- [ ] `blood lint` passes
- [ ] `blood test` passes
- [ ] `blood test --fuzz 10` passes
- [ ] `blood build --opt z -o prana` succeeds
- [ ] Zero Arch package installs / zero `unsafe` Blood / no unaudited Blood TLS or crypto used for firmware paths
- [ ] Hardware, filesystem, and network paths covered by deterministic `MemFs` or mock service tests
