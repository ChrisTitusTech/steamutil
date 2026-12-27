#!/bin/sh -e

# shellcheck disable=SC2034

RC='\033[0m'
RED='\033[31m'
YELLOW='\033[33m'
CYAN='\033[36m'
GREEN='\033[32m'

# Tell the TUI precisely when a script is waiting for a menu selection.
# Outside Steamutil this behaves like ordinary read -r, with no control output.
readMenuChoice() {
    if [ "${STEAMUTIL_MENU_PROTOCOL:-}" = "1" ]; then
        printf '\033]777;steamutil;menu\007'
    fi
    steamutil_menu_status=0
    read -r "$1" || steamutil_menu_status=$?
    if [ "${STEAMUTIL_MENU_PROTOCOL:-}" = "1" ]; then
        printf '\033]777;steamutil;running\007'
    fi
    return "$steamutil_menu_status"
}

command_exists() {
    for _steamutil_dir in "${HOME:+$HOME/.local/share/flatpak/exports/bin}" "/var/lib/flatpak/exports/bin" "${HOME:+$HOME/.local/bin}"; do
        [ -n "$_steamutil_dir" ] || continue
        case ":$PATH:" in
            *:"$_steamutil_dir":*) ;;
            *) PATH="${PATH:+$PATH:}${_steamutil_dir}" ;;
        esac
    done
    unset _steamutil_dir
    export PATH

    for _steamutil_cmd in "$@"; do
        command -v "$_steamutil_cmd" >/dev/null 2>&1 || {
            unset _steamutil_cmd
            return 1
        }
    done
    unset _steamutil_cmd
    return 0
}

# Exit for a choice that is not on the menu. Steamutil shows "Invalid!" for
# this status, so the script prints nothing itself.
invalidChoice() {
    exit 64
}

checkArch() {
    case "$(uname -m)" in
        x86_64 | amd64) ARCH="x86_64" ;;
        aarch64 | arm64) ARCH="aarch64" ;;
        *) printf "%b\n" "${RED}Unsupported architecture: $(uname -m)${RC}" && exit 1 ;;
    esac

    printf "%b\n" "${CYAN}System architecture: ${ARCH}${RC}"
}

checkSteamOS() {
    DTYPE="unknown"
    IS_STEAMOS="false"
    IS_STEAMDECK="false"
    STEAMOS_VERSION="unknown"
    STEAMOS_VARIANT="unknown"

    if [ -f /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        DTYPE="${ID:-unknown}"
        STEAMOS_VERSION="${VERSION_ID:-unknown}"
        STEAMOS_VARIANT="${VARIANT_ID:-unknown}"
    fi

    if [ "$DTYPE" = "steamos" ]; then
        IS_STEAMOS="true"
    fi
    if [ "$STEAMOS_VARIANT" = "steamdeck" ]; then
        IS_STEAMDECK="true"
    fi

    if command_exists steamos-readonly; then
        READONLY_AVAILABLE="true"
    else
        READONLY_AVAILABLE="false"
    fi

    if command_exists flatpak; then
        FLATPAK_AVAILABLE="true"
    else
        FLATPAK_AVAILABLE="false"
    fi
}

requireSteamOS() {
    if [ "${IS_STEAMOS:-false}" != "true" ]; then
        printf "%b\n" "${RED}This utility requires SteamOS (detected: ${DTYPE:-unknown}).${RC}"
        exit 1
    fi
}

isRun0Supported() {
    if [ ! -d /run/systemd/system ]; then
        printf "%b\n" "${YELLOW}Skipping run0: system is not booted with systemd${RC}"
        return 1
    fi
    if ! command_exists systemctl || ! systemctl cat polkit.service >/dev/null 2>&1; then
        printf "%b\n" "${YELLOW}Skipping run0: polkit.service is not available${RC}"
        return 1
    fi
    run0_ver=$(run0 --version 2>/dev/null | sed -n '1s/^systemd \([0-9][0-9]*\).*/\1/p')
    if [ -z "$run0_ver" ]; then
        printf "%b\n" "${YELLOW}Skipping run0: could not determine systemd version${RC}"
        return 1
    fi
    if [ "$run0_ver" -lt 257 ]; then
        printf "%b\n" "${YELLOW}Skipping run0: requires systemd 257 or newer (found ${run0_ver})${RC}"
        return 1
    fi
    return 0
}

checkEscalationTool() {
    if [ -z "${ESCALATION_TOOL_CHECKED:-}" ]; then
        if [ "$(id -u)" = "0" ]; then
            ESCALATION_TOOL="env"
            ESCALATION_TOOL_CHECKED=true
            printf "%b\n" "${CYAN}Running as root, no escalation needed${RC}"
            return 0
        fi

        ESCALATION_TOOLS='sudo doas run0'
        for tool in ${ESCALATION_TOOLS}; do
            if command_exists "${tool}"; then
                if [ "${tool}" = "run0" ] && ! isRun0Supported; then
                    continue
                fi
                ESCALATION_TOOL=${tool}
                printf "%b\n" "${CYAN}Using ${tool} for privilege escalation${RC}"
                ESCALATION_TOOL_CHECKED=true
                return 0
            fi
        done

        printf "%b\n" "${RED}Can't find a supported escalation tool${RC}"
        exit 1
    fi
}

# SteamOS ships with no password set on the default 'deck' account.
# Call this before running privileged commands that require sudo authentication.
checkSudoPassword() {
    if [ "$(id -u)" = "0" ]; then
        return 0
    fi
    if command_exists passwd; then
        passwd_state=$(passwd -S "$(id -un)" 2>/dev/null | awk '{print $2}')
        if [ "$passwd_state" = "NP" ]; then
            printf "%b\n" "${RED}No password is set for user '$(id -un)'.${RC}"
            printf "%b\n" "${YELLOW}Set a password first by running 'passwd' in Konsole, then re-run this script.${RC}"
            exit 1
        fi
    fi
}

isReadOnlyEnabled() {
    if ! command_exists steamos-readonly; then
        return 1
    fi
    ro_status=$(steamos-readonly status 2>/dev/null || true)
    [ "$ro_status" = "enabled" ]
}

disableReadOnly() {
    if ! command_exists steamos-readonly; then
        printf "%b\n" "${YELLOW}steamos-readonly not found; skipping read-only filesystem unlock.${RC}"
        return 0
    fi
    checkSudoPassword
    if isReadOnlyEnabled; then
        STEAMOS_RO_WAS_ENABLED="true"
        printf "%b\n" "${YELLOW}Disabling SteamOS read-only root filesystem...${RC}"
        "$ESCALATION_TOOL" steamos-readonly disable
    else
        STEAMOS_RO_WAS_ENABLED="false"
        printf "%b\n" "${CYAN}SteamOS read-only root filesystem is already disabled.${RC}"
    fi
}

enableReadOnly() {
    if ! command_exists steamos-readonly; then
        return 0
    fi
    if [ "${STEAMOS_RO_WAS_ENABLED:-true}" = "true" ]; then
        printf "%b\n" "${YELLOW}Re-enabling SteamOS read-only root filesystem...${RC}"
        "$ESCALATION_TOOL" steamos-readonly enable
    fi
}

checkFlatpak() {
    if ! command_exists flatpak; then
        printf "%b\n" "${RED}Flatpak is not installed on this system.${RC}"
        exit 1
    fi

    if ! flatpak remotes 2>/dev/null | awk '{print $1}' | grep -qx "flathub"; then
        printf "%b\n" "${YELLOW}Adding Flathub user remote...${RC}"
        flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
    else
        printf "%b\n" "${CYAN}Flatpak and Flathub are available${RC}"
    fi
}

checkCommandRequirements() {
    REQUIREMENTS=$1
    for req in ${REQUIREMENTS}; do
        if ! command_exists "${req}"; then
            printf "%b\n" "${RED}To run me, you need: ${REQUIREMENTS}${RC}"
            exit 1
        fi
    done
}

checkSuperUser() {
    SUPERUSERGROUP='wheel sudo root'
    USER_GROUPS=$(id -nG)
    SUGROUP=""
    for sug in ${SUPERUSERGROUP}; do
        case " ${USER_GROUPS} " in
            *" ${sug} "*)
                SUGROUP=${sug}
                printf "%b\n" "${CYAN}Super user group: ${SUGROUP}${RC}"
                break
                ;;
        esac
    done

    if [ -z "$SUGROUP" ]; then
        printf "%b\n" "${RED}You need to be a member of a superuser group (wheel, sudo, or root) to run me!${RC}"
        exit 1
    fi
}

checkCurrentDirectoryWritable() {
    GITPATH="$(dirname "$(realpath "$0")")"
    if [ ! -w "$GITPATH" ]; then
        printf "%b\n" "${RED}Can't write to $GITPATH${RC}"
        exit 1
    fi
}

checkEnv() {
    checkArch
    checkSteamOS
    checkEscalationTool
    checkCommandRequirements "curl groups $ESCALATION_TOOL"
    checkCurrentDirectoryWritable
    checkSuperUser
}
