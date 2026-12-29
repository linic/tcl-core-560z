# CS4237B sound on the ThinkPad 560Z

The 560Z's sound chip is a Cirrus Logic CS4237B. Linux's own `snd-cs4236`
driver knows that chip, but it needs the chip's control device
(`CSC0010`), and the 560Z's BIOS only lists the sound device (`CSC0000`).
The driver gives up with:

```
cs4236+ chip detected, but control port 0xffffffff is not valid
```

This folder makes sound work without the control device, in two ways:

| Kernel | `.config` | What the build does |
|---|---|---|
| 6.18 | `.config-6.18`, which sets `CONFIG_SND_CS4237B` | adds the `snd-cs4237b` driver, `src/` |
| 4.4, 5.10, 6.12 | `.config-4`, `.config-5`, `.config-6` | patches `snd-cs4236`, `patches/` |

`tools/add-cs4237b.sh` does it, for `make build` and for `make edit`.

## What is in this folder

- `src/sound/isa/cs4237b/`: the `snd-cs4237b` driver.
- `src/integration-patches/`: the two lines which add the driver to the
  kernel's `sound/isa/Kconfig` and `sound/isa/Makefile`.
- `patches/`: the patches for the older kernels.
- `source-*/`: the patched files that `tools/generate-patches.sh` makes the
  patches from.
- `docs/01-why-the-hacks-make-it-work.md`: what the chip lacks on the 560Z,
  and why each change in the patches is there.
- `CS4237B.PDF`: the chip's datasheet.

## The snd-cs4237b driver

It is `cs4236.c` and `cs4236_lib.c` from the kernel, without everything that
goes through the control device. The kernel's `snd-wss-lib` does most of the
work and is not changed: `snd_wss_create()` accepts a missing control port
(`cport = -1`). So the driver fits next to the kernel's own drivers and
breaks no other sound card.

It has playback, capture, FM synthesis and the mixer. S/PDIF and the 3D
effects are only reachable through the control device, so it has neither.

It needs Linux 5.15 or newer, for `snd_devm_card_new()`. To move an older
kernel line to it, write `CONFIG_SND_CS4237B=y` in its `.config-*` by hand,
then run `make edit`.

### Good to know

- **It is built into the kernel.** `.config-6.18` has no modules
  (`# CONFIG_MODULES is not set`), so `modprobe` and blacklists do not
  apply, and `alsa-modules-KERNEL.tcz` is there only because `alsa.tcz`
  asks for it.
- **`snd-cs4236` is built in too.** Both want `CSC0000`. `snd-cs4237b`
  starts first, because its line comes first in `sound/isa/Makefile`. The
  stock driver only gets the device if `snd-cs4237b` refused it.
- **It has to offer whole sample rates.** The chip divides a clock, so its
  48000 Hz is really 47972.8 Hz. `snd-cs4236` tells ALSA about these
  fractions (`snd_pcm_hw_constraint_ratnums()`), and `snd-cs4237b` gives a
  list of whole rates instead (`snd_pcm_hw_constraint_list()`). Before it
  plays, ALSA asks the driver what the card can do
  (`SNDRV_PCM_IOCTL_HW_REFINE`), and the fractions make the default device
  ask far too often:

  | Asked before playing | With fractions | With whole rates |
  |---|---|---|
  | `aplay`, one sample rate | 17,000 to 22,000 times | 100 to 115 times |
  | `mpg123`, which tries many rates | 218,055 times | 950 times |
  | Wait before `mpg123` plays on the 560Z | almost 60 s | 1 s or less |

  `aplay` also stops with a failed assertion at 16000 and 32000 Hz with the
  fractions. The device `hw:0,0` has no wait either way: only ALSA's
  conversions (`plug`, which the default device uses) ask that much. To count
  the questions (these were counted in QEMU, see "Tested"):
  `strace -o t mpg123 -q -n 38 your.mp3; grep -c 0xc25c4110 t`.
- **One line in `dmesg` says that it found the chip:**
  `WSS-side CS4236_VERSION = 0xe8 (chip id 0x08, rev 0x7)`. For the ports,
  the IRQ and the DMA channels, set `CONFIG_SND_CS4237B_DEBUG=y`.
- **An `asound.state` saved with a patched kernel** lists S/PDIF and 3D
  controls that this driver does not have. Save it again:
  `sudo alsactl store CS4237B`.

## Trying a new kernel on the 560Z

```sh
dmesg | grep -i -e cs423 -e wss -e calibration
cat /proc/asound/cards
sudo alsactl init CS4237B
alsamixer                      # Master Digital and PCM up
mpg123 your.mp3
arecord -f cd -d 5 test.wav && aplay test.wav
sudo alsactl store CS4237B
```

| What you see | What it means |
|---|---|
| The `CS4236_VERSION = 0xe8` line and a card named `CS4237B` | The driver has the chip. |
| No line from `snd-cs4237b`, but `control port 0xffffffff is not valid` | Only the stock driver is in this kernel. Look for `CONFIG_SND_CS4237B=y` in the `.config`. |
| A card named `CS4236B` | `snd-wss-lib` did not recognize the exact chip. `alsactl init CS4237B` won't find it under that name. |
| `chip id 0x.. is not CS4237B (0x08); refusing to bind` | The version register gave something else than `0xe8`. |
| `mce_down - auto calibration time out` | The chip was slow to calibrate. The driver goes on. |
| `can't grab port`, `IRQ`, `DMA1` or `DMA2` | Something else uses the chip's resources. |
| The card is there, but no sound | The mixer: `sudo alsactl init CS4237B`, then the volume keys (Fn). |

## Tested

- **On the 560Z:** release 6.18.71.17.1 boots, the sound is clear, and
  `mpg123` starts playing in 1 second or less.
- **In QEMU**, whose CS4231A was changed to answer like a CS4237B without a
  control device, on a Pentium II with 64 MB: 6.18.71 boots, `snd-cs4237b`
  gets the card before the stock driver, the mixer works, and a tone plays
  at the right pitch on both channels. QEMU can't record from this chip.
- **Not tested:** recording on the 560Z with 6.18.71.

## Ideas

- **Turn off `CONFIG_SND_CS4236` in `.config-6.18`.** The 560Z does not need
  it next to `snd-cs4237b`. That saves about 15 KB of kernel.
- **Give the older kernels whole sample rates too.** The `snd-cs4236` that
  `patches/` changes still has the fractions, so `mpg123` should wait there
  as well.
- **Leave boards with a control device to `snd-cs4236`.** A kernel for other
  machines would need `snd-cs4237b` to refuse when it finds a `CSC0010`.
- **Send the driver to the kernel.** `sound/` patches go to
  linux-sound@vger.kernel.org. The whole sample rates should help every card
  that `snd-cs4236` drives. The clearer names, the comments and the
  `snd_wss_wait_delay()` helper of `source-*/sound/isa/wss/wss_lib.c` could
  go too, but not its deletions: other sound cards use that code
  (section 3.b of `docs/01-why-the-hacks-make-it-work.md`).
