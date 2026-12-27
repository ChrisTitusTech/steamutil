# Steamutil Technical Specification

## 1. Product definition

Steamutil is a terminal-based SteamOS and Steam Deck utility built on the
Linutil architecture. It provides a searchable, organized catalog of
SteamOS-specific setup, application, gaming, and maintenance scripts.

The product consists of:

- A Rust TUI (`steamutil_tui`) that presents commands, previews their source,
  confirms execution, and displays live pseudo-terminal output.
- A Rust core library (`steamutil_core`) that loads TOML catalog metadata,
  evaluates preconditions, and embeds the script catalog at compile time.
- SteamOS-customized shell scripts that respect SteamOS's immutable root
  filesystem and persistence model.
- Shared shell helpers (`common-script.sh`, `common-service-script.sh`) that
  centralize SteamOS detection, read-only rootfs handling, Flatpak checks,
  sudo password checks, and systemd system/user service management.

## 2. SteamOS design principles

Steamutil scripts should be designed for SteamOS first:

1. Prefer user-space installs and configuration under `/home`, Flatpak,
   Distrobox, or `~/.config/systemd/user` so setups survive SteamOS OS updates.
2. Only unlock `steamos-readonly` when rootfs modification is explicitly
   required; mark such entries with the `RO` task flag and restore read-only
   status afterward.
3. Check for a configured `deck` sudo password (`checkSudoPassword`) before
   invoking privileged commands.
4. Ship as a single self-contained binary with scripts embedded at compile time.
5. Keep interactive terminal behavior intact inside the PTY.

## 3. System architecture

| Component | Responsibility |
| --- | --- |
| `core` | Data model, TOML parsing, precondition evaluation, embedded assets, temporary extraction, and user config |
| `tui` | CLI, rendering, navigation, search, preview, confirmation, selection, PTY execution, and output display |
| `xtask` | Repository automation (`cargo xtask docgen`) |
| `core/tabs` | Tab definitions, utility metadata, shared SteamOS shell helpers, and executable scripts |

## 4. Command catalog schema

`core/tabs/tabs.toml` lists top-level tab directories in display order. Each
directory contains a `tab_data.toml`:

```toml
name = "Tab Display Name"

[[data]]
name = "Category or Command"
description = "User-facing description"
script = "example.sh"
task_list = "FM"
multi_select = true
```

- Each entry defines exactly one of `entries`, `script`, or `command`.
- Empty tabs are allowed (`data = []` or omitted `data`).
- Supported preconditions: `environment`, `containing_file`, `command_exists`,
  `file_exists`.
- Supported task flags: `D`, `FI`, `FM`, `I`, `K`, `MP`, `RO`, `RP`, `SI`,
  `SS`, and `P*` privileged prefix.

## 5. Configuration and automation

Steamutil accepts a TOML config via `--config <path>`:

- `auto_execute`: List of leaf command display names to run.
- `skip_confirmation`: Boolean.
- `size_bypass`: Boolean.

Unknown configuration fields are rejected.

## 6. Validation requirements

Rust checks:

```bash
cargo fmt --all --check
cargo test --no-fail-fast --workspace
cargo clippy --workspace --all-targets -- -Dwarnings
```

Shell checks:

```bash
shellcheck path/to/script.sh
checkbashisms path/to/script.sh
```

Catalog docs:

```bash
cargo xtask docgen
```
