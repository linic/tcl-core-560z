#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
###################################################################

##################################################################
# Install a release on the 560Z, over ssh. "make install-560z" runs
# it, on the build machine, after "make build".
#
#   install-560z.sh VERSION_QUINTUPLET LOCAL_VERSION HOST [CIP_NUMBER]
#
# HOST is the 560Z's name in ~/.ssh/config, or tc@ADDRESS.
# docs/ssh.md says how to set up ssh on both machines.
#
#   this machine                          the 560Z
#   ------------                          --------
#   1. checks the md5 of each file
#   2. opens one ssh connection
#   3. install-release.sh check     --->  is everything there to
#                                         install? In which folder
#                                         should the files arrive?
#   4. scp                          --->  the files, on its disk
#   5. install-release.sh install   --->  checks the md5s, moves the
#                                         files to their places, then
#                                         adds the boot entry
#
# daily-tools/install-release.sh is the part which runs on the 560Z.
# It goes through ssh each time, so there's no copy of it to keep up
# to date over there.
##################################################################

set -e
. "$(dirname "$0")/common.sh"

if [ $# -lt 3 ] || ! release_names "$1" "$2" "${4:-}" > /dev/null; then
  die "give the version, the local version, the 560Z and, optionally, a CIP number. For example: install-560z.sh 6.18.71.17.1 -tinycore-560z 560z"
fi
HOST=$3
INSTALLER=$(cd "$(dirname "$0")/../daily-tools" && pwd)/install-release.sh

cd "$RELEASE_DIRECTORY" 2> /dev/null || die "no $RELEASE_DIRECTORY: run make build first"
FILES=""
for FILE in $RELEASE_FILES; do
  md5sum --check --quiet "$FILE.md5.txt" || die "$RELEASE_DIRECTORY/$FILE isn't the file that make build made"
  FILES="$FILES $FILE $FILE.md5.txt"
done
# $FILES is a list of plain names.
# shellcheck disable=SC2086
KILOBYTES=$(du --apparent-size --block-size=1K --total $FILES | tail -n 1 | cut -f 1)

# Every ssh and scp below goes through one connection: a Pentium II takes a while to open each one.
SOCKET_DIRECTORY=$(mktemp -d)
SOCKET=$SOCKET_DIRECTORY/560z
close_connection()
{
  ssh -o ControlPath="$SOCKET" -O exit "$HOST" 2> /dev/null || true
  rm -rf "$SOCKET_DIRECTORY"
}
trap close_connection EXIT
trap 'exit 1' HUP INT TERM

echo "Connecting to $HOST..."
ssh -o ControlMaster=yes -o ControlPath="$SOCKET" -o ConnectTimeout=20 -fN "$HOST" \
  || die "can't connect to $HOST. Is it on, with sshd running? docs/ssh.md says how to set it up"

# Run install-release.sh on the 560Z with the arguments $@.
installer()
{
  ssh -o ControlPath="$SOCKET" "$HOST" sh -s -- "$@" < "$INSTALLER"
}

ARRIVALS=$(installer check "$RELEASE_VERSION" "$KILOBYTES") || die "nothing was changed on $HOST"

# -O: the older scp protocol. It works with Dropbear too, which doesn't have the sftp server that
# scp uses without it.
# shellcheck disable=SC2086
scp -O -o ControlPath="$SOCKET" $FILES "$HOST:$ARRIVALS/" || die "the copy stopped. Run this again: the boot menu wasn't changed"

installer install "$RELEASE_VERSION" "$KERNEL_ID" || die "the installation stopped. The entries of the boot menu which were there still work"
