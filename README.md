# tb710fu-uefi

UEFI firmware for the Lenovo Xiaoxin Pad Pro GT (TB710FU, 12 GB), started by its
original boot loader in place of the kernel. The bootloader has to be unlocked.

* The DXE core is [Patina](https://github.com/OpenDevicePartnership/patina), in Rust.
* The drivers for the hardware are in Rust too, and most of them are not only for
  this tablet: [patina-mobile-drivers](https://github.com/jambonmcyeah/patina-mobile-drivers).
* The rest is EDK2, as in [Mu-Silicium](https://github.com/Project-Silicium/Mu-Silicium).

It shows a boot loader like systemd-boot on the screen, takes the volume keys and
the power button as arrow keys and Enter, and starts `\EFI\BOOT\BOOTAA64.EFI` from
the first unit of the storage. The other units, which have the boot chain of the
tablet, are not visible. Only NixOS was tested.

Not there yet: USB, touch, ACPI tables, variables that survive a restart, and the
version with 8 GB. Windows and macOS can't start.

## Build

    nix build github:jambonmcyeah/tb710fu-uefi

`result/firmware.bin` has the header of an uncompressed arm64 kernel. Packed as an
Android boot image (version 4, without a ramdisk), it goes to `boot_a`:

    fastboot flash boot_a boot.img

Keep the original image of `boot_a`, which is the way back.

`package.nix` can also put a second payload in the image, for example U-Boot:
`firmware.override { fallback = "${uboot}/u-boot.bin"; }`. It starts if the firmware
did not get as far as an operating system the last time.

## After a crash

The log is in the memory for ramoops at 0xac380000. Linux shows it at the next start
as `/sys/fs/pstore/pmsg-ramoops-0`, if its devicetree has the same zones there: one
record of 256 KiB, a console of 256 KiB, 512 KiB for pmsg, and 64 bytes of error
correction. The log of the Linux before is `console-ramoops-0`.

## What is where

* `tb710fuPkg`: the firmware for the tablet. `DxeCore/src/lib.rs` has what does not
  depend on the hardware, `tablet.rs` has the rest.
* `emulator`: a second board package that runs the same firmware in QEMU's virt
  machine, and scripts for tests. Nothing of it gets into the firmware of the tablet.
* `patches`: for Patina, `arm-gic`, `compile-time-macros` and Mu-Silicium.

## Test

In `nix develop`, with a kernel for arm64:

    emulator/disk.sh Image
    emulator/qemu.sh $(nix build .#qemu --print-out-paths)/firmware.bin 30
    tools/check.sh

The logs and a picture of the screen are in `emulator/test/out` then. `UFS=1` uses a
UFS disk, and `POWER=16` presses the power button after 16 seconds.
`.#qemu-write-test` overwrites the end of the second disk with `UFS=1` and checks it,
and `.#qemu-crash` fails on purpose, to start the second payload.

## Origin

The board package began as a part of
[unixnu-tb710uefi](https://github.com/limingerf/unixnu-tb710uefi) by limingerf,
Rayalexs and others. The memory map is from there and from
[UniXNU-tb710fu](https://github.com/bmk-keyeast/UniXNU-tb710fu). Claude, an AI
model, wrote most of the rest, tested on one tablet.
