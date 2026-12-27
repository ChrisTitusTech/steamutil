<!--
Read Contributing Guidelines before opening a PR:
https://github.com/ChrisTitusTech/steamutil/blob/main/.github/CONTRIBUTING.md
-->

## Type of Change
- [ ] New SteamOS script
- [ ] Bug fix
- [ ] TUI / UX improvement
- [ ] Documentation update
- [ ] Refactoring
- [ ] Security fix
- [ ] CI / tooling

## Description

## Related Issues
- Resolves #

## Testing
- Device / SteamOS version:
- Session (Desktop Mode / Game Mode / SSH):
- Checks run (`shellcheck`, `checkbashisms`, `cargo fmt`, `cargo test`, `cargo clippy`, `cargo xtask docgen`):

## Checklist
- [ ] Regenerated `docs/walkthrough.md` via `cargo xtask docgen` (if catalog entries changed)
- [ ] Scripts prefer user-space persistence, or mark `RO` and restore `steamos-readonly`
- [ ] No secrets, tokens, or unrelated changes included

## Screenshots (if applicable)
