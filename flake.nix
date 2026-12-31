{
  description = "UEFI firmware for the Lenovo Xiaoxin Pad Pro GT (TB710FU)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (
          system: f nixpkgs.legacyPackages.${system}
        );
    in
    {
      packages = forAllSystems (pkgs: rec {
        default = pkgs.callPackage ./package.nix { };
        # For tools/qemu.sh
        qemu = default.override {
          forQemu = true;
          fallback = second;
        };
        qemu-write-test = qemu.override { features = [ "write-test" ]; };
        qemu-crash = qemu.override {
          showLog = true;
          features = [ "crash" ];
        };
        # Only leaves a sign that it was started
        second =
          pkgs.runCommand "second.bin"
            {
              nativeBuildInputs = [
                pkgs.llvmPackages_19.llvm
                pkgs.llvmPackages_19.clang-unwrapped
              ];
            }
            ''
              clang --target=aarch64-none-elf -c ${./tools/second.S} -o second.o
              llvm-objcopy -O binary -j .text second.o $out
            '';
      });

      devShells = forAllSystems (
        pkgs:
        let
          firmware = pkgs.callPackage ./package.nix { };
        in
        {
          default = pkgs.mkShell {
            packages = [
              firmware.toolchain
              pkgs.dosfstools
              pkgs.dtc
              pkgs.mtools
              pkgs.python3
              pkgs.qemu
              pkgs.util-linux
            ];
            # cargo --config "$CARGO_CONFIG" uses the crates with our patches
            CARGO_CONFIG = firmware.cargoConfig;
            SYSTEMD_BOOT = "${nixpkgs.legacyPackages.aarch64-linux.systemd}/lib/systemd/boot/efi/systemd-bootaa64.efi";
          };
        }
      );

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
