#!/usr/bin/env bash
# qemu.sh <firmware.bin> [seconds] [more options]: starts it with the disks of
# disk.sh, then writes the logs and the picture of the screen to OUT
set -u
tools=$(cd "$(dirname "$0")" && pwd)
test=$tools/../test
firmware=$1
seconds=${2:-30}
shift $(($# > 1 ? 2 : 1))
out=$(realpath -m "${OUT:-$test/out}")
mkdir -p "$out"
rm -f "$out"/{monitor,*.bin}

if [ -n "${UFS:-}" ]; then
  # UFS=1: UFS storage. DISK=<image>: with this one. SNAPSHOT=off: which is changed
  disks=(-device ufs
    -drive "if=none,id=a,format=raw,snapshot=${SNAPSHOT:-on},file=${DISK:-$test/ufs.img}" -device ufs-lu,drive=a,lun=0
    -drive "if=none,id=b,format=raw,snapshot=on,file=$test/disk.img" -device ufs-lu,drive=b,lun=3)
else
  disks=(-drive "if=none,id=a,format=raw,snapshot=on,file=$test/disk.img" -device virtio-blk-device,drive=a)
fi
# So much memory because that of the tablet ends high up
qemu-system-aarch64 -M virt,gic-version=3,highmem-ecam=off,memory-backend=ram,accel=tcg -cpu cortex-a76 -smp 4 -m 44G \
  -object memory-backend-ram,id=ram,size=44G,reserve=off -display none -serial none -monitor "unix:$out/monitor,server,nowait" \
  -kernel "$firmware" -dtb "$test/abl.dtb" -global virtio-mmio.force-legacy=false "${disks[@]}" \
  -d guest_errors,unimp -D "$out/qemu.log" "$@" &
qemu=$!
# POWER=<seconds>: presses the power button then
if [ -n "${POWER:-}" ]; then
  sleep "$POWER"
  echo system_powerdown | timeout 5 "$tools/nc" "$out/monitor" > /dev/null
  seconds=$((seconds - POWER - 4))
fi
sleep "$seconds"

# The log of Linux, the log of the firmware, what second.S writes, and the screen
timeout 20 "$tools/nc" "$out/monitor" > /dev/null <<EOF
pmemsave 0xac340000 0x40000 "$out/console.bin"
pmemsave 0xac380000 0x80000 "$out/zone.bin"
pmemsave 0x90000000 0x1000 "$out/second.bin"
pmemsave 0xd5100000 0x186a000 "$out/screen.bin"
quit
EOF
wait $qemu
for log in console zone; do
  tail -c +13 "$out/$log.bin" | tr -d '\000' | sed 's/\x1b\[[0-9;]*[A-Za-z]//g' > "$out/$log.txt"
done
python3 "$tools/picture.py" "$out/screen.bin" "$out/screen.png"
grep -q 'ALL BACK' "$out/second.bin" && echo "the second payload was started"
wc -l "$out"/{console,zone}.txt
