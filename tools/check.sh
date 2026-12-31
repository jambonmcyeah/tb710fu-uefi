#!/usr/bin/env bash
# In the shell of the flake: lints and formatting
set -eu
cd "$(dirname "$0")/.."
check() { # <folder> <configuration of cargo> <features>
  (
    cd "$1"
    cargo fmt --check
    cargo clippy -q --locked --config "$2" --target aarch64-unknown-uefi --features "$3" -- -D warnings
  )
}
check tb710fuPkg/DxeCore "$CARGO_CONFIG" ""
check tb710fuPkg/DxeCore "$CARGO_CONFIG" screen
check emulator/tb710fuQemuPkg/DxeCore "$CARGO_CONFIG_QEMU" write-test
