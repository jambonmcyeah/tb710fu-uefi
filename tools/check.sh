#!/usr/bin/env bash
# In the shell of the flake: lints and formatting
set -eu
cd "$(dirname "$0")/.."
cargo fmt --all --check
cd tb710fuPkg/DxeCore
for features in tablet,screen write-test; do
  cargo clippy -q --locked --config "$CARGO_CONFIG" --target aarch64-unknown-uefi --features "$features" -- -D warnings
done
