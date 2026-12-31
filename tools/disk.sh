#!/usr/bin/env bash
# disk.sh <kernel> [initrd]: makes the disks and the devicetrees for qemu.sh in test/
# CMDLINE, MENU (seconds), DEFAULT and ENTRY (names of the entry) change what the menu starts
set -euo pipefail; kernel=$(realpath "$1"); initrd=${2:+$(realpath "$2")}; t=$(dirname "$0")/../test; mkdir -p "$t"; cd "$t"
qemu-system-aarch64 -M virt,gic-version=3,highmem-ecam=off,memory-backend=ram,dumpdtb=base.dtb -cpu cortex-a76 -smp 4 -m 44G -object memory-backend-ram,id=ram,size=44G,reserve=off -display none >/dev/null 2>&1
dtc -q -I dtb -O dts base.dtb > base.dts
cat base.dts - > os.dts <<'D'
/ { reserved-memory { #address-cells = <2>; #size-cells = <2>; ranges;
	ramoops@ac300000 { compatible = "ramoops"; reg = <0 0xac300000 0 0x100000>; record-size = <0x40000>; console-size = <0x40000>; pmsg-size = <0x80000>; ecc-size = <64>; }; }; };
D
cat base.dts - > abl.dts <<'D'
/ { cpus { cpu@2 { status = "fail"; }; }; };
D
dtc -q -o os.dtb os.dts; dtc -q -o abl.dtb abl.dts
echo -ne "title Test\nlinux /linux.efi\ndevicetree /os.dtb\noptions ${CMDLINE:-ignore_loglevel panic=0}\n" > test.conf
[ -z "$initrd" ] || echo 'initrd /initrd' >> test.conf
printf 'timeout %s\ndefault %s\nauto-reboot yes\n' "${MENU:-2}" "${DEFAULT:-test*}" > loader.conf
# disk.img is for virtio, ufs.img has large blocks like the storage of the tablet
for d in "disk 512 126" "ufs 4096 510"; do set -- $d; e=$1-esp.img
  rm -f "$e" "$1.img"; truncate -s "$3M" "$e"; mkfs.vfat -F 32 -S "$2" -s 1 "$e" >/dev/null
  mmd -i "$e" ::EFI ::EFI/BOOT ::loader ::loader/entries
  mcopy -i "$e" "$SYSTEMD_BOOT" ::EFI/BOOT/BOOTAA64.EFI; mcopy -i "$e" "$kernel" ::linux.efi; [ -z "$initrd" ] || mcopy -i "$e" "$initrd" ::initrd
  mcopy -i "$e" os.dtb loader.conf ::; mmove -i "$e" ::loader.conf ::loader/loader.conf; mcopy -i "$e" test.conf "::loader/entries/${ENTRY:-test.conf}"
  truncate -s "$(($3 + 2))M" "$1.img"
  printf 'label: gpt\nstart=1MiB, size=%sMiB, type=U\n' "$3" | sfdisk -q --sector-size "$2" "$1.img"
  dd if="$e" of="$1.img" bs=1M seek=1 conv=notrunc,sparse status=none; rm "$e"
done
