# Steamutil

A SteamOS and Steam Deck terminal toolbox built on the [Linutil](https://github.com/ChrisTitusTech/linutil) Rust TUI architecture.

Steamutil compiles your SteamOS-specific shell scripts and TOML tab metadata directly into a single self-contained binary with live script preview, task flags, confirmation prompts, multi-select queuing, and interactive PTY execution.

## Quick start (on Steam Deck / SteamOS)

Run directly from source in Konsole or over SSH:

```bash
./start.sh
```

Or build and run with Cargo:

```bash
cargo run --package steamutil_tui --bin steamutil
```

Build a release binary:

```bash
cargo build --release --package steamutil_tui --bin steamutil
```

## Project layout

- `core/` (`steamutil_core`): Menu data model, TOML catalog loader, precondition evaluator, config parser, and compile-time embedded script extraction.
- `core/tabs/`: Ordered tabs (`tabs.toml`), SteamOS shared shell helpers (`common-script.sh`, `common-service-script.sh`), and your SteamOS setup scripts.
- `tui/` (`steamutil_tui`, binary `steamutil`): Ratatui terminal interface, CLI, search, syntax-highlighted script preview, confirmation prompts, and PTY runner.
- `xtask/`: Repository automation (`cargo xtask docgen` generates `docs/walkthrough.md`).

## Adding your own SteamOS scripts

1. Drop your script into one of the tab directories under `core/tabs/`:
   - `core/tabs/system-setup/`
   - `core/tabs/applications-setup/`
   - `core/tabs/gaming/`
   - `core/tabs/utils/`
   (Or add a new tab directory and list it in `core/tabs/tabs.toml`.)
2. Source the SteamOS shared helpers at the top of your script:

   ```sh
   #!/bin/sh -e

   . ../common-script.sh

   checkEnv
   # Optional: requireSteamOS
   # Optional: checkFlatpak
   # Optional: checkSudoPassword
   # Optional: disableReadOnly / enableReadOnly
   ```

3. Register the script in that tab's `tab_data.toml`:

   ```toml
   [[data]]
   name = "My SteamOS Setup"
   description = "Short description shown in the Details pane."
   script = "my-steamos-setup.sh"
   task_list = "FM"
   multi_select = true
   ```

4. Validate and regenerate the catalog walkthrough:

   ```bash
   shellcheck core/tabs/system-setup/my-steamos-setup.sh
   cargo test --workspace
   cargo xtask docgen
   ```

## SteamOS helper functions (`core/tabs/common-script.sh`)

- `checkEnv`: Detects architecture (`ARCH`), SteamOS details (`DTYPE`, `IS_STEAMOS`, `IS_STEAMDECK`, `STEAMOS_VERSION`, `STEAMOS_VARIANT`, `READONLY_AVAILABLE`, `FLATPAK_AVAILABLE`), privilege escalation (`ESCALATION_TOOL`), and superuser group (`SUGROUP`).
- `requireSteamOS`: Fails clearly if run outside SteamOS.
- `checkSudoPassword`: Detects if the `deck` user has not yet set a password with `passwd`.
- `isReadOnlyEnabled`, `disableReadOnly`, `enableReadOnly`: Safely manage `steamos-readonly` when rootfs modification is unavoidable.
- `checkFlatpak`: Verifies Flatpak and ensures the Flathub remote is configured.
- `readMenuChoice` / `invalidChoice`: Integrates interactive script menus with the Steamutil TUI.

User-level systemd helpers (`enableUserService`, `startAndEnableUserService`, etc.) are available in `core/tabs/common-service-script.sh`.

## CLI options

| Option | Description |
| --- | --- |
| `-c`, `--config <CONFIG>` | Path to a TOML automation config file |
| `-t`, `--theme <THEME>` | Theme: `default`, `compatible`, `nord`, `tokyo-night`, `one-dark`, `monochrome`, `lucent-orng`, `github`, `material`, `flexoki` |
| `-y`, `--skip-confirmation` | Skip confirmation prompts before running commands |
| `-u`, `--override-validation` | Show all entries, ignoring preconditions (unsafe) |
| `-s`, `--size-bypass` | Bypass minimum terminal size check (90x25) |
| `-m`, `--mouse` | Enable mouse support |
| `-r`, `--bypass-root` | Bypass the root user warning |
| `-h`, `--help` | Print help |

## Keyboard shortcuts

| Keys | Action |
| --- | --- |
| `Up`/`Down` or `k`/`j` | Move selection |
| `Enter` / `Right` | Open category or run command |
| `Esc` / `Left` / `h` | Parent directory |
| `Tab` / `Shift+Tab` | Switch category tab |
| `1`-`9` | Jump to category tab |
| `/` | Search across all tabs |
| `p` | Preview script source |
| `d` | Show full command description |
| `v` | Toggle multi-select mode (`Space` to queue) |
| `t` | Cycle color theme |
| `s` | Toggle background starfield |
| `?` | Help overlay |
| `q` / `Ctrl+C` | Quit |

## License

MIT License. See [LICENSE](LICENSE).
