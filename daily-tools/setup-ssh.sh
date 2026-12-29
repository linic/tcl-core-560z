#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
###################################################################

##################################################################
# Lets a build machine connect to this 560Z with ssh. Run it once,
# as tc, with the build machine's public key:
#
#   sh setup-ssh.sh 560z.pub
#
# docs/ssh.md is the guide, for both machines.
#
# What it does, and only what isn't done yet:
#   1. the key goes in ~/.ssh/authorized_keys;
#   2. openssh.tcz is downloaded and loaded, now and at each boot;
#   3. the 560Z gets its own key, and an sshd_config which only
#      accepts keys: tc has no password, and sudo asks it for none;
#   4. /opt/bootlocal.sh starts sshd at each boot.
# If an ssh server is already running, only 1 is done.
#
# All of it is in /home, /opt and tce/. With home= and opt= in the
# boot options, they're on the disk, and there's nothing to save.
# Without them, /home and /opt are in RAM, and the script says so at
# its end. It doesn't run filetool.sh itself: at each boot, Tiny Core
# unpacks what filetool.sh saved, and /home and /opt are in the list
# of what it saves (/opt/.filetool.lst) even when they're on the
# disk. Their files would go back to how they were at that backup.
##################################################################

set -eu

# Not /usr/local/etc/ssh, where sshd looks by default: Tiny Core keeps /usr/local in RAM.
SSH_CONFIGURATION=/opt/ssh
HOST_KEY=$SSH_CONFIGURATION/ssh_host_ed25519_key

die()
{
  echo "setup-ssh.sh: $*" >&2
  exit 1
}

# Add the line $1 to the file $2, unless it's already there. With sudo: only root can write
# /opt/bootlocal.sh.
add_line()
{
  if ! grep -qxF -- "$1" "$2"; then
    # A last line without its end of line would get glued to the new one.
    [ -z "$(tail -c 1 "$2")" ] || echo | sudo tee -a "$2" > /dev/null
    echo "$1" | sudo tee -a "$2" > /dev/null
  fi
}

# Is the folder $1 in RAM? df shows a partition, like /dev/sda2, for a folder on the disk.
is_in_ram()
{
  case $(df "$1" | tail -n 1) in
    /dev/*) return 1 ;;
  esac
}

[ $# -eq 1 ] || die "give the build machine's public key, for example: sh setup-ssh.sh 560z.pub"
[ "$(id -un)" = tc ] || die "run this as tc: tce-load refuses to run as root"
# The private key starts with -----BEGIN: it has to stay on the build machine.
case $(cat "$1") in
  ssh-*|ecdsa-*|sk-*) ;;
  *) die "$1 isn't a public key. It's the file which ends with .pub" ;;
esac

# sshd refuses keys from files that others can write.
mkdir -p ~/.ssh
touch ~/.ssh/authorized_keys
add_line "$(cat "$1")" ~/.ssh/authorized_keys
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys

if pidof sshd dropbear > /dev/null; then
  echo "An ssh server is already running: its configuration stays as it is."
else
  [ -x /usr/local/sbin/sshd ] || tce-load -wi openssh
  [ -x /usr/local/sbin/sshd ] || die "openssh.tcz isn't loaded: is the network up?"

  sudo mkdir -p "$SSH_CONFIGURATION"
  # Only an ed25519 key: making an RSA key too would take a Pentium II much longer.
  [ -f "$HOST_KEY" ] || sudo ssh-keygen -q -t ed25519 -N "" -f "$HOST_KEY"
  if [ ! -f "$SSH_CONFIGURATION/sshd_config" ]; then
    sudo tee "$SSH_CONFIGURATION/sshd_config" > /dev/null << END
# Made by setup-ssh.sh.
HostKey $HOST_KEY
PasswordAuthentication no
KbdInteractiveAuthentication no
Subsystem sftp /usr/local/lib/openssh/sftp-server
END
  fi

  # sshd itself, not /usr/local/etc/init.d/openssh, which makes the missing kinds of keys at each boot.
  add_line "/usr/local/sbin/sshd -f $SSH_CONFIGURATION/sshd_config" /opt/bootlocal.sh
  sudo /usr/local/sbin/sshd -f "$SSH_CONFIGURATION/sshd_config"
fi
sync

echo
echo "Ready. This 560Z's addresses:"
ifconfig | sed -n 's/.*inet addr:\([0-9.]*\).*/  \1/p' | grep -v 127.0.0.1 || echo "  none: see ip.sh"
if [ -f "$HOST_KEY.pub" ]; then
  echo "Its key, which ssh shows at the first connection:"
  ssh-keygen -l -f "$HOST_KEY.pub"
fi

IN_RAM=""
for FOLDER in /home /opt; do
  if is_in_ram "$FOLDER"; then
    IN_RAM="$IN_RAM $FOLDER"
  fi
done
if [ -n "$IN_RAM" ]; then
  echo
  echo "In RAM, so the next boot won't have what's there now:$IN_RAM"
  echo "filetool.sh -b saves it. First, take out of /opt/.filetool.lst the folders"
  echo "which are on the disk: each boot would put their old files back."
fi
