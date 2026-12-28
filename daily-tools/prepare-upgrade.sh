#!/bin/sh

###################################################################
# Copyright (C) 2025  linic@hotmail.ca Subject to GPL-3.0 license.#
# https://github.com/linic/tcl-core-560z                          #
###################################################################

##################################################################
# This script is useful when moving to a new version of tinycore.
# For example, before moving from 15.x to 16.0beta1, copy the
# .tcz files in /home/tc/tc15. Then, on the build machine, run
# make install-560z to get the new kernel, and reboot. After reboot,
# install your extensions again and you'll get the extensions from
# the new release. Start with openssh, or make install-560z can't
# connect anymore: tce-load -wil openssh && sudo /usr/local/sbin/sshd
##################################################################

if [ ! $# -eq 1 ]; then
  echo "Please enter a folder name for backing up the .tcz files. Example: prepare-upgrade.sh tc16"
  exit 1
fi

if [ ! -f /home/tc/configuration/sda-tcz-files ]; then
  echo "Please create the /home/tc/configuration/sda-tcz-files "\
    "file and add the 'sdaX' (replace X with a number) where the "\
    ".tcz files are."
  exit 2
fi

export sda_tcz_files=$(cat /home/tc/configuration/sda-tcz-files)

BACKUP_DIRECTORY=$1

mkdir -p $BACKUP_DIRECTORY
mv -v /mnt/$sda_tcz_files/tce/optional/* $BACKUP_DIRECTORY

# I found that these can often be reused between TCL versions.
# I'm using the one from TCL 14.x successfully with TCL 15.x and 16.x
cp $BACKUP_DIRECTORY/mylocale.tcz* /mnt/$sda_tcz_files/tce/optional/
cp $BACKUP_DIRECTORY/kmaps.tcz* /mnt/$sda_tcz_files/tce/optional/

