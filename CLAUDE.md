# CLAUDE.md — tcl-core-560z

This repo builds a custom TinyCore Linux kernel and `core.gz` for the IBM ThinkPad 560Z (Pentium II, 64 MB RAM). Read this file before doing anything else in this repo.

## Purpose

The 560Z has too little RAM to boot recent TinyCore Linux with the stock kernel. This repo produces a minimal custom kernel and root filesystem that fits. It also carries a custom ALSA driver for the CS4237B sound chip (`cs4237b/`), which the stock `snd-cs4236` driver fails to support on this machine.

## Branching

**Never commit directly to `main`**. Always work on a named branch.

## Build

Artifacts are produced by Docker:

```bash
make                 # edit-config → build
make install-560z    # over ssh, to test it: docs/ssh.md
```

Output lands in `release/<kernel>.<tcl-major>.<iteration>/` (e.g. `release/6.18.71.17.1/`).

## Releasing on GitHub

Only linic publishes: `make publish` needs the secret signing key. README.md, "Publishing", has the steps.

- Before that, `make publish-check` can run anywhere: it neither signs nor uploads.
- The text of the release goes in `release/<version>/README.md`. That folder isn't in git.
- `tools/build-inputs.sh` lists what a release is built from. A new file that the Dockerfile copies has to be in its list.

## CS4237B driver

- Source: `cs4237b/`
- **Read `cs4237b/README.md` first**: which kernel gets which driver, and how to check sound on the 560Z
- `cs4237b/docs/01-why-the-hacks-make-it-work.md`: what the chip lacks on the 560Z
- Compiling works in Docker (`make build`). Only linic can test on the physical 560Z

## Kernel configuration

- `docs/config-6.18-inventory.md`: what each group of options in `.config-6.18` is for
- `docs/config-6.18-trimming.md`: what could be turned off, and what that would save
