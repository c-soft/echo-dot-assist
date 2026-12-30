/* Echo Plus 2nd gen 2018 (lidar), Fire OS 6.5.7.5 (NS6575/8338).  Every fact here is from the firmware (docs/re-lidar.md);
 * nothing has run on an Echo Plus 2 yet. */
#include "board.h"
#include <stddef.h>

const struct board board = {
    .model = "Echo Plus 2 (lidar)",
    .project = "hassmic.echo-plus-2",
    .product = "Echo Plus 2 (hassmic)",
    .default_name = "Echo Plus 2",
    .codename = "lidar",

    /* gpio-keys: volume up, volume down, action (KEY_HELP), from the PVT board's device tree; by name, as cupcake */
    .keypad = "name:gpio-keys",
    .grab_keys = 1,                                                 /* Android's framework runs: the keys are hassmic's alone */
    .privacy_state = "/sys/devices/platform/gpio-privacy/state",    /* chowned to system by /init.project.rc */
    .privacy_input = "name:gpio-privacy",
    .privacy_latch = 1,

    .bt_dev = "/dev/stpbt",                                         /* bluetooth:net_bt_stack 0660, btmtksdio.ko */
    .bt_service = NULL,                                             /* none: Android's stack (app/Bluetooth) is off the partition */
    .bt_mac = "/proc/idme/bt_mac_addr",

    .wake_id = "alexa",
    .wake_manifest = "/system/local/models/keyword/en-US/ALEXA/pryon.manifest",
    .earcon_dir = "/system/local/share/earcon/base/",
    .thermal_type = "mtktscpu",                                     /* the MT8516's driver, as donut's; the zone not seen on an Echo */
    /* TSL2540 at 0-0039 (DTB).  First the file libled_hal.so's TSL2540AmbientLightSensor reads, which the kernel's driver
     * makes; then the raw channels with idme's calibration, as on cannoli (whether this driver has those is not known) */
    .light_sensor = { "/sys/bus/i2c/devices/0-0039/als_calibrated_lux", "tsl2540:/sys/bus/i2c/devices/0-0039" },
    .volume_steps = 30,                                             /* volume_step-01..30, as the Dots' */
    /* A ring of 12 on an ISSI IS31FL3236 at 0-003f, donut's chip and address (libled_hal.so IssiLedDevice).  No ring_frame
     * until scripts/led-probe.sh has measured it: the ring goes by ledcontroller's animations */
    /* Volume curve not measured on this model yet: the Echo Dot 2's stands in (devices/README.md: how to measure) */
    .volume_curve = board_vol_dot2,
    /* Left off until looked at on an Echo: speaker_gain (the amplifier sits behind a TLV320AIC32x4), call_mic, and phone
     * calls (sco: this mixer_paths.xml has no "bt-sco" path, unlike donut's and cupcake's) */
};
