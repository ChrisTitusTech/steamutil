#!/bin/sh -e

. ../common-script.sh

BREW_BASE="/home/linuxbrew"
BREW_PREFIX="${BREW_BASE}/.linuxbrew"
BREW_BIN="${BREW_PREFIX}/bin/brew"
STEAMUTIL_CONFIG_DIR="${HOME}/.config/steamutil"
DEV_ENV_SCRIPT="${STEAMUTIL_CONFIG_DIR}/dev-env.sh"
ENV_D_DIR="${HOME}/.config/environment.d"
ENV_D_FILE="${ENV_D_DIR}/50-steamutil-dev.conf"
# shellcheck disable=SC2016
SOURCE_LINE='[ -f "$HOME/.config/steamutil/dev-env.sh" ] && . "$HOME/.config/steamutil/dev-env.sh"'
TMP_DIR=""

cleanup() {
    if [ -n "${TMP_DIR:-}" ] && [ -d "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT INT TERM

ensureNonRoot() {
    if [ "$(id -u)" = "0" ]; then
        printf "%b\n" "${RED}Run this setup as your regular user (e.g. deck), not as root.${RC}"
        printf "%b\n" "${YELLOW}Homebrew and user-space PATH configuration must be owned by your user account.${RC}"
        exit 1
    fi
}

prepareBrewPrefix() {
    if [ -d "$BREW_PREFIX" ] && [ -w "$BREW_PREFIX" ]; then
        return 0
    fi

    printf "%b\n" "${YELLOW}Preparing ${BREW_PREFIX} (persists across SteamOS updates)...${RC}"
    checkSudoPassword
    "$ESCALATION_TOOL" mkdir -p "$BREW_PREFIX"
    "$ESCALATION_TOOL" chown -R "$(id -un):$(id -gn)" "$BREW_PREFIX"
}

installHomebrew() {
    if [ -x "$BREW_BIN" ]; then
        printf "%b\n" "${GREEN}Homebrew is already installed at ${BREW_PREFIX}.${RC}"
    else
        prepareBrewPrefix
        printf "%b\n" "${YELLOW}Installing Homebrew into ${BREW_PREFIX}...${RC}"
        TMP_DIR=$(mktemp -d)
        brew_installer="${TMP_DIR}/homebrew-install.sh"
        curl -fsSL "https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh" -o "$brew_installer"
        NONINTERACTIVE=1 /bin/bash "$brew_installer"
    fi

    if [ ! -x "$BREW_BIN" ]; then
        printf "%b\n" "${RED}Homebrew installation did not produce ${BREW_BIN}.${RC}"
        exit 1
    fi

    # Activate Homebrew in the current shell session
    eval "$("$BREW_BIN" shellenv sh)"
    printf "%b\n" "${CYAN}Homebrew ready: $(brew --version | head -n 1)${RC}"
}

installBuildTools() {
    BUILD_FORMULAE="gcc make cmake pkgconf"
    MISSING_FORMULAE=""

    for formula in $BUILD_FORMULAE; do
        if ! brew list --formula "$formula" >/dev/null 2>&1; then
            MISSING_FORMULAE="${MISSING_FORMULAE} ${formula}"
        fi
    done

    if [ -n "$MISSING_FORMULAE" ]; then
        printf "%b\n" "${YELLOW}Installing user-space build tools via Homebrew:${MISSING_FORMULAE}${RC}"
        # shellcheck disable=SC2086
        brew install $MISSING_FORMULAE
    else
        printf "%b\n" "${GREEN}Core Homebrew build tools (${BUILD_FORMULAE}) are already installed.${RC}"
    fi
}

installUv() {
    if [ -x "${HOME}/.local/bin/uv" ] || command_exists uv; then
        printf "%b\n" "${GREEN}uv is already installed.${RC}"
    else
        printf "%b\n" "${YELLOW}Installing uv into ${HOME}/.local/bin...${RC}"
        if [ -z "$TMP_DIR" ]; then
            TMP_DIR=$(mktemp -d)
        fi
        uv_installer="${TMP_DIR}/uv-install.sh"
        curl -LsSf "https://astral.sh/uv/install.sh" -o "$uv_installer"
        UV_NO_MODIFY_PATH=1 sh "$uv_installer"
    fi

    PATH="${HOME}/.local/bin:${PATH}"
    export PATH

    if ! command_exists uv; then
        printf "%b\n" "${RED}uv installation completed but 'uv' was not found on PATH.${RC}"
        exit 1
    fi

    printf "%b\n" "${CYAN}uv ready: $(uv --version)${RC}"
}

detectBrewCompilers() {
    DETECTED_CC=""
    DETECTED_CXX=""

    if [ ! -x /usr/bin/cc ]; then
        for candidate in "${BREW_PREFIX}/opt/gcc/bin"/gcc-[0-9]*; do
            if [ -x "$candidate" ]; then
                DETECTED_CC="$candidate"
            fi
        done
        for candidate in "${BREW_PREFIX}/opt/gcc/bin"/g++-[0-9]*; do
            if [ -x "$candidate" ]; then
                DETECTED_CXX="$candidate"
            fi
        done
    fi
}

writeDevEnvScript() {
    mkdir -p "$STEAMUTIL_CONFIG_DIR"
    cat >"$DEV_ENV_SCRIPT" <<'EOF'
# Managed by Steamutil (Dev Tools and Build Environment Setup)

case ":$PATH:" in
    *:"$HOME/.local/bin":*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac

if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
    case ":$PATH:" in
        *:/home/linuxbrew/.linuxbrew/bin:*) ;;
        *) eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv sh)" ;;
    esac
fi

if ! command -v cc >/dev/null 2>&1; then
    for _steamutil_gcc in /home/linuxbrew/.linuxbrew/opt/gcc/bin/gcc-[0-9]*; do
        if [ -x "$_steamutil_gcc" ]; then
            [ -z "${CC:-}" ] && export CC="$_steamutil_gcc"
            case "$(uname -m)" in
                x86_64|amd64)
                    [ -z "${CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER:-}" ] && export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER="$_steamutil_gcc"
                    ;;
                aarch64|arm64)
                    [ -z "${CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER:-}" ] && export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$_steamutil_gcc"
                    ;;
            esac
        fi
    done
    for _steamutil_gxx in /home/linuxbrew/.linuxbrew/opt/gcc/bin/g++-[0-9]*; do
        if [ -x "$_steamutil_gxx" ]; then
            [ -z "${CXX:-}" ] && export CXX="$_steamutil_gxx"
        fi
    done
    unset _steamutil_gcc _steamutil_gxx
fi
EOF
    printf "%b\n" "${CYAN}Wrote ${DEV_ENV_SCRIPT}${RC}"
}

writeSystemdEnvironment() {
    mkdir -p "$ENV_D_DIR"
    {
        printf "# Managed by Steamutil (Dev Tools and Build Environment Setup)\n"
        printf "HOMEBREW_PREFIX=%s\n" "$BREW_PREFIX"
        printf "HOMEBREW_CELLAR=%s/Cellar\n" "$BREW_PREFIX"
        printf "HOMEBREW_REPOSITORY=%s/Homebrew\n" "$BREW_PREFIX"
        # shellcheck disable=SC2016
        printf 'PATH=%s/bin:%s/sbin:%s/.local/bin:${PATH:-/usr/local/sbin:/usr/local/bin:/usr/bin}\n' \
            "$BREW_PREFIX" "$BREW_PREFIX" "$HOME"
        if [ -n "$DETECTED_CC" ]; then
            printf "CC=%s\n" "$DETECTED_CC"
            case "$ARCH" in
                x86_64)
                    printf "CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER=%s\n" "$DETECTED_CC"
                    ;;
                aarch64)
                    printf "CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=%s\n" "$DETECTED_CC"
                    ;;
            esac
        fi
        if [ -n "$DETECTED_CXX" ]; then
            printf "CXX=%s\n" "$DETECTED_CXX"
        fi
    } >"$ENV_D_FILE"

    printf "%b\n" "${CYAN}Wrote boot environment ${ENV_D_FILE}${RC}"

    # Refresh the running user systemd manager environment when available
    if command_exists systemctl && [ -d /run/systemd/system ]; then
        systemctl --user import-environment PATH HOMEBREW_PREFIX HOMEBREW_CELLAR HOMEBREW_REPOSITORY >/dev/null 2>&1 || true
    fi
}

ensureShellHook() {
    rc_file="$1"

    if [ -f "$rc_file" ] && grep -Fq "steamutil/dev-env.sh" "$rc_file"; then
        printf "%b\n" "${CYAN}Shell hook already present in ${rc_file}${RC}"
        return 0
    fi

    # Avoid mutating symlinked dotfile repos (e.g. mybash) if they already configure both paths
    if [ -L "$rc_file" ] && [ -r "$rc_file" ]; then
        if grep -Fq "/home/linuxbrew/.linuxbrew/bin" "$rc_file" && grep -Fq ".local/bin" "$rc_file"; then
            printf "%b\n" "${CYAN}Skipping symlinked ${rc_file} (already configures Homebrew and ~/.local/bin)${RC}"
            return 0
        fi
    fi

    if [ ! -e "$rc_file" ]; then
        : >"$rc_file"
    fi

    if [ ! -w "$rc_file" ]; then
        printf "%b\n" "${YELLOW}Skipping ${rc_file}: file is not writable.${RC}"
        return 0
    fi

    printf "\n# Steamutil dev tools and build environment\n%s\n" "$SOURCE_LINE" >>"$rc_file"
    printf "%b\n" "${CYAN}Added Steamutil dev-env hook to ${rc_file}${RC}"
}

configureFishEnvironment() {
    if ! command_exists fish && [ ! -d "${HOME}/.config/fish" ]; then
        return 0
    fi

    fish_conf_dir="${HOME}/.config/fish/conf.d"
    fish_conf_file="${fish_conf_dir}/50-steamutil-dev.fish"
    mkdir -p "$fish_conf_dir"
    cat >"$fish_conf_file" <<'EOF'
# Managed by Steamutil (Dev Tools and Build Environment Setup)
if test -d "$HOME/.local/bin"
    fish_add_path -g "$HOME/.local/bin"
end
if test -x /home/linuxbrew/.linuxbrew/bin/brew
    /home/linuxbrew/.linuxbrew/bin/brew shellenv fish | source
end
EOF
    printf "%b\n" "${CYAN}Wrote Fish boot/shell config ${fish_conf_file}${RC}"
}

configureBootPath() {
    detectBrewCompilers
    writeDevEnvScript
    writeSystemdEnvironment

    # Login and interactive POSIX / Bash profiles
    ensureShellHook "${HOME}/.profile"
    ensureShellHook "${HOME}/.bash_profile"
    ensureShellHook "${HOME}/.bashrc"

    # Zsh profiles if zsh is installed or already configured
    if command_exists zsh || [ -f "${HOME}/.zprofile" ] || [ -f "${HOME}/.zshrc" ]; then
        ensureShellHook "${HOME}/.zprofile"
        ensureShellHook "${HOME}/.zshrc"
    fi

    # Fish drop-in if fish is installed or already configured
    configureFishEnvironment
}

printSummary() {
    printf "\n%b\n" "${GREEN}=== Dev Tools and Build Environment Setup Complete ===${RC}"
    printf "Homebrew : %s\n" "$(command -v brew)"
    printf "uv       : %s (%s)\n" "$(command -v uv)" "$(uv --version)"
    if [ -n "$DETECTED_CC" ]; then
        printf "Compiler : %s\n" "$DETECTED_CC"
    elif command_exists cc; then
        printf "Compiler : %s\n" "$(command -v cc)"
    fi
    printf "Boot env : %s\n" "$ENV_D_FILE"
    printf "Shell env: %s\n" "$DEV_ENV_SCRIPT"
    printf "\n%b\n" "${YELLOW}Open a new terminal or reboot to pick up the updated default PATH everywhere.${RC}"
    printf "%b\n" "${CYAN}To load it in your current shell immediately, run:${RC}"
    printf "  . \"%s\"\n" "$DEV_ENV_SCRIPT"
}

checkEnv
ensureNonRoot
checkCommandRequirements "git tar gzip bash"
installHomebrew
installBuildTools
installUv
configureBootPath
printSummary
