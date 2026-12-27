# AGENTS.md

## Purpose

Steamutil is a SteamOS and Steam Deck utility with a Rust-based terminal user
interface and an embedded catalog of SteamOS-customized shell scripts, modeled
after Linutil.

Read `SPEC.md` before making architectural or behavior changes.

`CLAUDE.md`, `GEMINI.md`, and `.github/copilot-instructions.md` only point to
this file. Put new instructions here, not in them.

## Repository layout

- `core/`: Backend library (`steamutil_core`), menu tree, TOML parsing,
  preconditions, config loader, and embedded script extraction.
- `core/tabs/`: Ordered tabs (`tabs.toml`), SteamOS shared shell helpers, tab
  metadata (`tab_data.toml`), and executable scripts.
- `tui/`: Ratatui TUI (`steamutil_tui`, binary `steamutil`), CLI, preview,
  confirmation, and PTY execution.
- `xtask/`: Repository automation (`cargo xtask docgen`).
- `docs/`: Generated catalog walkthrough (`docs/walkthrough.md`).

## Sources of truth

- `SPEC.md` defines product scope, architecture, and requirements.
- `core/tabs/tabs.toml` defines ordered top-level tabs.
- Each `core/tabs/<tab>/tab_data.toml` defines that tab's menu tree.
- `core/src/inner.rs` defines the accepted TOML schema and precondition logic.
- `core/tabs/common-script.sh` defines shared SteamOS environment, Flatpak,
  sudo password, and `steamos-readonly` helpers.
- `core/tabs/common-service-script.sh` defines systemd system and user service
  helpers.
- `tui/src/running_command.rs` defines PTY command batching and menu protocol.
- `tui/src/state.rs` and `tui/src/dashboard.rs` define TUI behavior and task
  flags.

## Shell script conventions (SteamOS)

- Prefer POSIX shell with `#!/bin/sh -e`. Use `#!/bin/bash` only when Bash
  features are strictly required.
- Scripts run with their working directory set to their own extracted parent
  directory. Source shared helpers with the matching relative path:

  ```sh
  . ../common-script.sh
  ```

- Call `checkEnv` before relying on `ARCH`, `DTYPE`, `IS_STEAMOS`,
  `IS_STEAMDECK`, `STEAMOS_VERSION`, `ESCALATION_TOOL`, or `SUGROUP`.
- Prefer persistent user-space approaches (Flatpak, `~/.local`, Distrobox,
  `systemctl --user`) over modifying the immutable SteamOS root filesystem.
- When rootfs writes are necessary, call `disableReadOnly`, mark the catalog
  entry with `RO` in `task_list`, and restore read-only mode with
  `enableReadOnly` (using a cleanup trap where appropriate).
- Call `checkSudoPassword` before elevated operations so `deck` users without a
  password receive clear guidance instead of a confusing sudo failure.
- Use `printf` instead of `echo`, quote expansions, and clean up temporary
  files.

## Supported task flags

- `D`: Disk modifications
- `FI`: Flatpak installation
- `FM`: File modification
- `I`: Privileged installation
- `K`: Kernel modifications
- `MP`: Package manager actions
- `RO`: Read-only FS toggle (`steamos-readonly`)
- `RP`: Package removal
- `SI`: Full system installation
- `SS`: Systemd actions
- `P*`: Privileged prefix (e.g. `PFM`)

## Validation

```bash
cargo fmt --all --check
cargo test --no-fail-fast --workspace
cargo clippy --workspace --all-targets -- -Dwarnings
cargo xtask docgen
```

For shell scripts:

```bash
shellcheck path/to/script.sh
checkbashisms path/to/script.sh
```
