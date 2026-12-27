<div align="center">

# Steamutil

**A simple terminal toolbox for Steam Deck and SteamOS.**

Built on [Linutil](https://github.com/ChrisTitusTech/linutil). Every script is tailored for SteamOS so your setups survive system updates.

![Steamutil running on SteamOS](assets/screenshot.png)

</div>

## Quick start

Open **Konsole** in Desktop Mode (or connect over SSH), then run:

```bash
git clone https://github.com/ChrisTitusTech/steamutil.git
cd steamutil
./start.sh
```

> **Tip:** Before running privileged scripts, set a password for your `deck` account once by running `passwd` in Konsole.

## What's inside

- **System Setup**: Install Homebrew, `gcc`, `make`, `cmake`, `pkgconf`, and `uv` with persistent boot/shell `PATH` settings, plus a read-only SteamOS system info check.
- **Applications Setup**, **Gaming**, and **Utilities**: Clean starter tabs ready for your SteamOS scripts.

Every script can be previewed before you run it, and Steamutil asks for confirmation first. See the [catalog walkthrough](docs/walkthrough.md) for the full list.

## Controls

| Keys | Action |
| --- | --- |
| `Up`/`Down` or `j`/`k` | Move selection |
| `Enter` / `Right` | Open folder or run script |
| `Esc` / `Left` / `h` | Go back |
| `Tab` / `Shift+Tab` | Switch tabs (`1`-`4` jump directly) |
| `/` | Search all scripts |
| `p` | Preview script source |
| `d` | Read full description |
| `v` | Multi-select mode (`Space` to queue) |
| `t` | Cycle color theme |
| `l` | Save output log after a script finishes |
| `?` | Full help |
| `q` / `Ctrl+C` | Quit |

## Useful flags

```bash
./start.sh --help
```

| Flag | What it does |
| --- | --- |
| `-t, --theme <THEME>` | Start with a specific theme (`default`, `compatible`, `nord`, `tokyo-night`, `one-dark`, `monochrome`, `lucent-orng`, `github`, `material`, `flexoki`) |
| `-c, --config <FILE>` | Run a saved TOML config file |
| `-y, --skip-confirmation` | Skip confirmation prompts |
| `-s, --size-bypass` | Run in smaller terminal windows (below 90x25) |
| `-m, --mouse` | Enable mouse clicks and scrolling |

## Adding your own scripts

Scripts live under `core/tabs/` and are registered in each tab's `tab_data.toml`. See [SPEC.md](SPEC.md) and [AGENTS.md](AGENTS.md) for conventions and validation commands.

## License

MIT - see [LICENSE](LICENSE).
