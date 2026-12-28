# Build the following for the 560z
# - bzImage
# - core.gz
# - ipv6-netfilter-x.y.z-tinycore-560z.tcz
# - net-modules-x.y.z-tinycore-560z.tcz
# - parport-modules-x.y.z-tinycore-560z.tcz
# - pcmcia-modules-x.y.z-tinycore-560z.tcz
# - usb-modules-x.y.z-tinycore-560z.tcz
# - wireless-x.y.z-tinycore-560z.tcz
# with sound for the CS4237B: see cs4237b/README.md.

# Compatible with regular kernels from
# https://www.kernel.org/
# and SLTS kernels from
# https://git.kernel.org/pub/scm/linux/kernel/git/cip/linux-cip.git/refs/tags
# For more details about CIP support schedule see
# https://wiki.linuxfoundation.org/civilinfrastructureplatform/start

# Only set the CIP_NUMBER when your kernel is an SLTS CIP.
# For example 4.4.302-cip97
# CIP_NUMBER=97
# There are 2 ways to replace the modules in core.gz:
# 1. get core.gz, unpack it and remove the modules since it is rootfs.gz + modules.gz
# 2. get rootfs.gz directly
# Note: for 16.0beta1, core.gz doesn't exist yet. So rootfs.gz must be used.
# See the Dockerfile for more details about how the modules are replaced.
CORE_GZ=rootfs.gz
ITERATION=1
# This refers to the LOCAL_VERSION variable in the kernel .config file.
LOCAL_VERSION=-tinycore-560z
KERNEL_VERSION_TRIPLET=6.18.71
TCL_MAJOR_VERSION=17
# release, or release_candidates for an alpha or a beta of the next Tiny Core: that's the folder
# of tinycorelinux.net which has its files.
TCL_RELEASE_TYPE=release
TCL_DOCKER_IMAGE_VERSION=17.x

# The 560Z's name in ~/.ssh/config, or tc@ADDRESS. See docs/ssh.md.
HOST_560Z=560z

# Where make publish puts the release, and the key it signs with: the file with its public part and
# its fingerprint.
GITHUB_URL=https://github.com/linic/tcl-core-560z
SIGNING_KEY=linic.asc
SIGNING_KEY_FINGERPRINT=94F088788DDCF62B42051F555A047790CC06309F

.PHONY: all edit build install-560z publish publish-check push-image trim

all: edit build

edit:
	tools/edit-config.sh ${KERNEL_VERSION_TRIPLET}.${TCL_MAJOR_VERSION}.${ITERATION} ${TCL_DOCKER_IMAGE_VERSION} ${CIP_NUMBER}

trim:
	tools/trim.sh ${KERNEL_VERSION_TRIPLET}.${TCL_MAJOR_VERSION}.${ITERATION} ${TCL_RELEASE_TYPE} ${CORE_GZ}

build:
	tools/build-all.sh ${KERNEL_VERSION_TRIPLET}.${TCL_MAJOR_VERSION}.${ITERATION} ${TCL_RELEASE_TYPE} ${CORE_GZ} ${LOCAL_VERSION} ${TCL_DOCKER_IMAGE_VERSION} ${CIP_NUMBER}

# Copy the release to the 560Z and add it to its boot menu.
install-560z:
	tools/install-560z.sh ${KERNEL_VERSION_TRIPLET}.${TCL_MAJOR_VERSION}.${ITERATION} ${LOCAL_VERSION} ${HOST_560Z} ${CIP_NUMBER}

# Sign the release and publish it on GitHub, once its commit is there.
publish:
	tools/publish.sh ${KERNEL_VERSION_TRIPLET}.${TCL_MAJOR_VERSION}.${ITERATION} ${LOCAL_VERSION} ${GITHUB_URL} ${SIGNING_KEY} ${SIGNING_KEY_FINGERPRINT} ${CIP_NUMBER}

# Check what make publish would do, without signing or uploading anything.
publish-check:
	DRY_RUN=yes tools/publish.sh ${KERNEL_VERSION_TRIPLET}.${TCL_MAJOR_VERSION}.${ITERATION} ${LOCAL_VERSION} ${GITHUB_URL} ${SIGNING_KEY} ${SIGNING_KEY_FINGERPRINT} ${CIP_NUMBER}

# Push the Docker image that built the release to hub.docker.com.
IMAGE=linichotmailca/tcl-core-560z
push-image:
	sudo docker push ${IMAGE}:${KERNEL_VERSION_TRIPLET}$(if ${CIP_NUMBER},-cip${CIP_NUMBER}).${TCL_MAJOR_VERSION}.${ITERATION}
	sudo docker push ${IMAGE}:latest
