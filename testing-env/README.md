# Tiny Core in a chroot on Debian

`tcl-chroot.sh` runs Tiny Core's 32-bit userspace on a 64-bit Debian, without
rebooting and without the 560Z. Use it to try programs built for the 560Z,
or to run `tools/build-locally.sh` with Tiny Core's own compiler.

It uses Debian's kernel, so it can't test a kernel or a driver. That needs
the 560Z.

## What it expects

- Tiny Core and Debian on the same partition, both started from GRUB: Tiny
  Core's `/home/tc`, `/tce` and `/opt` are directories that Debian sees too.
- `/boottcl/rootfs-17.0.gz`, Tiny Core's root filesystem.
- `cpio`, and root through `sudo`.

The paths are the variables at the top of the script.

## Using it

```sh
cd testing-env
sudo ./tcl-chroot.sh setup      # once: unpack the rootfs in /var/lib/tcl-chroot
sudo ./tcl-chroot.sh enter      # a 32-bit shell, as root
sudo ./tcl-chroot.sh status     # what is mounted
sudo ./tcl-chroot.sh umount     # when done
sudo ./tcl-chroot.sh destroy    # delete /var/lib/tcl-chroot
```

In the shell, become `tc`, because `tce-load` refuses to run as root:

```sh
uname -m                        # i686
su - tc
tce-load -wi compiletc
```

**`/home/tc`, `/tce` and `/opt` are the real ones, not copies.** A file
deleted in the chroot is gone from Tiny Core and Debian too. `destroy` only
deletes the chroot, and stops if something is still mounted in it.

## Building the kernel in it

As `tc`, from a clone of this repository somewhere under `/home/tc`:

```sh
tools/build-locally.sh 6.18.71.17.1 release rootfs.gz -tinycore-560z
```

The results land in `/home/tc/release/6.18.71.17.1/`.

## Why it needs root

User namespaces (`unshare --user --map-root-user --mount`) are enough to
unpack the rootfs, bind-mount directories with `--rbind`, `chroot`, and run
32-bit programs. They are not enough for `tce-load`:

- it mounts `.tcz` files, which are squashfs images. An unprivileged user
  can neither load the `squashfs` module nor mount one;
- it wants to run as `tc`, and `su` can't change groups in such a namespace;
- the rootfs has no compiler, it comes with `compiletc.tcz`.

Do not make `sudo` passwordless for this script. `enter` gives a root shell
with the host's `/dev` in it, so whoever may run it without a password is
root on the whole machine.
