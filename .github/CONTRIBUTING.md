# Contributing to Steamutil

Thanks for helping improve Steamutil! Please read [SPEC.md](../SPEC.md) and
[AGENTS.md](../AGENTS.md) before opening a pull request.

## Prerequisites

- Rust toolchain (`cargo` and `rustc`) from [rust-lang.org](https://www.rust-lang.org/tools/install)
- `shellcheck` and `checkbashisms` for validating shell scripts
- A Steam Deck or SteamOS environment for testing SteamOS-specific scripts

## Getting started

```bash
git clone https://github.com/YOUR_USERNAME/steamutil.git
cd steamutil
./start.sh
```

## Adding a SteamOS script

1. Place your script under the right category in `core/tabs/` (`system-setup/`,
   `applications-setup/`, `gaming/`, or `utils/`).
2. Prefer POSIX shell (`#!/bin/sh -e`) and source `../common-script.sh`. Call
   `checkEnv` before relying on detected SteamOS variables.
3. Prefer persistent user-space approaches (Homebrew, Flatpak, `~/.local`,
   Distrobox, `systemctl --user`) over modifying the immutable SteamOS root
   filesystem.
4. If rootfs writes are truly required, call `disableReadOnly` /
   `enableReadOnly`, mark the entry with `RO` in `task_list`, and call
   `checkSudoPassword` first.
5. Register the script in that tab's `tab_data.toml` with a clear `name`,
   `description`, `script`, and `task_list`.
6. Run `cargo xtask docgen` to regenerate `docs/walkthrough.md`.

## Validation before opening a PR

```bash
shellcheck path/to/your-script.sh
checkbashisms path/to/your-script.sh
cargo fmt --all --check
cargo test --no-fail-fast --workspace
cargo clippy --workspace --all-targets -- -Dwarnings
cargo xtask docgen
```

## Pull request tips

- Keep PRs small, focused, and easy to review.
- Use clear imperative commit messages (e.g. `Add Flatpak backup script`).
- Test changes on real Steam Deck / SteamOS hardware when possible and note
  your SteamOS version and model in the PR description.
- Never include credentials, tokens, or personal paths/secrets.

## License

By contributing to Steamutil, you agree that your contributions will be
licensed under the project's [MIT License](../LICENSE).
