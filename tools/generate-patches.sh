#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
# https://github.com/linic/tcl-core-560z                          #
###################################################################

##################################################################
# Make the patches in cs4237b/patches/ again, after a change in
# the files of cs4237b/source-*/.
#
# Run it by hand, from cs4237b/. It compares each file with the
# kernel's own version, which has to be next to it with .orig at
# the end of its name.
##################################################################

. "$(dirname "$0")/common.sh"

PATCHED_FILES="sound/isa/wss/wss_lib.c sound/isa/cs423x/cs4236_lib.c sound/isa/cs423x/cs4236.c include/sound/wss.h"

usage()
{
  echo "Please enter the linux kernel version"
  echo "Example: ../tools/generate-patches.sh 6.18.8"
}

generate_patches()
{
  if ! get_suffix "$@"; then
    return 1
  fi

  SOURCE="source-$SUFFIX"
  if [ ! -d "$SOURCE" ] && [ -d "source-$1" ]; then
    SOURCE="source-$1"
  fi
  if [ ! -d "$SOURCE" ]; then
    echo "No source dir for $1 (tried source-$SUFFIX and source-$1)"
    return 1
  fi

  # Check all the files before writing: without its .orig, a file would get an empty patch.
  for FILE in $PATCHED_FILES; do
    if [ ! -f "$SOURCE/$FILE" ] || [ ! -f "$SOURCE/$FILE.orig" ]; then
      echo "$SOURCE/$FILE and $SOURCE/$FILE.orig are both needed. Nothing was changed."
      echo "The .orig is the same file from the kernel's own sources."
      return 1
    fi
  done

  PATCH="patches/patches-$SUFFIX"
  mkdir -pv "$PATCH"

  for FILE in $PATCHED_FILES; do
    # The labels make the headers "--- a/FILE" and "+++ b/FILE", which patch -p1 expects.
    diff -u --label "a/$FILE" --label "b/$FILE" "$SOURCE/$FILE.orig" "$SOURCE/$FILE" > "$PATCH/$(basename "$FILE").patch"
  done
  echo "The patches are in $PATCH."
}

main()
{
  if [ $# -ne 1 ]; then
    usage
    exit 1
  fi

  case "$1" in
    *.*.*)
      generate_patches "$1"
      ;;
    *)
      usage
      exit 1
      ;;
  esac

  exit "$?"
}

main "$@"
