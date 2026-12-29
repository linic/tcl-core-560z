#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
###################################################################

##################################################################
# Why is USB, or the network through it, slow? Run on the 560Z, it
# prints what it takes to find out: the interrupts, what the kernel
# said about them, the devices which use them, and pings to the
# router. It only reads, and changes nothing.
#
# From the build machine:
#   ssh 560z 'sh -s' < daily-tools/usb-report.sh > report.txt
##################################################################

exec 2>&1
ROUTER=${1:-$(route -n | awk '$1 == "0.0.0.0" { print $2; exit }')}
echo "=== kernel";     uname -r; cat /proc/cmdline
echo "=== interrupts"; cat /proc/interrupts
echo "=== kernel messages"
dmesg | grep -iE 'nobody cared|Disabling IRQ|_SB_.LNK|setting ELCR|uhci_hcd|usb 1-|r8152'
# Three sizes, in case the adapter only holds back the packets of some sizes.
for size in 56 40 100; do echo "=== ping, size $size"; ping -c 20 -s $size "$ROUTER"; done
echo "=== interrupts, after the pings"; grep -E '^ *(9|10|11):' /proc/interrupts
echo "=== PnP devices and what they use"
for d in /sys/bus/pnp/devices/*; do echo "$d $(cat "$d/id")"; cat "$d/resources"; done
echo "=== PCI configuration"
for d in /sys/bus/pci/devices/*; do echo "$d"; sudo hexdump -v -e '16/1 "%02x " "\n"' "$d/config"; done
echo "=== the BIOS's ACPI table (gzip, in hexadecimal)"
sudo cat /sys/firmware/acpi/tables/DSDT | gzip -9 | hexdump -v -e '32/1 "%02x" "\n"'
echo "=== end"
