# Guided installation for the Echo Plus 2nd gen 2018 (lidar), run by scripts/setup.sh (bash, from the repository root,
# with device.conf loaded and the helpers of scripts/lib/setup.sh).  The same steps, written out: README.md next to this
# file.  Untested: worked out from the firmware and tried under qemu only, never run on an Echo Plus 2 (docs/re-lidar.md).
UNTESTED=1

# cupcake's steps (unlock by hand as the XDA/GitHub thread says, stock firmware into both A/B slots, root, the install
# from the running OS), with a different way in: the Echo Plus 2 has no data port, so the unlock is either the wired
# BootROM procedure or, on a unit that already has the half-root, the wire-free one.  Both are third-party work, done by
# hand; this setup names them, waits and checks, as cupcake's does.  An install needs an Echo that boots a changed system
# image and a root shell on Fire OS: the unlock gives both (Kaeru skips the image and dm-verity checks).

XDA=https://github.com/TRusselo/echo-plus-2-fastboot-twrp
XDA_ROOT=https://github.com/Tripton/echo-plus-2-root
FTVDB=https://ftvdb.com/echo/firmware/com.amazon.lidar.android.os/fb42d275bba5455fb20c92fb8daaf6c6-13323244164-fire-os-6-5-7-5-ns6575-8338-2026-10-14/
NDK=toolchain/android-ndk-r21e
NDK_URL=https://dl.google.com/android/repository/android-ndk-r21e-linux-x86_64.zip

STEPS="
tools|Tools on this PC
files|Downloads
udev|USB access for the unlock
unlock|Unlock, boot TWRP
flash|Stock firmware into both slots
root|Root
build|Build
network|Lock down, join Wi-Fi
install|Install
"
ROOTED_SKIP="udev unlock flash root"        # done on an Echo that is rooted already (scripts/setup.sh asks)
NOTES=(
    "Getting into this Echo is the hardest part of any model here: no data port, so it is wires on test pads and the BootROM, or the wire-free path on a unit that already has the half-root. All of it is third-party, done by hand."
    "Keep the Echo off Wi-Fi until the install puts it there: an update can close the hole the unlock uses, and it also writes tee1 and the preloader, where the unlock lives."
    "Updates: git pull, then scripts/ota-push.sh <echo-ip>."
    "The speaker's gain, the microphones for a phone call and whether it can place a call at all are not set on this model: measure them on an Echo first ($DDIR/README.md)."
)

slot() { ashell bcbtool get_active | tr -d " \n"; }

step_tools() {
    command -v curl > /dev/null || need_tools curl || return 1
    build_mode || return 1
    if [ "$BUILD_MODE" = prebuilt ]; then need_tools adb python3 curl sha256sum || return 1; return 0; fi
    need_tools adb python3 make cc unzip debugfs curl sha256sum bc xz || return 1
    space_ahead 3000
}

step_files() {
    local need=()
    rooted_already && { [ "$BUILD_MODE" = prebuilt ] || [ -d $FW/rootfs/system/lib ]; } ||
        need+=($FW/$FIRMWARE_FILE $FIRMWARE_SHA256 "Fire OS $FIRMWARE_ID: $FTVDB")
    need_files "${need[@]}" || return 1
    [ "$BUILD_MODE" = prebuilt ] && return 0
    if [ -x $NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/clang ]; then ok "Android NDK r21e"; else
        mkdir -p toolchain
        need_space $NDK_MB "The Android NDK" || return 1
        TASK_NOTE="du -h toolchain/ndk.zip | cut -f1" task "Downloading Android NDK r21e (1 GB)" curl -fsSL -o toolchain/ndk.zip $NDK_URL &&
            task "Unpacking the NDK" unzip -q -o toolchain/ndk.zip -d toolchain && rm -f toolchain/ndk.zip || return 1
    fi
    kernel_tools
}

step_udev() { udev_rules; }

step_unlock() {
    twrp_or_unlocked; case $? in 0) return 0;; 2) return 1;; esac
    [ -n "$WINDOWS" ] && { unlock_elsewhere; [ -n "$DRY" ]; return; }
    info "Two ways in, both by hand: wired BootROM (open the unit, wires on TM4/TM5/TM37), or wire-free from the half-root on a unit that already has it. The threads say which files and every command."
    warn "Write tee1 (Koboreru) last and reboot exactly once: the stock preloader loads tee1, and the wrong order bricked a unit (read the thread's \"one rule\" first)."
    unlock_thread echo-plus-2-fastboot-twrp "TWRP is running on the Echo (white ring, on adb)" \
        "Over wires: the BootROM link is slow (~0.6 MB/s); give each read and write time." || return 1
    [ -n "$DRY" ] || twrp_or_unlocked
}

step_flash() {
    local s0 s1 s2
    wait_adb recovery || return 1
    twrp_check || return 1
    task "Wiping cache and data" adb shell 'twrp wipe cache && twrp wipe data' || return 1
    task "Copying the firmware to the Echo" adb push $FW/$FIRMWARE_FILE /sdcard/update.zip || return 1
    [ -n "$DRY" ] || s0=$(slot)
    task "Flashing the first slot" adb shell twrp install /sdcard/update.zip || return 1
    [ -n "$DRY" ] || { s1=$(slot); [ "$s1" != "$s0" ] || { fail "active slot is still $s0 after the install; stop here ($DDIR/README.md, step 1)"; return 1; }; }
    task "Restarting TWRP" adb reboot recovery || return 1
    [ -n "$DRY" ] || sleep 5
    wait_adb recovery || return 1
    task "Flashing the second slot" adb shell twrp install /sdcard/update.zip || return 1
    [ -n "$DRY" ] || { s2=$(slot); [ "$s2" != "$s1" ] || { fail "the second install went into slot $s1 again"; return 1; }; }
    task "Restarting TWRP" adb reboot recovery
}

step_root() {
    info "The Echo Plus 2 takes the Echo Dot 3's boot-root.zip: its system-as-root path fits this firmware (not tried; docs/re-lidar.md)."
    root_thread $XDA "TWRP is running on the Echo" || return 1
    warn "Do not set the Echo up with the Alexa app."
}

step_build() {
    if [ "$BUILD_MODE" != prebuilt ] && [ ! -d $FW/rootfs/system/lib ]; then
        task "Unpacking the firmware" sh -c "unzip -o -q $FW/$FIRMWARE_FILE payload.bin -d $FW &&
            python3 tools/payload_dump.py $FW/payload.bin $FW/images && mkdir -p $FW/rootfs &&
            debugfs -R 'rdump / $FW/rootfs' $FW/images/system.img && [ -d $FW/rootfs/system/lib ]" || return 1
    fi
    magiskpolicy_get || return 1
    if [ "$BUILD_MODE" = prebuilt ]; then task "Downloading the release build of this commit" build_binaries || return 1
    else task "Building" build_binaries || return 1; fi
    wait_adb device || return 1
    task "Checking the Echo's firmware" sh -c 'out=$(scripts/probe.sh) && echo "$out" && ! echo "$out" | grep -q DIFFERENT' ||
        { fail "the Echo runs another firmware than $FIRMWARE_ID: redo the firmware step"; return 1; }
}

step_network() {
    wait_adb device || return 1
    task "Copying hassmic to the Echo" scripts/deploy.sh || return 1
    network_lock || return 1
    task "Switching off Alexa's apps and Amazon's setup" sh -c 'adb shell sh /data/local/hassmic/alexa-off.sh;
        [ "$(adb shell settings get global device_provisioned | tr -d "\r")" = 1 ]' || return 1
    network_wifi
}

step_install() {
    magiskpolicy_get || return 1
    install_satellite
}
