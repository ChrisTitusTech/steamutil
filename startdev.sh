#!/bin/sh -e

# Prevent execution if this script was only partially downloaded
{
RC='\033[0m'
RED='\033[0;31m'

get_latest_release() {
    latest_release=$(curl -s https://api.github.com/repos/ChrisTitusTech/steamutil/releases |
        grep "tag_name" |
        head -n 1 |
        sed -E 's/.*"tag_name": "([^"]+)".*/\1/')
    if [ -z "$latest_release" ]; then
        printf "%b\n" "Error fetching release data" >&2
        return 1
    fi
    printf "%b\n" "$latest_release"
}

redirect_to_latest_pre_release() {
    latest_release=$(get_latest_release || true)
    if [ -n "$latest_release" ]; then
        url="https://github.com/ChrisTitusTech/steamutil/releases/download/$latest_release/steamutil"
    else
        printf "%b\n" 'Unable to determine latest pre-release version.' >&2
        printf "%b\n" "Using latest Full Release"
        url="https://github.com/ChrisTitusTech/steamutil/releases/latest/download/steamutil"
    fi
    addArch
    printf "%b\n" "Using URL: $url"
}

check() {
    exit_code=$1
    message=$2

    if [ "$exit_code" -ne 0 ]; then
        printf "%b\n" "${RED}ERROR: $message${RC}" >&2
        exit 1
    fi
}

addArch() {
    case "${arch}" in
        x86_64) ;;
        *) check 1 "Prebuilt releases are currently published for x86_64 only." ;;
    esac
}

findArch() {
    case "$(uname -m)" in
        x86_64|amd64) arch="x86_64" ;;
        aarch64|arm64) arch="aarch64" ;;
        *) check 1 "Unsupported architecture" ;;
    esac
}

findArch
redirect_to_latest_pre_release

TMPFILE=$(mktemp)
check $? "Creating the temporary file"
trap 'rm -f "$TMPFILE"' EXIT
trap 'rm -f "$TMPFILE"; exit 130' INT
trap 'rm -f "$TMPFILE"; exit 143' TERM

printf "%b\n" "Downloading steamutil from $url"
curl -fsL "$url" -o "$TMPFILE"
check $? "Downloading steamutil"

chmod +x "$TMPFILE"
check $? "Making steamutil executable"

"$TMPFILE" "$@"
check $? "Executing steamutil"

rm -f "$TMPFILE"
check $? "Deleting the temporary file"
} # End of wrapping
