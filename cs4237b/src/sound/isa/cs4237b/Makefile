# SPDX-License-Identifier: GPL-2.0-only
#
# Makefile for the ALSA CS4237B (no-control-port) driver.
#
# Designed to be dropped into sound/isa/cs4237b/ alongside the
# unmodified sound/isa/cs423x/ and sound/isa/wss/ directories.
#

ccflags-$(CONFIG_SND_CS4237B_DEBUG) += -DDEBUG

snd-cs4237b-y := cs4237b.o cs4237b_lib.o

obj-$(CONFIG_SND_CS4237B) += snd-cs4237b.o
