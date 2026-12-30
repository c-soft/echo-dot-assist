# Echo Plus 2nd gen 2018 (`lidar`): what the firmware says

Worked out from the firmware, 2026-12-30. **Nothing has run on an Echo Plus 2**: every fact here is from the OTA or
from the binaries under `qemu-arm`, and the port is a draft. The Echo Plus 2 is `cupcake`'s software twin
(docs/re-cupcake.md) on `donut`'s SoC (docs/re-platform.md): where a value has no reason of its own it is cupcake's.

Firmware: `update-kindle-lidar-NS6575_user_8338_0013323244164.bin` (446900471 bytes, sha256
`45e987b21beda1f599019b99d5fbc3f8a7bc922e30d1d7bdaec8a84cdc7c2dd6`), Fire OS 6.5.7.5 (NS6575/8338, built 2026-10-14;
[FTVDB record](https://ftvdb.com/echo/firmware/com.amazon.lidar.android.os/fb42d275bba5455fb20c92fb8daaf6c6-13323244164-fire-os-6-5-7-5-ns6575-8338-2026-10-14/)).
Model L9D29R, `ro.product.model=AEOLR`, `ro.product.device=lidar`, fingerprint
`Amazon/lidar/lidar:6.0/NS6575/8338N:user/amz-p,release-keys`, SDK 25, armeabi-v7a only, characteristics headless.
Other builds seen: 8149 (NS65741), 8888 (NS65751); 8888 is still `ro.product.name=lidar`, still headless Android (not
Puffin). Boot cmdline carries `veritykeyid`, `default.prop` has `ro.secure=1 ro.adb.secure=1 ro.debuggable=0`.

## Unpacking

An A/B update with `payload.bin`, unpacked exactly as donut's and cupcake's:

```sh
unzip -o firmware/lidar/update-kindle-*.bin payload.bin -d firmware/lidar/
python3 tools/payload_dump.py firmware/lidar/payload.bin firmware/lidar/images   # boot lk tee1 tee2 preloader system
mkdir -p firmware/lidar/rootfs
debugfs -R "rdump / firmware/lidar/rootfs" firmware/lidar/images/system.img      # system_root_image: / with /system
```

`boot.img`: an MTK header on a gzip'd arm64 kernel, `Linux version 4.4.22+` (Amazon's GCC 4.9 build, as donut's and
cupcake's), with **19 device trees** appended (Lidar Proto/HVT/EVT/DVT/PVT = dtb1–5; the rest Sapphire, Kyanite,
Pablo, Octave, Megalo — other boards built from the same source). The PVT tree is this hardware; Proto has only the
action button.

## Same as cupcake, byte for byte

- `lib/libpryon.so` (md5 `1d3315eac37c949f635fcc8f72616ede`), `lib/libaspclient.so`
  (`ffe6b367592a773c573eba5f90fab1a9`): identical to cupcake's. `libopus.so` (`2f7b3859e3d6834cd02f646f756f862b`) and
  `libz.so` (`33c4b2963e6c903c3eb57915ac9e249d`) are the stubbed ones cupcake links against. `wake_pryon.c`,
  `audio_android.c` and the stub lists carry over unchanged; `make DEVICE=lidar all` and `make DEVICE=lidar STUBS=1`
  give byte-identical binaries (`tools/mkstubs.sh lidar`).
- The wake word model `/system/local/models/keyword/en-US/ALEXA` is the newer layout, as cupcake's. donut's
  `pryon_test` with `wake_pryon.c`'s calls detects "Alexa" in `testdata/alexa_espeak.raw` (3.78–5.88 s). Under qemu
  the model must be copied out of the rootfs first (`-m <copy>/pryon.manifest`): qemu does not redirect `faccessat`,
  so the engine reports "insufficient permissions" on `nttfusionconfig/ntt.cfg.json` in place (the same quirk
  docs/re-checkers.md and docs/re-pryon.md note).
- `PROBE_FILES`: cupcake's list. The own-built ones (`libasp.so`, `libaudioflinger.so`,
  `audio.primary.mt8167.so`, `libwakewordserver_jni.so`, `libled_hal.so`, `ledcontroller`) are lidar's own builds;
  `devices/lidar/probe.md5` has their md5s from this firmware.

## Audio

As cupcake: no Amazon `mixer` daemon and no `libmixerAPI.so`; the front end (`libasp`, C API `asp_create_pipeline` /
`asp_process` / `add_echo_reference`) is inside the audio HAL, so hassmic uses `audio_android.c` (OpenSL ES).
`ro.hardware.audio.primary=alexa`; `audio.primary.alexa.so` and `audio.primary.mt8167.so` both ship (which the HAL
loads is not confirmed — check on an Echo). `vendor/etc/audio-algorithms/AFE.cfg`: name `Lidar`, **7 microphones** at
16 kHz, 2 speakers at 48 kHz (1 internal), 12 beams. `mixer_paths.xml` has the speaker and headphone paths but **no
`bt-sco` path** — unlike donut's and cupcake's — so phone calls (`board.sco`) are left out until the paths are read on
an Echo; `board.speaker_gain` and `call_mic` likewise.

## Board (PVT device tree)

- Keys (`gpio-keys`): volume up `0x73`, volume down `0x72`, action `0x8a` (KEY_HELP). Mute (`gpio-privacy`): `0x71`,
  state at `/sys/devices/platform/gpio-privacy/state`, chowned to `system` by `/init.project.rc`; keylayouts grab the
  keys (`grab_keys=1`), as cupcake.
- Ring: twelve LEDs on an ISSI **IS31FL3236** at i2c `0-003f` (donut's chip and address), `libled_hal.so`
  `IssiLedDevice`, frame file `/sys/bus/i2c/devices/0-003f/frame`, channel-offset 3. `board.c` leaves `ring_frame`
  unset: a live frame file is only used where `scripts/device/led-probe.sh` has measured it, which needs an Echo.
- Light sensor: an AMS **TSL2540** at `0-0039`. Stock reads `/sys/bus/i2c/devices/0-0039/als_calibrated_lux`
  (`board.light_sensor` first), with the raw-channel path (`tsl2540:…`, idme calibration, as cannoli) as a fallback.
  The kernel exports `als_calibrated_lux` (confirmed in the boot image); whether this driver also exposes the raw
  `iio:device*` channels is unchecked.
- Microphones: four TLV320AIC3101 ADCs at `0-0018..1b`; codec/speaker `ti,tlv320aic32x4` on i2c bus 2 at `0x18`,
  digital pot mcp4531 at `0x2e`; thermal tmp108/tmp112. Sound card `mediatek,mt8516-soc-lidar-card`.
- Zigbee/Thread: an EFR32 behind `zb_mux` on `/dev/ttyMT2`, split to `ttyOpenThread` and `ttyZigbee`, rfkill
  `zigbee_swclk`/`zigbee_reset`. Stock's `otservice` (otbr-agent), `zigbeeservice`, `smarthomezigbeed`, the migration
  services and `csm2puffin*` are all stopped (`device.conf` `CLOUD_SERVICES`). hassmic does not use the radio on this
  model yet (no `RADIO_*`): the Echo 4's Thread/Zigbee work (docs/re-thread.md) has not been fitted here.

## Apps and services

63 of cupcake's 64 `STOCK_APPS_OUT` are present (only `priv-app/SmartHomeBleAdapterService` is missing). Two of this
model's own go off the partition too: `priv-app/SmartHomeZigbeeAdapterService`
(`com.amazon.device.smarthome.adapters.zigbee`, persistent) and `priv-app/com.amazon.alexa.beaconbroadcaster`
(persistent) — both in `ALEXA_PACKAGES`. Kept: `priv-app/EchoAudioService` (`com.amazon.device.echoaudioservice`, the
`com.amazon.asp` user — what it does for the audio HAL is unknown, so it stays) and `FireOSDownloadProvider`.

Every service of cupcake's `CLOUD_SERVICES` is in lidar's init files; added for this model: `ahe`, `LocalAutoSvc`,
`smarthomezigbeed`, `otservice`, `connthreadsvc`, `zigbeeservice`, `zb_mig_mgr`, `zb_mux`, `csm2puffinScript`.
`csm2puffin.sh` (class `late_start`, user `puffin`) prepares a migration from CSM (Android) to Puffin and writes
`/data/csm2puffin` — one more reason never to let the Echo update. `system_server`'s memory guardrail soft limit is
80000 kB here (`MEMGUARD_SERVICES=perfrecoveryd`).

## Wi-Fi motion: not fitted

The kernel is donut's 4.4.22+ and the module layout matches (`this_module` 0x300 bytes, init `0x158`, exit `0x2d8`;
vermagic `4.4.22+ SMP preempt mod_unload aarch64`), **but** `nicRxFillRFB` is called in
`nicRxProcessDataPacket+0x6c` here, where donut's and cupcake's call it at `+0x50`. The `SW_RFB_T` offsets the module
reads were not checked against this driver. So `device.mk` carries no `KMOD`: the receive path has to be read on this
build first (src/kmod/hassmic_rcpi4m.c's assumptions).

## adbd / boot-root

`adbd` (md5 `f675618d2ed5ca303366f939bdc4c169`) has the boot-root autoroot site at offset `0x19bf4`, the same as
cupcake's and donut's; `init.fosflags.sh` md5 `f714a7f154c3f819e33e2cd116492d2c`; `veritykeyid` is present. So donut's
`boot-root.zip` **looks** applicable, as it is on cupcake — not tried.

## Getting in (third-party, not this project's)

The Echo Plus 2 has no data port. Two routes, both by hand (`devices/lidar/README.md` links them):

- **[echo-plus-2-fastboot-twrp](https://github.com/TRusselo/echo-plus-2-fastboot-twrp)** (TRusselo): wired BootROM.
  Pads `TM4` (D+), `TM5` (D−), `TM37` (GND), reachable without opening far; hold Action at power-on → `0e8d:0003`.
  Koboreru in `tee1`, Kaeru in `expdb`, the 2019 preloader (`ab0869c0…`) in `boot0`, TWRP in `swdl`. Kaeru skips the
  image and dm-verity checks, so stock Fire OS (and a changed system) still boots. **The brick rule**: the stock
  preloader loads `tee1`, Koboreru is built for the 2019 preloader, so `tee1` is written **last**, in one session,
  reboot **once** — unplugging between the `tee1` write and that reboot bricks the unit (wires-only recovery). No
  licence on the repo: link only, nothing bundled. BootROM link ~0.6 MB/s.
- **[echo-plus-2-root](https://github.com/Tripton/echo-plus-2-root)** (Tripton, Apache-2.0): a temporary BootROM root
  then a persistent app gate (CVE-2019-2215), **NS6575/8338N only**. With it, the wire-free path in the first repo's
  `WIREFREE-UPGRADE.md` writes the chain from a root shell.

davidwatters/echo-plus-2-unlock (v0.2.1, binary kit, no source) is a third; it did not work for TRusselo.

## Open, to do on an Echo

- A read-only backup over the route above, before anything is written.
- Speaker gain and the volume curve (`board_vol_dot2` stands in; `devices/README.md` "Volume curve").
- Phone calls: read `mixer_paths.xml`/the device tree for the SCO path, or leave calls out.
- Wi-Fi motion: the Wi-Fi driver's receive path on this build.
- Whether the audio HAL uses `audio.primary.alexa.so` or `.mt8167.so`, and what `EchoAudioService` is for.
- The ring live (`led-probe.sh`), the TSL2540 raw channels, Thread/Zigbee.
