#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
# https://github.com/linic/tcl-core-560z                          #
###################################################################

##################################################################
# Make the CS4237B of the 560Z work in a kernel source tree. Run
# this from the root of that tree, once pick-config.sh has put the
# .config there. The .config decides how it is done:
# - It sets CONFIG_SND_CS4237B (.config-6.18): add the snd-cs4237b
#   driver of cs4237b/src/ next to the stock drivers. It needs
#   Linux 5.15 or newer, for snd_devm_card_new().
# - It does not (.config-4, .config-5 and .config-6): patch the
#   stock cs4236 driver with cs4237b/patches/.
#
# To move a kernel to the new driver, write CONFIG_SND_CS4237B=y in
# its .config-* by hand, then run make edit.
##################################################################

set -e

TOOLS=$(cd "$(dirname "$0")" && pwd)
# A copy of the src/ and patches/ folders of the repo's cs4237b/.
CS4237B_PATCHES=${CS4237B_PATCHES:-/home/tc/cs4237b}

if [ $# -ne 1 ]; then
  echo "Please enter the linux kernel version, for example: ../tools/add-cs4237b.sh 6.18.24"
  exit 1
fi
KERNEL_VERSION=$1

if [ ! -f .config ] || [ ! -d sound/isa ]; then
  echo "$(pwd) is not a kernel source tree with a .config in it."
  exit 2
fi

if grep -q '^CONFIG_SND_CS4237B=' .config; then
  echo "Adding the snd-cs4237b driver."
  cp -r "$CS4237B_PATCHES/src/sound/isa/cs4237b" sound/isa/
  patch -p1 < "$CS4237B_PATCHES/src/integration-patches/sound-isa-Kconfig.patch"
  patch -p1 < "$CS4237B_PATCHES/src/integration-patches/sound-isa-Makefile.patch"
else
  echo "Patching the stock cs4236 driver."
  cp -r "$CS4237B_PATCHES"/patches/patches-* .
  "$TOOLS/pick-patches.sh" "$KERNEL_VERSION"
  "$TOOLS/patch-cs4236.sh"
fi
