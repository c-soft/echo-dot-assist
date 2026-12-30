# Echo Plus 2nd gen 2018 (`lidar`)

**Untested.** Worked out from the firmware (Fire OS 6.5.7.5, NS6575/8338) and tried under `qemu-arm` only; it has
**never run on an Echo Plus 2**. It builds, the stock wake word model detects "Alexa" under emulation, and
`scripts/setup.sh lidar` walks the steps below, but nothing here has touched the hardware. Findings:
[docs/re-lidar.md](../../docs/re-lidar.md). Porting guide: [devices/README.md](../README.md).

Model L9D29R (`ro.product.model` AEOLR), `ro.product.device` = `lidar`. MediaTek MT8516, seven microphones, a speaker,
a ring of twelve LEDs, volume and action buttons, a mute button, and a Zigbee/Thread radio.

- **Platform**: the Echo Dot 3's SoC ([`donut`](../donut/README.md): A/B, the same 4.4.22 kernel, kamakiri-style
  BootROM and TWRP) with the Echo Input's software ([`cupcake`](../cupcake/README.md): Android's framework runs, Alexa
  is apps, Wi-Fi is Android's, audio goes through AudioFlinger with Amazon's front end inside the audio HAL;
  `src/hassmic/audio_android.c`). `libpryon.so`, `libopus.so` and `libz.so` are the Echo Input's, byte for byte.
- **Install**: `INSTALL=twrp-ab`, as donut and cupcake: the policy patched under the running OS, written with the files
  into the active system slot. Amazon's apps go off the partition (`STOCK_APPS_OUT`, kept in `/system/hassmic-removed`,
  back with `--uninstall`); this model's Zigbee adapter and beacon broadcaster go with them.
- **Buttons**: volume up/down and action (`gpio-keys`; action is KEY_HELP), mute (`gpio-privacy`, a latch software can
  set but not clear).
- **Light**: a ring of twelve on an ISSI IS31FL3236 (donut's chip and address) behind Amazon's `ledcontroller`. Stock's
  patterns and Home Assistant's "Light ring" show on it. Writing the ring live (LED by LED) is **not** set up: no frame
  file has been measured on an Echo (`scripts/device/led-probe.sh`), so the ring goes by `ledcontroller`'s animations.
- **Light sensor**: a TSL2540. `board.c` reads the calibrated-lux file the stock HAL uses, falling back to the raw
  channels with idme calibration (as cannoli); neither has been seen on this hardware.
- **Wake word**: `libpryon.so` with the stock `en-US/ALEXA` model, plus models from Amazon ("Download from Amazon").
- **Not set up**: the speaker's gain, phone calls (this `mixer_paths.xml` has no `bt-sco` path) and Wi-Fi motion (the
  kernel is donut's, but this Wi-Fi driver is another build whose receive path differs; `device.mk`). Measure or check
  each on an Echo before turning it on.

## Getting in

> **Getting into the Echo is not this project's work**, and the Echo Plus 2 is the hardest of any model here: it has
> **no data port**, so there is no micro-USB shortcut. Two third-party routes, both done entirely by hand:
>
> - **[echo-plus-2-fastboot-twrp][repo]** (TRusselo): the wired BootROM procedure. Open the unit, wires on test pads
>   `TM4` (D+), `TM5` (D−), `TM37` (GND), hold Action while applying power to enter the BootROM (`0e8d:0003`), then its
>   scripts put Kaeru in `expdb`, Koboreru in `tee1`, the 2019 preloader in `boot0` and TWRP in `swdl`. Kaeru skips the
>   image and dm-verity checks, so stock Fire OS still boots afterwards (and so will a changed system).
> - **[echo-plus-2-root][root]** (Tripton): a temporary BootROM root and then a persistent app gate (CVE-2019-2215),
>   on NS6575/8338 only. With that in place, the wire-free path in [repo]'s `WIREFREE-UPGRADE.md` writes the whole
>   unlock chain from a root shell — but read its "one rule that bricked a unit" first.
>
> **The one rule**: the stock preloader loads `tee1`, and Koboreru in `tee1` is built against the 2019 preloader, not
> the stock one. Write `tee1` **last**, in one session, and reboot **exactly once**. Powering off between the `tee1`
> write and that reboot bricks the unit (wires-only recovery).

[repo]: https://github.com/TRusselo/echo-plus-2-fastboot-twrp
[root]: https://github.com/Tripton/echo-plus-2-root

## Install

The guided way, once the Echo is unlocked and on TWRP (or rooted on Fire OS): `scripts/setup.sh lidar` runs the steps
below and checks each one. It does **not** unlock or root the Echo; it names the thread, waits for Enter, and checks.

> **The older the Echo's firmware, the likelier the unlock works.** Every unlock uses a hole in Amazon's software, and
> updates close such holes. Never let the Echo update: do not set it up with the Alexa app, and keep it off Wi-Fi
> until the install puts it there. On this model an update also rewrites `tee1` and the preloader, where the unlock
> lives — one that gets through undoes it, or worse.

### Requirements

Besides the general [requirements](../../README.md#requirements): an Echo Plus 2 from 2018 (L9D29R), the wires or the
half-root above, and these files in `firmware/lidar/` (git-ignored):

| File | Source | sha256 |
|---|---|---|
| `update-kindle-lidar-NS6575_user_8338_0013323244164.bin` | stock Fire OS 6.5.7.5 for `lidar`, [FTVDB](https://ftvdb.com/echo/firmware/com.amazon.lidar.android.os/fb42d275bba5455fb20c92fb8daaf6c6-13323244164-fire-os-6-5-7-5-ns6575-8338-2026-10-14/) | `45e987b21beda1f599019b99d5fbc3f8a7bc922e30d1d7bdaec8a84cdc7c2dd6` |
| `magiskpolicy32` | `lib/armeabi-v7a/libmagiskpolicy.so` of `Magisk-v30.7.apk`; `scripts/setup.sh` fetches it itself | `e5fafc1fa9486950ce9ba476f5723754d260014515ced72b4560238e6c560f3a` |
| `toolchain/android-ndk-r21e/` | unpack <https://dl.google.com/android/repository/android-ndk-r21e-linux-x86_64.zip> into `toolchain/` | – |

The unlock's own files are the threads' (above): they say which, kept current with their procedure. Nothing here
downloads or reads them.

Use exactly this firmware version: everything was worked out against its binaries, and `scripts/probe.sh` checks the
Echo for it.

### Steps

1. **Unlock and root by hand**, as the threads above say. Stop once TWRP is running (`adb` sees it), flash the stock
   firmware into both A/B slots, then install the Echo Dot 3's boot-root until Fire OS is up with a root `adb shell`.
2. **Unpack the firmware and build**: as [cupcake](../cupcake/README.md#2-unpack-the-firmware-and-build), with
   `DEVICE=lidar`. `scripts/probe.sh` must list no `DIFFERENT` library.
3. **Lock down, then join Wi-Fi**: as cupcake (step 3). Do not reboot before step 4 — the Wi-Fi profile survives, the
   lock does not.
4. **Install it, adopt it in Home Assistant**: `scripts/install-system.sh`, then as on
   [donut](../donut/README.md#5-install-it-adopt-it-in-home-assistant). Back up `secrets/update.key`.
