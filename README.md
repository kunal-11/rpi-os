# Raspberry Pi 4 Kernel

A small test kernel for raspberry pi 4, only has gpio capability.
Currently blinks the defualt LED at a fixed interval using gpio 42.

## Run QEMU

```sh
zig build run
```
This runs the kernel in qemu in a rpi emulator, with all cores halted at boot.
Attach a debugger to resume, lldb example
```sh
zig build

lldb zig-out/bin/kernel

# (lldb) gdb-remote localhost:1234
# (lldb) continue
```

## Run on hardware
```sh
# build ELF exe
zig build run

# convert to raw bin
zig objcopy -O binary zig-out/bin/kernel kernel8.img

# get the firmware blobs
git clone --depth 1 https://github.com/raspberrypi/firmware.git

# mount sd card (FAT32 formatted) to /mnt/sdcard and copy bins
cp firmware/boot/bootcode.bin       /mnt/sdcard/
cp firmware/boot/start4.elf         /mnt/sdcard/
cp firmware/boot/fixup4.dat         /mnt/sdcard/
cp firmware/boot/bcm2711-rpi-4-b.dtb /mnt/sdcard/
cp kernel8.img                      /mnt/sdcard/
```
## Notes
QEMU boots in EL3 but real hardware drops to EL2 before CPU starts. The boot asm checks current el and handles both cases.
