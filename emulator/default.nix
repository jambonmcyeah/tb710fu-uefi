# The firmware for the virt machine of QEMU, with everything that does not depend
# on the hardware of the tablet
{
  pkgs,
  firmware ? pkgs.callPackage ../package.nix { },
}:
let
  board = {
    pname = "tb710fu-uefi-qemu";
    platform = "tb710fuQemuPkg/tb710fuQemu.dsc";
    core = "emulator/tb710fuQemuPkg/DxeCore";
    lockFile = ./tb710fuQemuPkg/DxeCore/Cargo.lock;
    packages = [
      ../tb710fuPkg
      ./tb710fuQemuPkg
    ];
  };
  # Only leaves a sign that it was started
  second =
    pkgs.runCommand "second.bin"
      {
        nativeBuildInputs = [
          pkgs.llvmPackages_19.clang-unwrapped
          pkgs.llvmPackages_19.llvm
        ];
      }
      ''
        clang --target=aarch64-none-elf -c ${./second.S} -o second.o
        llvm-objcopy -O binary -j .text second.o $out
      '';
  qemu =
    features:
    firmware.override {
      inherit board features;
      fallback = second;
    };
in
{
  qemu = qemu [ ];
  # Overwrites the end of the second disk and checks it
  qemu-write-test = qemu [ "write-test" ];
  # Fails on purpose, so that the second payload starts
  qemu-crash = qemu [
    "crash"
    "screen"
  ];
}
