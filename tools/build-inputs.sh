#!/bin/sh

###################################################################
# Copyright (C) 2026 linic@hotmail.ca Subject to GPL-3.0 license. #
###################################################################

##################################################################
# List the files of this repository that "make build" gives to
# Docker, each with the id that git gives to its content:
#
#   build-inputs.sh           as they are now in this folder
#   build-inputs.sh COMMIT    as they are in COMMIT
#
# Two lists which are the same mean that COMMIT has exactly what the
# release was built from. "make build" saves the first one in
# built-from.txt, and "make publish" compares it with the commit
# that it's about to tag.
#
# Why not save the commit itself: "make edit" and "make build" change
# files which are in git (.config-*, docker-compose.yml), so the
# commit which has them can only be made after the build. This way,
# the files which were tested on the 560Z are the ones which get
# published, without another build.
##################################################################

set -eu
cd "$(dirname "$0")/.."

# git add works on a copy of git's index: the real one, and what's staged in it, don't change.
TEMPORARY=$(mktemp -d)
trap 'rm -rf "$TEMPORARY"' EXIT
REAL_INDEX=$(git rev-parse --git-path index)
export GIT_INDEX_FILE="$TEMPORARY/index"

# What the Dockerfile copies, without the scripts of tools/ which only run on the build machine
# once the release is there.
set -- "${1:-}" '.config-*' Dockerfile docker-compose.yml cs4237b/src cs4237b/patches tools \
  ':!tools/build-inputs.sh' ':!tools/install-560z.sh' ':!tools/publish.sh'
COMMIT=$1
shift

if [ -n "$COMMIT" ]; then
  git read-tree "$COMMIT"
else
  cp "$REAL_INDEX" "$GIT_INDEX_FILE"
  git add --all -- "$@"
fi
git ls-files --stage -- "$@"
