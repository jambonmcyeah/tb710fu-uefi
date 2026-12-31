# The version of Rust in rust-toolchain.toml, which Patina needs
{ pkgs }:
let
  fenix = import (fetchTarball {
    url = "https://github.com/nix-community/fenix/archive/d5e5055f2e7109b55df0c4ef32187ecf7cd4830f.tar.gz";
    sha256 = "1hfldrx90lkxmjzvyimhg4v3zya4gzrs4a86x4577627ns33cak3";
  }) { inherit pkgs; };
  version = {
    channel = "1.99.1";
    sha256 = "sha256-+xUr6Al1wZSqX8aEsq7DpuFOK4Ve/i+qTl+K5uWQ9GM=";
  };
  host = fenix.toolchainOf version;
in
fenix.combine [
  host.cargo
  host.clippy
  host.rustc
  host.rustfmt
  (fenix.targets.aarch64-unknown-uefi.toolchainOf version).rust-std
]
