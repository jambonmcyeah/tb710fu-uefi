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
      packages = forAllSystems (
        pkgs:
        {
          default = pkgs.callPackage ./package.nix { };
        }
        // import ./emulator { inherit pkgs; }
      );

      devShells = forAllSystems (pkgs: {
        default = import ./emulator/shell.nix {
          inherit pkgs;
          systemd = nixpkgs.legacyPackages.aarch64-linux.systemd;
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
