# Connecting to the 560Z with ssh

`make install-560z` sends a release to the 560Z with `scp`, and installs it there with `ssh`. This is what to do once,
on both machines, for that to work.

In the examples, the 560Z is 192.168.0.57, as in [ip.sh](../daily-tools/ip.sh), and the build machine is 192.168.0.51.

## 1. On the build machine: a key

```sh
ssh-keygen -t ed25519 -f ~/.ssh/560z
```

It makes two files: `~/.ssh/560z`, which stays here, and `~/.ssh/560z.pub`, which goes on the 560Z. On Tiny Core, `sudo`
doesn't ask for a password, so whoever has the first one is root on the 560Z. With a passphrase on it,
`ssh-add ~/.ssh/560z` asks for it once per session.

Then give the 560Z a name, in `~/.ssh/config`:

```
Host 560z
  HostName 192.168.0.57
  User tc
  IdentityFile ~/.ssh/560z
```

`make install-560z` uses that name. For another one, or for an address: `make install-560z HOST_560Z=tc@192.168.0.58`.

## 2. On the 560Z: the boot options

They go in `/home/tc/configuration/boot-options`, on one line. Each new entry of the boot menu gets them after
`APPEND`. `cat /proc/cmdline` shows the ones of this boot: leave out `BOOT_IMAGE=...` and `initrd=...`, which the boot
loader adds.

```sh
mkdir -p ~/configuration
vi ~/configuration/boot-options
```

For example: `nozswap acpi_irq_isa=10 tce=sda2 home=sda2 opt=sda2`.

- If this boot has `home=` and `opt=`, they have to be there too, or the new entry starts with an empty `/home` and
  `/opt`, in RAM.
- `nozswap` has to be there with the kernels which have no zram (all but 4.4): without it, Tiny Core waits for zram
  forever.
- `acpi_irq_isa=10` puts USB on the interrupt where the 560Z really has it. Without it, the network through USB is slow:
  see [USB](../README.md#usb).

## 3. On the 560Z: sshd

[setup-ssh.sh](../daily-tools/setup-ssh.sh) does it. It has to get there before ssh works, so the build machine gives it
through a small web server:

```sh
mkdir /tmp/for-560z
cp ~/.ssh/560z.pub daily-tools/setup-ssh.sh /tmp/for-560z/
python3 -m http.server --directory /tmp/for-560z 8000
```

On the 560Z, as `tc`, once it's on the network:

```sh
wget http://192.168.0.51:8000/560z.pub
wget http://192.168.0.51:8000/setup-ssh.sh
sh setup-ssh.sh 560z.pub
```

Stop the web server with Ctrl+C.

The script downloads `openssh.tcz`, makes the 560Z's own key, and starts `sshd` now and at each boot. Only keys can
connect. If an ssh server is already running, OpenSSH or Dropbear, it only adds the key: `make install-560z` works with
both.

What it writes is in `/home/tc/.ssh/`, `/opt/ssh/` and `/opt/bootlocal.sh`:

- with `home=` and `opt=` in the boot options, that's on the disk. There's nothing to save, and no need for
  `filetool.sh`;
- without them, that's in RAM, and `filetool.sh -b` saves it. The script says so at its end.

Don't use `filetool.sh -b` for a folder which is on the disk. `/opt/.filetool.lst` has `home` and `opt` by default, and
Tiny Core unpacks the backup over them at each boot: every file goes back to how it was at the last `filetool.sh -b`.
Take them out of the list first.

It leaves enough memory: on an emulated 560Z with 64 MB, just started, 34 MB are still available during a connection.

## 4. On the build machine: the first connection

```sh
ssh 560z
```

ssh shows the 560Z's key and asks if it's the right one. `setup-ssh.sh` showed the same `SHA256:...` at its end.

## When it doesn't connect

| ssh says | Why |
|---|---|
| `Connection refused` | `sshd` isn't running. After [prepare-upgrade.sh](../daily-tools/prepare-upgrade.sh), `openssh.tcz` isn't in `tce/optional/` anymore. On the 560Z: `tce-load -wil openssh`, then `sudo /usr/local/sbin/sshd -f /opt/ssh/sshd_config`. |
| `Connection timed out` or `No route to host` | The 560Z isn't on the network, or has another address: `ifconfig` shows it, `ip.sh` sets it. |
| `Permission denied (publickey)` | The 560Z doesn't have the key, or not anymore. Run `setup-ssh.sh` again: it says if `/home` is in RAM. |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` | The 560Z has a new key, for example after installing Tiny Core again. If that's why: `ssh-keygen -R 192.168.0.57`. |
