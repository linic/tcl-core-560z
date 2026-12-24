# tcl-core-560z

## Before continuing
There's a simpler and faster method for customizing 
[the official `core.gz` here](https://forum.tinycorelinux.net/index.php/topic,27458.msg176935.html#msg176935)
to get a smaller `core.gz` which should start correctly when RAM is a bottleneck.
This will get you a version of tinycore linux which will work with the official
`NAME-modules-KERNEL.tcz` files like `alsa-modules-KERNEL.tcz`.

The kernels built here have no modules: `.config-6.18`, for the current 6.18 line, builds everything into
`bzImage`. The `NAME-modules-KERNEL.tcz` files are still generated, because extensions like `alsa.tcz` ask for
them, but they only hold a note. A `.config` with modules (`CONFIG_MODULES=y`) puts its modules in them.

If you are on a quest to get sound working on the 560z, see the [cs4237b](./cs4237b/) folder. Without it, Tiny Core
says `cs4236+ chip detected, but control port 0xffffffff is not valid`. The 6.18 kernel gets a driver of its own,
`snd-cs4237b`, and the older kernels get patches for the `cs4236` driver. More details in another section below.

## Releases Details
Each release artifacts are built using docker. The docker images which have built them are available on [hub.docker.com at linichotmailca/tcl-core-560z](https://hub.docker.com/r/linichotmailca/tcl-core-560z).

### Which `NAME-modules-KERNEL.tcz` files are generated?
#### Replacement for `alsa-modules-KERNEL.tcz` referred to by [`alsa.tcz.dep`](http://tinycorelinux.net/15.x/x86/tcz/alsa.tcz.dep)
- alsa-modules-6.13.7-tinycore-560z.tcz
- ipv6-netfilter-6.13.7-tinycore-560z.tcz
- wireless-6.13.7-tinycore-560z.tcz
#### Additional custom `NAME-modules-KERNEL.tcz`
- net-modules-6.13.7-tinycore-560z.tcz
- parport-modules-6.13.7-tinycore-560z.tcz
- pcmcia-modules-6.13.7-tinycore-560z.tcz
- usb-modules-6.13.7-tinycore-560z.tcz
#### No replacement for
- original-modules-KERNEL.tcz
- other KERNEL.tcz not listed here

## Summary
I originally based my custom kernel on the `.config` of
[TCL 12.0](http://tinycorelinux.net/12.x/x86/release/src/kernel/config-5.10.3-tinycore).
The current one is `.config-6.18`. Each new kernel version is a `make edit`, which runs `make oldconfig` and asks
about the new options.
I also used `make menuconfig` to unselect many features and change the processor configuration to Pentium II.
[docs/config-6.18-trimming.md](./docs/config-6.18-trimming.md) lists what else could go.

## Why?
My Thinkpad 560z 64 MB of RAM. As far as my experience goes, TCL Core 14.0 is the last version of TCL which can be
supported without trimming `core.gz` or customizing the kernel and modules because the amount of RAM is too small
and `init` won't start. By selecting only the kernel (and modules) features needed and repacking `core.gz`,
it's possible to get a much smaller kernel and boot-up TCL core 15.0 and possibly many other TCL versions
which will come after.

## Why 5.10.235?
This kernel makes tinycore use less RAM and is a bit faster than the v6.x kernels. I tested wifi with 16.0
and it works well. Read more below.
The 5.10 kernels will be supported [by the CIP](https://wiki.linuxfoundation.org/civilinfrastructureplatform/start)
until [2031 according to wikipedia](https://en.wikipedia.org/wiki/Linux_kernel_version_history).

### 4.4.302-cip97
I started working on using the 4.4.302-cip97 kernel with tinycore. For now, it only works until tinycore 9.x.
Starting with TC 10.x I get FATAL: kernel too old. See my other [tcc repo](https://github.com/linic/tcc) for
some research I'm doing to generate a `rootfs.gz` which may be compatible with 4.4.302-cip97.
I added code in Dockerfile and Dockerfile.edit-config to be able to swap the kernel in most tinycore releases
(tested with 7.x, 8.x, 9.x, 10.x, 11.x, 12.x).

### Why the official TCL Core 15.0 won't start?
Even with a swap partition, TCL Core 15.0 tries to start `init` before loading the swap and since there is 
not enough memory without the swap, `init` fails with codes such as 
[init (error -26) with Core 15.0](https://forum.tinycorelinux.net/index.php/topic,27458.0.html) (and I also
got error -2 while testing various custom kernels and modules.

## How to build and copy the files out of the images?
To build the custom linux kernel and `core.gz` just call `make`.
This will start build the image to modify the `.config` and you'll be able to interact with the container
to upgrade the `.config` file when trying to build with a more recent kernel. Once the edit step is complete,
the build step will start automatically and will build the kernel and `core.gz. This works also with beta
versions of tinycore since it uses `rootfs.gz`. The artifacts will be in a `release/x.y.z.a.b` directory.

## How to use the custom files on the 560z?
Get those files on the 560z in your preferred way. The scripts in [daily-tools](./daily-tools) could be useful.
You could use [ftp-get-kernel.sh](./daily-tools/ftp-get-kernel.sh) if you put all the files on an FTP server.
[ftp-get-kernel.sh](./daily-tools/ftp-get-kernel.sh) depends on [ftp-get.sh](./daily-tools/ftp-get.sh)
which uses `ftpget` included in the `busybox` which is a core part of tinycore.
[ftp-get-kernel.sh](./daily-tools/ftp-get-kernel.sh) will edit `tce/boot/extlinux/extlinux.conf`
and add a new entry in the boot menu. Reboot and try to boot from the new entry.

## edit-config
The [Dockerfile.edit-config](Dockerfile.edit-config) and
[docker-compose.edit-config.yml](docker-compose.edit-config.yml)
can help edit the [.config](.config) file which are used to build the custom kernel.

Build with: `sudo docker compose --progress=plain -f docker-compose.yml build`
Run with: `sudo docker compose -f docker-compose.yml up`
Edit the [.config](.config) with: `sudo docker exec -it tcl-core-560z-edit-config-main-1 sh`
and then `make menuconfig`

# CS4237B
The 560z uses a CS4237B sound chip. Some forum said to disable the quick boot from the
bios which you can reach by hold F1 and turning on the 560z. I did that, but the control
device which should have been in the list of PNP ISA devices with EISA ID CSC0010 still
wasn't there. I tried a bunch of things to make it appear, but it never did. In any case,
still disable the quick boot because I run with it disabled and with my modifications
to the cs4236 driver sound does end up working.

The [cs4237b](./cs4237b/) folder has two ways around the missing control device. Kernel 6.18 gets `snd-cs4237b`, a
driver which never uses it. The older kernels get [patches](./cs4237b/patches/) which remove `cport` and `cimage` from
the `cs4236` driver. [cs4237b/README.md](./cs4237b/README.md) explains both, and how to check sound with a new kernel.

# wifi with rtl8192cu
Using 5.10.235.16.6 it's possible to get wifi working with an rtl8192 chip. Kernels
sometime after 6.1.2 timeout on my 560z when it is the time to authenticate and associate
with the access point.

## 5.10.244.16.2
Adding back the
```
CONFIG_UNIX=y
CONFIG_UNIX_SCM=y
```
Fixed the error which startd in 5.10.240.16.15 and the wifi works again.

## 5.10.240.16.15
In my quest to reduce the size of the kernel, I removed too much and wifi doesn't work in this
version. `wpa_supplicant` shows error `l2_packet_init: socket (PF_PACKET): Address family not supported by protocol`
The USB to Ethernet adapter is still working well though.

## daily-tools
See the [daily-tools](./daily-tools/) for scripts which automate many steps
to get and install the files generated in the docker containers.
### desktop.sh
[daily-tools/desktop.sh](./daily-tools/desktop.sh) downloads the extensions required to start the desktop and starts it.
### ftp-get-kernel.sh
[daily-tools/ftp-get-kernel.sh](./daily-tools/ftp-get-kernel.sh) downloads the custom kernel files from an FTP server on the 560z.
It also places the files in the right directories on the 560z and modifies the `extlinux.conf` to have a new selectable
entry after reboot.
Note that you need to get your own FTP server if you want to use this.
### get-sound-tczs.sh
[daily-tools/get-sound-tczs.sh](./daily-tools/get-sound-tczs.sh) gets the extensions required by [daily-tools/init-sound.sh](./daily-tools/init-sound.sh)
### init-sound.sh
I'm using [daily-tools/init-sound.sh](./daily-tools/init-sound.sh) to correctly load the modules, restore
the card's configuration and have `mpg123` available to play an .mp3 file to test sound.
Note that `/home/tc/configuration/asound.state` won't exist the first time.
You'll have to run manually:
```
tce-load -i alsa-config
tce-load -i alsa
alsamixer
```
and set the master volume and the pcm volume to 100. Then,
```
sudo alsactl store CS4237B
sudo cp /usr/local/etc/alsa/asound.state /home/tc/configuration/
```
You should then be able to `mpg123 your.mp3` to play a file.
Still no sound? Try `sudo alsactl init CS4237B`. I sometimes
have to do that maybe because some registers of the CS4237B are
set to the go to the wrong values...? Also unmute the sound
using the Fn and volume keys of your keyboard. Make sure you
hear the "beep" the volume up keybaoard key produces.
### net.sh
Loads the modules to get the Realtek 8152 USB ethernet adapter working.
### ip.sh
Set the ip address and default route.
#### IPv6
IPv6 also work starting with 6.13.7.16.6. `tce-load -i ipv6-netfilter-6.13.7-tinycore-560z` and then copy the
[daily-tools/ip.sh](./daily-tools/ip.sh) and edit it to set IPv6 addresses. I was able to ping a computer on my LAN.
### prepare-upgrade.sh
Backs up the extensions in a new directory to prepare for an upgrade.

