#!/bin/sh

###################################################################
# Copyright (C) 2025  linic@hotmail.ca Subject to GPL-3.0 license.#
# https://github.com/linic/tcl-core-560z                          #
###################################################################

##################################################################
# Build the modules.tcz files.
##################################################################

set -e
trap 'echo "Error on line $LINENO"' ERR

HOME_TC=/home/tc
CACHE=$HOME_TC/cache
CORE_READY_FILES_PATH=$HOME_TC/core-ready
CORE_READY_MODULES_PATH=$CORE_READY_FILES_PATH/lib/modules
INSTALL_MOD_PATH=$HOME_TC/modules
ROOTFS_CACHE=$CACHE/rootfs
TOOLS=/home/tc/tools

ARGUMENT_ERROR_MESSAGE="RELEASE_VERSION, KERNEL_ID, KERNEL_NAME are needed. For example: ./build-modules-tcz.sh 4.4.302-cip97.16.1 4.4.302-cip97-tinycore-560z linux-cip-4.4.302-cip97"
if [ ! $# -ge 3 ]; then
  echo "$ARGUMENT_ERROR_MESSAGE"
  exit 1
fi

RELEASE_VERSION=$1
KERNEL_ID=$2
KERNEL_NAME=$3

if [ $# -eq 4 ]; then
  EMPTY=$4
  echo "Building .tcz with readme files in them because there are no modules to package."
fi

echo "Building modules.tcz files using arguments: $RELEASE_VERSION, $KERNEL_ID, $KERNEL_NAME"

RELEASE_DIRECTORY=$HOME_TC/release/$RELEASE_VERSION
mkdir -p $RELEASE_DIRECTORY

cd $HOME_TC/$KERNEL_NAME

if [ -z "$EMPTY" ]; then
  echo "Modules exist. Running make modules_install..."
  mkdir $INSTALL_MOD_PATH
  make INSTALL_MOD_PATH=$INSTALL_MOD_PATH modules_install

  # Arranging the custom built modules which will work with the customer kernel.
  # This is ultimately for core.gz as explained in
  # https://wiki.tinycorelinux.net/doku.php?id=wiki:custom_kernel&s[]=custom&s[]=kernel
  if [ ! -d $CORE_READY_MODULES_PATH ]; then sudo mkdir -p $CORE_READY_MODULES_PATH; fi
  ls $INSTALL_MOD_PATH/lib/modules/
  sudo cp -rv $INSTALL_MOD_PATH/lib/modules/$KERNEL_ID $CORE_READY_MODULES_PATH/

  # Let's compress the modules with gzip and advdef since it is like that in the official core.gz
  cd $CORE_READY_MODULES_PATH/$KERNEL_ID
  sudo $TOOLS/compress-modules.sh

  # edit modules.* files since they refer to the old .ko file and not the .ko.gz and won't load otherwise.
  sudo $TOOLS/edit-modules-dep-order.sh

  # source and build are there by default, but they're not needed
  if [ -d "source" ]; then sudo rm source; fi
  sudo rm build
fi

# Make one NAME-KERNEL.tcz.
# $1 is the NAME, like alsa-modules.
# The other parameters are the folders of modules that go in it, like kernel/sound. They
# are moved out of the modules which go in core.gz.
make_tcz()
{
  TCZ_NAME=$1-$KERNEL_ID
  shift
  TCZ_MODULES_PATH=$TCZ_NAME/usr/local/lib/modules/$KERNEL_ID

  for FOLDER in "$@"; do
    if [ -d $CORE_READY_MODULES_PATH/$KERNEL_ID/$FOLDER ]; then
      # mv into a folder which exists would make kernel/sound/sound. Only create its parent.
      mkdir -p "$(dirname $TCZ_MODULES_PATH/$FOLDER)"
      sudo mv $CORE_READY_MODULES_PATH/$KERNEL_ID/$FOLDER $TCZ_MODULES_PATH/$FOLDER
    else
      mkdir -p $TCZ_MODULES_PATH/$FOLDER
      echo "No modules in $FOLDER. They should be built in the kernel. This tcz is there for the .tcz.dep files which ask for it." >> $TCZ_NAME/readme-$TCZ_NAME.tcz.txt
    fi
  done

  mksquashfs $TCZ_NAME $TCZ_NAME.tcz > $TCZ_NAME.tcz.mksquashfs-output.txt 2>&1
  unsquashfs -l $TCZ_NAME.tcz > $TCZ_NAME.tcz.list.txt 2>&1
}

cd $RELEASE_DIRECTORY
make_tcz alsa-modules kernel/sound
# wireless and ipv6-netfilter have to come before net-modules, which takes what is left in the same folders.
make_tcz wireless kernel/drivers/net/wireless
make_tcz ipv6-netfilter kernel/net/ipv4/netfilter kernel/net/netfilter kernel/net/ipv6
make_tcz net-modules kernel/net kernel/drivers/net
make_tcz usb-modules kernel/drivers/usb
make_tcz pcmcia-modules kernel/drivers/pcmcia
make_tcz parport-modules kernel/drivers/parport
