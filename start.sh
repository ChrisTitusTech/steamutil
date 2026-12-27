#!/bin/sh -e

# Prevent execution if this script was only partially downloaded
{
rc='\033[0m'
red='\033[0;31m'

check() {
    exit_code=$1
    message=$2

    if [ "$exit_code" -ne 0 ]; then
        printf '%sERROR: %s%s\n' "$red" "$message" "$rc" >&2
        exit 1
    fi

    unset exit_code
    unset message
}

SCRIPT_DIR=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
if [ -f "$SCRIPT_DIR/Cargo.toml" ] && command -v cargo >/dev/null 2>&1; then
    TARGET_DIR=${CARGO_TARGET_DIR:-"$HOME/.cache/steamutil/target"}
    mkdir -p "$TARGET_DIR"
    check $? "Preparing build cache"

    cd "$SCRIPT_DIR"
    check $? "Entering steamutil directory"

    CARGO_TARGET_DIR="$TARGET_DIR" cargo run -p steamutil_tui --bin steamutil -- "$@"
    check $? "Running steamutil from source"
    exit 0
fi

findArch() {
    case "$(uname -m)" in
        x86_64|amd64) arch="x86_64" ;;
        aarch64|arm64) arch="aarch64" ;;
        *) check 1 "Unsupported architecture" ;;
    esac
}

getUrl() {
    case "${arch}" in
        x86_64) printf "%s\n" "https://github.com/ChrisTitusTech/steamutil/releases/latest/download/steamutil" ;;
        *) check 1 "Prebuilt releases are currently published for x86_64 only." ;;
    esac
}

findArch
url=$(getUrl)
temp_file=$(mktemp)
check $? "Creating the temporary file"
trap 'rm -f "$temp_file"' EXIT
trap 'rm -f "$temp_file"; exit 130' INT
trap 'rm -f "$temp_file"; exit 143' TERM

curl -fsL "$url" -o "$temp_file"
check $? "Downloading steamutil"

chmod +x "$temp_file"
check $? "Making steamutil executable"

"$temp_file" "$@"
check $? "Executing steamutil"

rm -f "$temp_file"
check $? "Deleting the temporary file"
} # End of wrapping
