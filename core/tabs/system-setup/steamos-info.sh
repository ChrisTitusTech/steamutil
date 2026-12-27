#!/bin/sh -e

. ../common-script.sh

showSteamOSInfo() {
    printf "%b\n" "${CYAN}=== Steamutil System Info ===${RC}"
    printf "OS ID           : %s\n" "${DTYPE}"
    printf "SteamOS Version : %s\n" "${STEAMOS_VERSION}"
    printf "Variant         : %s\n" "${STEAMOS_VARIANT}"
    printf "Steam Deck      : %s\n" "${IS_STEAMDECK}"
    printf "Architecture    : %s\n" "${ARCH}"
    printf "Kernel          : %s\n" "$(uname -r)"
    printf "Session Type    : %s\n" "${XDG_SESSION_TYPE:-tty}"

    if [ "${READONLY_AVAILABLE}" = "true" ]; then
        if isReadOnlyEnabled; then
            printf "Read-Only Root  : %b\n" "${GREEN}enabled${RC}"
        else
            printf "Read-Only Root  : %b\n" "${YELLOW}disabled${RC}"
        fi
    else
        printf "Read-Only Root  : %s\n" "not available (non-SteamOS host)"
    fi

    if [ "${FLATPAK_AVAILABLE}" = "true" ]; then
        printf "Flatpak         : %b\n" "${GREEN}available${RC}"
    else
        printf "Flatpak         : %b\n" "${YELLOW}not installed${RC}"
    fi

    printf "\n%b\n" "${CYAN}Storage Usage:${RC}"
    df -h / /home 2>/dev/null || df -h /
}

checkEnv
showSteamOSInfo
