#!/bin/sh

###################################################################
# Copyright (C) 2025  linic@hotmail.ca Subject to GPL-3.0 license.#
# https://github.com/linic/tcl-core-560z                          #
###################################################################

##################################################################
# Publish release/RELEASE/ as a GitHub release, signed, from this
# machine: "make publish". It works like tcz-kit's tcz-gh-release.
#
#   publish.sh VERSION_QUINTUPLET LOCAL_VERSION GITHUB_URL \
#              KEY FINGERPRINT [CIP_NUMBER]
#
# KEY is the file with the public part of the signing key, and
# FINGERPRINT is what it must be.
#
# Everything is checked before anything is signed or uploaded:
#   - the files are the ones that make build made (SHA256SUMS);
#   - HEAD has what they were built from (built-from.txt, see
#     build-inputs.sh);
#   - HEAD is the last commit of a branch at GITHUB_URL: git push
#     there first;
#   - the tag, if it's there already, is on HEAD.
#
# Then gpg signs SHA256SUMS. That one signature covers every file,
# since SHA256SUMS has their checksums. gh uploads all of it and puts
# the tag on HEAD.
#
# The release's text is release/RELEASE/README.md, or the few lines
# of default_notes when there's none.
#
# DRY_RUN=yes ("make publish-check") stops after the checks. It needs
# neither gh nor the secret part of the key.
##################################################################

set -e
. "$(dirname "$0")/common.sh"

if [ $# -lt 5 ] || ! release_names "$1" "$2" "${6:-}" > /dev/null; then
  die "give the version, the local version, the GitHub repository, the public key, its fingerprint and, optionally, a CIP number. See the Makefile"
fi
GITHUB_URL=$3
KEY=$4
FINGERPRINT=$5
DRY_RUN=${DRY_RUN:-no}

for PROGRAM in git gpg gpgv sha256sum; do
  command -v $PROGRAM > /dev/null || die "$PROGRAM is missing"
done
[ "$DRY_RUN" = yes ] || command -v gh > /dev/null || die "gh is missing. See https://cli.github.com, then: gh auth login"

TEMPORARY=$(mktemp -d)
trap 'rm -rf "$TEMPORARY"' EXIT

# The files.
for FILE in SHA256SUMS built-from.txt; do
  [ -s "$RELEASE_DIRECTORY/$FILE" ] || die "no $RELEASE_DIRECTORY/$FILE: run make build. It takes the kernel from the cache if it's there"
done
(cd "$RELEASE_DIRECTORY" && sha256sum --check --quiet --strict SHA256SUMS) \
  || die "$RELEASE_DIRECTORY has files which make build didn't make"
UPLOADS=""
for FILE in $RELEASE_FILES; do
  for NAME in "$FILE" "$FILE.md5.txt"; do
    grep -q "  $NAME\$" "$RELEASE_DIRECTORY/SHA256SUMS" || die "$RELEASE_DIRECTORY/SHA256SUMS doesn't have $NAME: run make build"
    UPLOADS="$UPLOADS $NAME"
  done
done

# What they were built from.
tools/build-inputs.sh HEAD > "$TEMPORARY/head"
if ! diff "$RELEASE_DIRECTORY/built-from.txt" "$TEMPORARY/head" > "$TEMPORARY/differences"; then
  awk -F '\t' '/^[<>]/ { print "  " $2 }' "$TEMPORARY/differences" | sort -u >&2
  die "the last commit has something else in these files than what $RELEASE_VERSION was built from. Commit what it was built from, or run make build again"
fi

# What GitHub has.
HEAD=$(git rev-parse HEAD)
REFS=$(GIT_TERMINAL_PROMPT=0 git ls-remote "$GITHUB_URL.git") || die "can't read $GITHUB_URL"
echo "$REFS" | awk -v head="$HEAD" '$1 == head && $2 ~ /^refs\/heads\// { found = 1 } END { exit !found }' \
  || die "$GITHUB_URL doesn't have the last commit at the end of a branch: git push first"
# An annotated tag has two lines: its own id, then, with ^{}, the commit's.
TAGGED=$(echo "$REFS" | awk -v tag="refs/tags/$RELEASE_VERSION" '$2 == tag || $2 == tag "^{}" { commit = $1 } END { print commit }')
if [ -n "$TAGGED" ] && [ "$TAGGED" != "$HEAD" ]; then
  die "the tag $RELEASE_VERSION is already at $GITHUB_URL, on another commit: $TAGGED. For a new release, change ITERATION in the Makefile"
fi

# The key. gpgv checks a signature with the keys of one file only, whatever is in ~/.gnupg.
FOUND=$(gpg --show-keys --with-colons "$KEY" | awk -F: '$1 == "fpr" { print $10; exit }')
[ "$FOUND" = "$FINGERPRINT" ] || die "$KEY is the key $FOUND, and the Makefile wants $FINGERPRINT"
gpg --dearmor < "$KEY" > "$TEMPORARY/key.gpg"
signature_is_good()
{
  gpgv --keyring "$TEMPORARY/key.gpg" "$RELEASE_DIRECTORY/SHA256SUMS.sig" "$RELEASE_DIRECTORY/SHA256SUMS" 2> /dev/null
}

default_notes()
{
  cat << END
Linux $KERNEL_VERSION and Tiny Core $TCL_MAJOR.x for the ThinkPad 560Z.

[README.md]($GITHUB_URL/blob/$RELEASE_VERSION/README.md) says what each file is and how to install them.

To check the files, with the key in \`linic.asc\`:

\`\`\`sh
gpg --import linic.asc
gpg --verify SHA256SUMS.sig SHA256SUMS
sha256sum --check SHA256SUMS
\`\`\`
END
}
if [ -f "$RELEASE_DIRECTORY/README.md" ]; then
  cp "$RELEASE_DIRECTORY/README.md" "$TEMPORARY/notes.md"
else
  default_notes > "$TEMPORARY/notes.md"
fi

if [ "$DRY_RUN" = yes ]; then
  echo "Every check passed. make publish would sign and publish $GITHUB_URL/releases/tag/$RELEASE_VERSION, on commit $HEAD, with:"
  for FILE in $UPLOADS SHA256SUMS SHA256SUMS.sig "$(basename "$KEY")"; do
    echo "  $FILE"
  done
  echo "and this text:"
  sed 's/^/  | /' "$TEMPORARY/notes.md"
  exit 0
fi

# gh names a repository github.com/linic/tcl-core-560z.
REPOSITORY=${GITHUB_URL#https://}
gh auth status --hostname "${REPOSITORY%%/*}" > /dev/null 2>&1 || die "gh isn't signed in: gh auth login"
if gh release view "$RELEASE_VERSION" --repo "$REPOSITORY" > /dev/null 2>&1; then
  die "$RELEASE_VERSION is already published. To publish it again, delete it first: gh release delete $RELEASE_VERSION --repo $REPOSITORY"
fi

if ! signature_is_good; then
  gpg --yes --local-user "$FINGERPRINT" --detach-sign --output "$RELEASE_DIRECTORY/SHA256SUMS.sig" "$RELEASE_DIRECTORY/SHA256SUMS"
  signature_is_good || die "$KEY doesn't confirm the signature that gpg just made"
fi

KEY=$(cd "$(dirname "$KEY")" && pwd)/$(basename "$KEY")
cd "$RELEASE_DIRECTORY"
# $UPLOADS is a list of plain names.
# shellcheck disable=SC2086
gh release create "$RELEASE_VERSION" --repo "$REPOSITORY" --target "$HEAD" --title "$RELEASE_VERSION" \
  --notes-file "$TEMPORARY/notes.md" $UPLOADS SHA256SUMS SHA256SUMS.sig "$KEY"
