#!/usr/bin/env bash
# OUT=<folder> qemu.sh [seconds] [more options]: starts out-qemu/Image, then writes the log and the picture of the screen
set -u; here=$(cd "$(dirname "$0")" && pwd); t=${1:-12}; shift || true; i=$here/out-qemu; o=${OUT:-$i}; mkdir -p "$o"; s=$o/monitor; rm -f "$s" "$o"/{zone,fb}.bin
# UFS=1: the disk is UFS storage. DISK=<image> SNAPSHOT=off: with this one, which is changed
if [ "${UFS:-0}" = 1 ]; then d=(-drive if=none,id=d,format=raw,snapshot=${SNAPSHOT:-on},file="${DISK:-$here/test/ufs.img}" -device ufs -device ufs-lu,drive=d,lun=0 -drive if=none,id=e,format=raw,snapshot=on,file="$here/test/disk.img" -device ufs-lu,drive=e,lun=3); else d=(-drive if=none,id=d,format=raw,snapshot=on,file="$here/test/disk.img" -device virtio-blk-device,drive=d); fi
"$here/qemu/bin/qemu-system-aarch64" -M virt,gic-version=3,highmem-ecam=off,memory-backend=ram,accel=tcg -cpu cortex-a76 -smp 4 -m 44G \
  -object memory-backend-ram,id=ram,size=44G,reserve=off -display none -serial none -monitor "unix:$s,server,nowait" -kernel "$i/Image" -dtb "$here/test/abl.dtb" -global virtio-mmio.force-legacy=false "${d[@]}" -d guest_errors,unimp -D "$o/qemu.log" "$@" & p=$!
# POWER=<seconds>: presses the power button then
if [ -n "${POWER:-}" ]; then sleep "$POWER"; echo system_powerdown | timeout 5 "$here/nc" "$s" > /dev/null; t=$((t - POWER - 4)); fi
sleep "$t"
printf 'pmemsave 0xac340000 0x40000 "'"$o/console.bin"'"\npmemsave 0xac380000 0x80000 "%s"\npmemsave 0x90000000 0x100000 "%s"\npmemsave 0xd5100000 %s "%s"\ninfo registers\nquit\n' "$o/zone.bin" "$o/linux.bin" "${FB_BYTES:-0x186a000}" "$o/fb.bin" | timeout 20 "$here/nc" "$s" > "$o/registers.txt"
wait $p; tail -c +13 "$o/zone.bin" | tr -d '\000' | sed 's/\x1b\[[0-9;]*[A-Za-z]//g' > "$o/log.txt"; wc "$o/log.txt"
