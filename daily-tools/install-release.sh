#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
###################################################################

##################################################################
# The part of "make install-560z" which runs on the 560Z.
# tools/install-560z.sh sends it through ssh, twice:
#
#   install-release.sh check RELEASE_VERSION KILOBYTES
#     Is there everything it takes to install, with enough free
#     space? Prints the folder where scp should put the files.
#
#   install-release.sh install RELEASE_VERSION KERNEL_ID
#     Moves the files from that folder to their places and adds an
#     entry to the boot menu.
#
# The boot menu changes last, once the files it names are on the
# disk with the right md5. So whenever this stops, the 560Z still
# boots as before.
##################################################################

set -eu

BOOT_PARTITION=sda1
BOOT=/mnt/$BOOT_PARTITION/tce/boot
MENU=$BOOT/extlinux/extlinux.conf
BOOT_OPTIONS=/home/tc/configuration/boot-options

die()
{
  echo "560Z: $*" >&2
  exit 1
}

# What df says of the partition where the folder $1 is: its free kilobytes, or the folder where it's
# mounted. They're counted from the end: df writes a long device name on a line of its own.
free_space()
{
  df -k "$1" | tail -n 1 | awk '{ print $(NF - 2) }'
}
mounted_on()
{
  df -k "$1" | tail -n 1 | awk '{ print $NF }'
}

# Tiny Core doesn't mount the boot partition when tce/ is on another one.
mount_boot_partition()
{
  if ! mount | grep -q "^/dev/$BOOT_PARTITION "; then
    sudo mount "/mnt/$BOOT_PARTITION" || die "can't mount /dev/$BOOT_PARTITION, the boot partition"
    trap 'sudo umount "/mnt/$BOOT_PARTITION"' EXIT
  fi
}

check()
{
  KILOBYTES=$1
  [ -s "$BOOT_OPTIONS" ] || die "please create $BOOT_OPTIONS with the boot options you need, like nozswap acpi_irq_isa=10 tce=sda2 home=sda2 opt=sda2. They go after APPEND in the boot menu"
  [ -f "$MENU" ] || die "no $MENU, the boot menu"
  # The files arrive in tce/, then each is copied to its place. With tce/ and the boot menu on the
  # same partition, it holds them twice for a while.
  if [ "$(mounted_on "$TCE")" = "$(mounted_on "$BOOT")" ]; then
    KILOBYTES=$((KILOBYTES * 2))
  fi
  for FOLDER in "$TCE" "$BOOT"; do
    FREE=$(free_space "$FOLDER")
    [ "$FREE" -gt "$KILOBYTES" ] || die "$FOLDER has $FREE KB free, and this takes $KILOBYTES KB"
  done
  rm -rf "$ARRIVALS"
  mkdir "$ARRIVALS"
  echo "$ARRIVALS"
}

# Copy the file $1 to the folder $2. The new file gets its name once it's complete, and it never
# writes over the old one: a .tcz of the same name can be in use now.
put()
{
  sudo cp "$1" "$2/$1.new"
  cmp "$1" "$2/$1.new" || die "$2/$1.new isn't a good copy: is the disk failing?"
  sudo mv "$2/$1.new" "$2/$1"
  case $1 in
    *.md5.txt) ;;
    *) echo "560Z: $2/$1" ;;
  esac
}

add_menu_entry()
{
  if awk -v version="$RELEASE_VERSION" 'toupper($1) == "LABEL" && $2 == version { found = 1 } END { exit !found }' "$MENU"; then
    echo "560Z: the boot menu already has $RELEASE_VERSION"
    return 0
  fi
  BACKUP=$MENU.before.$RELEASE_VERSION
  [ -f "$BACKUP" ] || sudo cp -p "$MENU" "$BACKUP"
  {
    cat "$MENU"
    echo
    echo "LABEL $RELEASE_VERSION"
    echo "KERNEL /tce/boot/custom/bzImage-$RELEASE_VERSION"
    echo "INITRD /tce/boot/custom/core-$RELEASE_VERSION.gz"
    # One line, whatever is in the file.
    echo "APPEND $(tr '\n' ' ' < "$BOOT_OPTIONS")"
  } > extlinux.conf
  put extlinux.conf "$(dirname "$MENU")"
  echo "560Z: added $RELEASE_VERSION to the boot menu. The previous menu is $BACKUP"
}

install_release()
{
  KERNEL_ID=$1
  cd "$ARRIVALS"
  for SUMS in *.md5.txt; do
    md5sum -c "$SUMS" > /dev/null || die "${SUMS%.md5.txt} didn't arrive whole"
  done
  # tce-load finds the extensions, and checks their md5, here.
  for FILE in *-"$KERNEL_ID".tcz *-"$KERNEL_ID".tcz.md5.txt; do
    put "$FILE" "$TCE/optional"
  done
  sudo mkdir -p "$BOOT/custom"
  put "bzImage-$RELEASE_VERSION" "$BOOT/custom"
  put "core-$RELEASE_VERSION.gz" "$BOOT/custom"
  sync
  add_menu_entry
  sync
  cd /
  rm -rf "$ARRIVALS"
  echo "560Z: done. Restart it and choose $RELEASE_VERSION."
}

[ $# -eq 3 ] || die "usage: install-release.sh check RELEASE_VERSION KILOBYTES, or install-release.sh install RELEASE_VERSION KERNEL_ID"
RELEASE_VERSION=$2

# The tce/ folder that this boot uses. When there is none on the disk, it's /tmp/tce, in RAM.
TCE=$(readlink /etc/sysconfig/tcedir)
case $TCE in
  /mnt/*) ;;
  *) die "tce/ is in $TCE, not on the disk" ;;
esac
ARRIVALS=$TCE/arrivals-$RELEASE_VERSION
mount_boot_partition

case $1 in
  check) check "$3" ;;
  install) install_release "$3" ;;
  *) die "check or install, not $1" ;;
esac
