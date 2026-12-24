# Making the 6.18 kernel smaller

What could be turned off in `.config-6.18` for a smaller kernel on the 560Z.
**None of it is applied.** `.config-6.18` is the configuration that is known
to boot; these are proposals to try one group at a time.

Everything is built into `bzImage`, so each option turned off saves disk
space and memory. What each option is for is in
[config-6.18-inventory.md](config-6.18-inventory.md).

## What it would save

Measured with 6.18.71. The memory is `MemAvailable` right after booting to
the prompt, in QEMU with 64 MB:

| `.config-6.18` | `bzImage` | Memory available |
|---|---|---|
| as it is | 4,006,400 bytes | 26,972 KB |
| with group 1 | 3,588,608 bytes (-10%) | 27,820 KB (+848) |
| with groups 1 to 4 | 3,494,400 bytes (-13%) | 28,092 KB (+1,120) |

Both smaller kernels boot in QEMU with sound. Group 5 was not built.
So group 1 is nearly all of the gain, and the others are hardly worth their
risk.

## Group 1: things that the 560Z doesn't have or use

56 options go away. Turn off:

- **Newer processors:** `CRYPTO_AES_NI_INTEL`, `X86_CPU_RESCTRL` (takes
  `RESCTRL_FS` with it).
- **Containers:** `NAMESPACES`.
- **Tracing and accounting:** `BPF_SYSCALL`, `TASKSTATS`,
  `BSD_PROCESS_ACCT`, `PROC_EVENTS`, `CONNECTOR`, `RELAY`.
- **Special system calls:** `KEXEC`, `USERFAULTFD`, `SECRETMEM`.
- **Buffers shared between video devices:** `SYNC_FILE` and `UDMABUF`
  together, which then take `DMA_SHARED_BUFFER` with them.
- **Server disks:** `BLK_DEV_BSG`, `BLK_DEV_BSGLIB`, `BLK_DEV_INTEGRITY`.
- **Others:** `GCC_PLUGINS`, `DUMMY`, `HW_RANDOM` (no driver for a hardware
  generator is on), `NVMEM` with `RTC_NVMEM`.
- **Better backtraces after a crash:** choose `UNWINDER_GUESS` instead of
  `UNWINDER_FRAME_POINTER`. This makes every function a little shorter.

## Group 2: memory management for bigger machines

- `X86_PAE`: for more than 4 GB of memory, or for the NX bit. A Pentium II
  has no NX bit. PAE doubles the size of each page table entry and adds a
  level, for every process.
- `HPET_TIMER`: a timer that chipsets newer than the 440BX have.

## Group 3: options that add-on hardware or other programs may need

- `USB_OHCI_HCD`: USB cards with a chip that is not Intel's or VIA's. The
  built-in port is UHCI.
- `SQUASHFS_ZSTD`: `.tcz` files compressed with zstd. Tiny Core's use gzip.
- `SND_CS4236`: the stock sound driver, next to `snd-cs4237b`.

## Group 4: unsigned wifi rules

`cfg80211` checks the signature of the file with each country's radio rules
(`regulatory.db`). That check needs public-key cryptography, which nothing
else on the 560Z uses.

**The price:** the kernel accepts a changed `regulatory.db`.

Turn on `CFG80211_CERTIFICATION_ONUS` first, or the next option stays on.
Then turn off, in this order:

1. `CFG80211_REQUIRE_SIGNED_REGDB`
2. `SYSTEM_TRUSTED_KEYRING` and `ASYMMETRIC_KEY_TYPE`
3. `CRYPTO_RSA`, `CRYPTO_DH` and `CRYPTO_ECDH`
4. `KEYS`

24 options go away.

## Group 5: probably not used, check what stops working

38 options go away.

| Options | What may stop working |
|---|---|
| `SECCOMP` | Programs with a sandbox, like browsers and `sshd`. |
| `FUSE_FS` | `ntfs-3g`, `sshfs`. |
| `CRYPTO_USER_API_*` | Programs that use the kernel's cryptography (`AF_ALG`). |
| `CRYPTO_DES`, `CRYPTO_MD4`, `CRYPTO_BLAKE2B`, `CRYPTO_XXHASH`, `CRYPTO_DEFLATE`, `CRYPTO_LZO`, `CRYPTO_ZSTD` | Nothing known. |
| `FW_LOADER_USER_HELPER`, `FW_LOADER_COMPRESS` | Firmware that is not in `/lib/firmware`, or compressed. Check that the wifi adapter still loads its own. |
| `FS_POSIX_ACL`, `FANOTIFY`, `PROC_KCORE`, `PROC_PAGE_MONITOR` | Access lists, virus scanners, kernel debuggers. |
| `LEGACY_TIOCSTI`, `LDISC_AUTOLOAD` | Very old terminal programs. |
| `NLS_CODEPAGE_437`, `NLS_CODEPAGE_850` | Nothing while `VFAT_FS` is off. |

## What can't be turned off

The kernel turns these back on, because something that must stay needs them:

- `BPF`: from `NET`. (`BPF_SYSCALL` can go, it is in group 1.)
- `PERF_EVENTS`, `HAVE_ATOMIC_IOMAP`, `X86_VMX_FEATURE_NAMES`: from x86.
- `SATA_HOST`: from `ATA_PIIX`.
- `X86_IO_APIC`, `ACPI_HOTPLUG_IOAPIC`: even with `X86_UP_IOAPIC` off.
- `CRYPTO_SHA3`, `CRYPTO_SHA512`, `CRYPTO_JITTERENTROPY`.
- `DEBUG_KERNEL`, `INPUT_VIVALDIFMAP`.

These have no switch of their own, and go when the last option that needs
them goes: `KEXEC_CORE` with `KEXEC`, `BLK_DEV_BSG_COMMON` with
`BLK_DEV_BSG` and `BLK_DEV_BSGLIB`, `NET_DEVMEM` with
`DMA_SHARED_BUFFER`, and `VMCORE_INFO` with `KEXEC` and `PROC_KCORE`.

## To decide

- Is an unsigned `regulatory.db` acceptable (group 4)?
- Is a USB card or a `.tcz` with zstd ever used (group 3)?
- `USB_STORAGE`, `HID_SUPPORT` (USB keyboards and mice), `PCCARD` (PCMCIA)
  and `INPUT_EVDEV` are off today. Turning one on makes the kernel bigger.

## How to try a group

```sh
make edit                      # then turn the options off in menuconfig
make build
ls -l release/VERSION/         # the size of bzImage
```

Then on the 560Z: does it boot, and do wifi, the USB ethernet adapter, sound
and the desktop work? Compare `free` right after the boot. Change one group
per release, so that it's clear which one broke something.

## What must stay

**Networking (USB-Ethernet + Realtek wifi):**
- `NET`, `PACKET`, `UNIX`, `INET`, `IPV6`, `TCP_CONG_CUBIC`
- `WIRELESS`, `CFG80211`, `MAC80211`, `WLAN`, `WLAN_VENDOR_REALTEK`, `RTL_CARDS`, `RTL8192CU`, `RTLWIFI`, `RTLWIFI_USB`, `RTL8192C_COMMON`
- `NETDEVICES`, `ETHERNET`, `NET_CORE`, `MII`, `MDIO_BUS`, `PHYLIB`, `SWPHY`, `FIXED_PHY`
- `USB_NET_DRIVERS`, `USB_USBNET`, `USB_RTL8152`, `USB_RTL8153_ECM`, `USB_NET_CDCETHER`
- `EEPROM_93CX6`, `FW_LOADER` (firmware blobs for rtlwifi)
- WPA2 crypto: `CRYPTO_AES`, `CRYPTO_CCM`, `CRYPTO_GCM`, `CRYPTO_CTR`, `CRYPTO_HMAC`, `CRYPTO_CMAC`, `CRYPTO_SHA1`, `CRYPTO_SHA256`, `CRYPTO_LIB_ARC4`, `CRYPTO_GHASH`, `CRYPTO_MICHAEL_MIC`

**Sound (CS4237B):**
- `SOUND`, `SND`, `SND_TIMER`, `SND_PCM`, `SND_HWDEP`, `SND_RAWMIDI`, `SND_PROC_FS`, `SND_SUPPORT_OLD_API`, `SND_PCM_TIMER`, `SND_DMA_SGBUF`, `SND_CTL_FAST_LOOKUP`
- `SND_WSS_LIB`, `SND_ISA`, `SND_OPL3_LIB`, `SND_MPU401_UART`
- `SND_CS4237B` (see `cs4237b/README.md`)
- ISA bus: `ISA_BUS`, `ISA`, `ISA_DMA_API`, `GENERIC_ISA_DMA`, `ZONE_DMA`
- PNP: `PNP`, `ISAPNP`, `PNPBIOS`, `PNPACPI`

**Video (NeoMagic + VESA framebuffer console):**
- `VIDEO`, `FB`, `FB_CORE`, `FB_NOTIFY`, `FB_DEVICE`
- `FB_CFB_FILLRECT`, `FB_CFB_COPYAREA`, `FB_CFB_IMAGEBLIT`, `FB_IOMEM_FOPS`, `FB_IOMEM_HELPERS`, `FB_MODE_HELPERS`
- `FB_VESA`, `FB_NEOMAGIC`, `BOOT_VESA_SUPPORT`
- Console: `VT`, `VT_CONSOLE`, `VT_HW_CONSOLE_BINDING`, `VGA_CONSOLE`, `FRAMEBUFFER_CONSOLE`, `FRAMEBUFFER_CONSOLE_DETECT_PRIMARY`, `DUMMY_CONSOLE`
- Fonts: `FONT_SUPPORT`, `FONT_8x8`, `FONT_8x16`
- Helpers: `VGASTATE`, `FIRMWARE_EDID`, `APERTURE_HELPERS`, `SCREEN_INFO`, `SYSFB`
- `MTRR` (write-combining for the FB aperture)

**Hard drive (IDE on PIIX4):**
- `BLOCK`, `BLOCK_LEGACY_AUTOLOAD`, `BLK_DEV`, `BLK_DEV_LOOP` (squashfs/.tcz!)
- `SCSI_MOD`, `SCSI`, `SCSI_DMA`, `SCSI_COMMON`, `BLK_DEV_SD`
- `ATA`, `ATA_SFF`, `ATA_BMDMA`, `ATA_PIIX`
- `MSDOS_PARTITION`, `PARTITION_ADVANCED`
- Filesystems: `EXT4_FS`, `EXT4_USE_FOR_EXT2`, `JBD2`, `FS_MBCACHE`, `SQUASHFS` (with `SQUASHFS_ZLIB`), `TMPFS`, `PROC_FS`, `SYSFS`, `KERNFS`

**USB (built-in PIIX4 UHCI):**
- `USB_SUPPORT`, `USB`, `USB_PCI`, `USB_COMMON`, `USB_UHCI_HCD`
- `USB_OHCI_HCD` is only for add-on USB cards

**Input (keyboard, TrackPoint):**
- `INPUT`, `SERIO`, `SERIO_I8042`, `SERIO_SERPORT`, `SERIO_LIBPS2`
- `INPUT_KEYBOARD`, `KEYBOARD_ATKBD`
- `INPUT_MOUSE`, `MOUSE_PS2`, `MOUSE_PS2_SYNAPTICS`, `MOUSE_PS2_TRACKPOINT`
- `INPUT_MOUSEDEV`, `INPUT_MOUSEDEV_PSAUX`
- `INPUT_PCSPKR` (for the boot beep)

**Boot / userspace fundamentals:**
- `BLK_DEV_INITRD`, `RD_GZIP`, `INITRAMFS_PRESERVE_MTIME`
- `MULTIUSER`, `FUTEX`, `EPOLL`, `TIMERFD`, `SIGNALFD`, `EVENTFD`, `AIO`, `SHMEM`, `POSIX_TIMERS`, `PRINTK`, `BUG`, `BINFMT_ELF`, `BINFMT_SCRIPT`, `MMU`
- `SYSCTL`, `SYSCTL_EXCEPTION_TRACE`, `SYSFS_SYSCALL`
- `RTC_CLASS`, `RTC_DRV_CMOS`, `RTC_HCTOSYS`

