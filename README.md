# tcl-core-560z

Kernels and `core.gz` which boot recent versions of [Tiny Core Linux](http://tinycorelinux.net/) on the IBM ThinkPad
560Z: a Pentium II with 64 MB of RAM.

The official releases need too much memory for it. From Tiny Core 15.0, `init` doesn't start: it runs before the swap is
there, and fails with codes such as
[error -26](https://forum.tinycorelinux.net/index.php/topic,27458.0.html). A kernel with only what the 560Z needs, and
a `core.gz` without the official modules, leave enough memory.

**There's a simpler and faster method** if you don't need your own kernel: trim
[the official `core.gz`](https://forum.tinycorelinux.net/index.php/topic,27458.msg176935.html#msg176935). It keeps
working with the official `NAME-modules-KERNEL.tcz` files.

## Kernels

| Line | Configuration | Updates until | Good to know |
|---|---|---|---|
| **6.18** | `.config-6.18` | December 2028, [kernel.org](https://www.kernel.org/category/releases.html) | What `make` builds now. |
| 6.12 | `.config-6` | December 2028, kernel.org. CIP maintains it too. | Uses less memory than 6.18. |
| 5.10 | `.config-5` | January 2031, [CIP](https://wiki.linuxfoundation.org/civilinfrastructureplatform/start) | The one with wifi. Uses less memory than the 6.x kernels and is a bit faster. |
| 4.4 | `.config-4` | January 2027, CIP | Only up to Tiny Core 9.x. After that: `FATAL: kernel too old`. [tcc](https://github.com/linic/tcc) has research on that. |

What works on the 560Z:

- **Sound:** each line gets the driver or the patches of [cs4237b](./cs4237b/). See [Sound](#sound).
- **Ethernet:** with a Realtek 8152 USB adapter.
- **Wifi:** with a Realtek 8192CU USB adapter, on 5.10. See [Wifi](#wifi).

`.config-5`, `.config-6` and `.config-6.18` come from the configuration of
[Tiny Core 12.0](http://tinycorelinux.net/12.x/x86/release/src/kernel/config-5.10.3-tinycore), with the processor set to
Pentium II and everything that the 560Z doesn't need turned off. For 6.18,
[docs/config-6.18-inventory.md](./docs/config-6.18-inventory.md) says what each option is for, and
[docs/config-6.18-trimming.md](./docs/config-6.18-trimming.md) what else could go.

## Releases

A release is called `KERNEL.TINYCORE.ITERATION`: 6.18.71.17.1 is the first one with kernel 6.18.71 for Tiny Core 17.x.
It holds:

- `bzImage-RELEASE`: the kernel.
- `core-RELEASE.gz`: Tiny Core's root filesystem, without the official modules.
- `alsa-modules`, `ipv6-netfilter`, `net-modules`, `parport-modules`, `pcmcia-modules`, `usb-modules` and `wireless`, each
  as `NAME-KERNEL-tinycore-560z.tcz`. Extensions ask for some of them: `alsa.tcz` asks for `alsa-modules-KERNEL.tcz`.

Except for 4.4, these kernels have no modules: everything is in `bzImage`, and the `.tcz` files only hold a note. With
`CONFIG_MODULES=y` in the configuration, they hold the modules. There is no replacement for the other official
`-KERNEL.tcz` files, like `original-modules-KERNEL.tcz`.

The Docker images that built the releases are on
[hub.docker.com](https://hub.docker.com/r/linichotmailca/tcl-core-560z).

## Building

It takes Docker with Compose, `make` and `sudo`:

```sh
make edit            # asks about the new options of the kernel, then opens menuconfig
make build           # makes release/RELEASE/
make install-560z    # copies the release to the 560Z and adds it to its boot menu
make publish         # signs the release and publishes it on GitHub
```

`make` does the first two. The versions are at the top of the [Makefile](./Makefile). They can also be given for one build:

```sh
make edit build KERNEL_VERSION_TRIPLET=6.12.123
make edit build KERNEL_VERSION_TRIPLET=5.10.276 CIP_NUMBER=81
```

The second one is a CIP kernel. The Civil Infrastructure Platform goes on with 5.10 after kernel.org stopped, and adds a
number to each of its [versions](https://git.kernel.org/pub/scm/linux/kernel/git/cip/linux-cip.git/refs/tags):
5.10.276-cip81.

- `make edit` writes the answers in the `.config-*` file of that line. For 4.4, it only runs `make oldconfig`, since
  menuconfig doesn't find ncurses there.
- `make build` keeps the kernel in `cache/`. A build with the same configuration and the same sound driver doesn't
  compile it again.
- To use your own `rootfs.gz`, put it in `cache/rootfs/`.

`tools/build-locally.sh` builds without Docker, in Tiny Core itself. [testing-env](./testing-env/) runs Tiny Core in a
chroot on Debian for that.

## Installing on the 560Z

`make install-560z` does it from the build machine, with `scp` and `ssh`. [docs/ssh.md](./docs/ssh.md) says how to set up
both machines for it, once. On the 560Z:

- `bzImage-RELEASE` and `core-RELEASE.gz` go on the boot partition, `sda1`, in `tce/boot/custom/`;
- the `.tcz` files and their `.md5.txt` go in `tce/optional/`, on the partition which has `tce/`;
- the boot menu, `tce/boot/extlinux/extlinux.conf`, gets a new entry called `RELEASE`, with the boot options of
  `/home/tc/configuration/boot-options`.

The menu changes last, once every file is there with the right md5. It keeps its other entries and its default one, so the
previous kernel still starts by itself, and the new one starts when you type or choose its name at boot. To make it the
default once it works, change the `DEFAULT` line. The menu from before is next to it: `extlinux.conf.before.RELEASE`.

Without the build machine, the same files from a [release](https://github.com/linic/tcl-core-560z/releases) can go to the
same places by hand.

## Publishing

`make publish` makes a [GitHub release](https://github.com/linic/tcl-core-560z/releases) of `release/RELEASE/`. It needs
[gh](https://cli.github.com), signed in with `gh auth login`, and the secret part of the key in `linic.asc`.

```sh
git add .config-6.18 docker-compose.yml docker-compose.edit-config.yml Makefile
git commit
git push
make publish-check    # says what make publish would do, without signing or uploading
make publish
```

The commit comes after the build because `make edit` and `make build` change some of these files. `make publish` refuses a
release which wasn't built from what's in the last commit: `built-from.txt`, in the release's folder, lists what it was
built from. It also refuses a commit which isn't on GitHub yet, and a tag which is already on another commit.

The text of the release is `release/RELEASE/README.md`. Without that file, it's a few lines which say where the
instructions are.

One signature, `SHA256SUMS.sig`, covers every file. To check the files of a release:

```sh
gpg --import linic.asc
gpg --verify SHA256SUMS.sig SHA256SUMS
sha256sum --check SHA256SUMS
```

`make push-image` pushes the Docker image of the release to hub.docker.com.

## Sound

The 560Z has a CS4237B chip, and its BIOS doesn't list the chip's control device (`CSC0010`). The official `cs4236` driver
gives up without it: `cs4236+ chip detected, but control port 0xffffffff is not valid`. Kernel 6.18 gets a driver of its
own here, and the older ones get patches. [cs4237b/README.md](./cs4237b/README.md) explains both, and how to check sound
with a new kernel.

Turn off the quick boot in the BIOS (hold F1 while turning on the 560Z). It doesn't bring the control device back, but
sound was only tested that way.

The first time, set the volumes and save them:

```sh
get-sound-tczs.sh                       # downloads alsa, alsa-config and mpg123
tce-load -i alsa-config alsa
alsamixer                               # Master and PCM to 100
sudo alsactl store CS4237B
sudo cp /usr/local/etc/alsa/asound.state /home/tc/configuration/
```

After that, `init-sound.sh` loads the extensions and puts the volumes back.

Still no sound? Try `sudo alsactl init CS4237B`, and turn up the volume with the Fn keys. The volume up key should beep.

## USB

The 560Z needs `acpi_irq_isa=10` in its boot options, or USB is slow. On the 560Z, a `ping` through the USB network
adapter takes 72 ms on average without it, and 3.6 ms with it.

The BIOS connects USB to IRQ 11, like every PCI device. The kernel prefers to choose, and takes IRQ 10 for USB. It asks
the BIOS's ACPI code to change the connection, and this never reaches the chipset: that code has the chipset's PCI
address wrong until its own `_INI` method corrects it, and the kernel has already noted the wrong one. So the kernel
listens on IRQ 10, where USB isn't. After 100,000 interrupts that mean nothing, it turns IRQ 10 off (`irq 10: nobody
cared`, then `Disabling IRQ #10` in `dmesg`), and only looks at USB 10 times a second. The option says that IRQ 10 is
taken, so the kernel chooses IRQ 11, the right one.

To check, `uhci_hcd` should be on IRQ 11, with a count that goes up:

```sh
grep uhci /proc/interrupts
```

[usb-report.sh](./daily-tools/usb-report.sh) collects what it takes to look further.

## Wifi

The Realtek 8192CU USB adapter works with 5.10. With the 6.x kernels, it times out when it authenticates with the access
point. That started somewhere after 6.1.2.

`wpa_supplicant` needs `CONFIG_PACKET` and `CONFIG_UNIX`. Without them, it says
`l2_packet_init: socket (PF_PACKET): Address family not supported by protocol`.

## daily-tools

Scripts for the 560Z itself. They read their settings from files in `/home/tc/configuration/`, and say which one is
missing.

| Script | What it does |
|---|---|
| [desktop.sh](./daily-tools/desktop.sh) | Downloads the extensions of the desktop and starts it. |
| [get-sound-tczs.sh](./daily-tools/get-sound-tczs.sh) | Downloads the extensions for sound. |
| [init-sound.sh](./daily-tools/init-sound.sh) | Loads them and restores the volumes. |
| [install-release.sh](./daily-tools/install-release.sh) | The part of `make install-560z` which runs on the 560Z. It comes through ssh each time: no need to copy it. |
| [ip.sh](./daily-tools/ip.sh) | Sets the IP address, the default route and the name server. Edit it for your network, also for IPv6. |
| [net.sh](./daily-tools/net.sh) | Loads the modules of the USB ethernet adapter, for a kernel with modules. |
| [prepare-upgrade.sh](./daily-tools/prepare-upgrade.sh) | Moves the extensions to a backup folder before changing the version of Tiny Core. |
| [setup-ssh.sh](./daily-tools/setup-ssh.sh) | Lets the build machine connect with ssh. Run it once: see [docs/ssh.md](./docs/ssh.md). |
| [usb-report.sh](./daily-tools/usb-report.sh) | Prints what it takes to find out why USB is slow: interrupts, devices, pings. |
