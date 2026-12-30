## Summary

Describe what changed and why.

## Checklist

- [ ] `blood check` passes
- [ ] `blood lint` passes
- [ ] `blood test` passes
- [ ] `blood test --fuzz 10` passes
- [ ] `blood build --opt z -o prana` succeeds
- [ ] Zero Arch package installs / zero `unsafe` Blood / no unaudited Blood TLS or crypto used for firmware paths
- [ ] Hardware, filesystem, and network paths covered by deterministic `MemFs` or mock service tests
