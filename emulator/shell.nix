# Everything for the scripts in this folder, and for tools/check.sh
{ pkgs, systemd }:
let
  firmware = pkgs.callPackage ../package.nix { };
  inherit (import ./. { inherit pkgs firmware; }) qemu;
in
pkgs.mkShell {
  packages = [
    firmware.toolchain
    pkgs.dosfstools
    pkgs.dtc
    pkgs.mtools
    pkgs.python3
    pkgs.qemu
    pkgs.util-linux
  ];
  # cargo --config <file> uses the crates with our patches
  CARGO_CONFIG = firmware.cargoConfig;
  CARGO_CONFIG_QEMU = qemu.cargoConfig;
  SYSTEMD_BOOT = "${systemd}/lib/systemd/boot/efi/systemd-bootaa64.efi";
}
