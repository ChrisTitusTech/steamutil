#!/bin/sh -e

# Systemd service helpers for SteamOS (both system and user services).
# Prefer user services when possible because ~/.config/systemd/user survives SteamOS updates.

checkInitManager() {
    if command_exists systemctl; then
        INIT_MANAGER="systemctl"
        printf "%b\n" "${CYAN}Using systemctl to interact with systemd${RC}"
    else
        printf "%b\n" "${RED}systemctl is required on SteamOS systems${RC}"
        exit 1
    fi
}

startService() {
    "$ESCALATION_TOOL" "$INIT_MANAGER" start "$1"
}

stopService() {
    "$ESCALATION_TOOL" "$INIT_MANAGER" stop "$1"
}

enableService() {
    "$ESCALATION_TOOL" "$INIT_MANAGER" enable "$1"
}

disableService() {
    "$ESCALATION_TOOL" "$INIT_MANAGER" disable "$1"
}

startAndEnableService() {
    "$ESCALATION_TOOL" "$INIT_MANAGER" enable --now "$1"
}

isServiceActive() {
    "$ESCALATION_TOOL" "$INIT_MANAGER" is-active --quiet "$1"
}

startUserService() {
    "$INIT_MANAGER" --user start "$1"
}

stopUserService() {
    "$INIT_MANAGER" --user stop "$1"
}

enableUserService() {
    "$INIT_MANAGER" --user enable "$1"
}

disableUserService() {
    "$INIT_MANAGER" --user disable "$1"
}

startAndEnableUserService() {
    "$INIT_MANAGER" --user enable --now "$1"
}

isUserServiceActive() {
    "$INIT_MANAGER" --user is-active --quiet "$1"
}

checkInitManager
