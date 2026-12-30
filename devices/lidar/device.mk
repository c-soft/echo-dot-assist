# Echo Plus 2nd gen 2018 (lidar), Fire OS 6.5.7.5: armv7 user space, Android 7.1.2 (API 25 on the device, API 24 NDK target
# as the Dots).  cupcake's software on donut's SoC: no Amazon mixer daemon, the front end (libasp) inside the audio HAL, so
# audio goes through OpenSL ES (audio_android.c; docs/re-lidar.md).  libpryon.so is byte-identical to cupcake's.
TARGET  := armv7a-linux-androideabi24
# Backends (src/hassmic/audio.h, wake.h) and the stock libraries they link against, from $(STOCK).
AUDIO   := src/hassmic/audio_android.c
WAKE    := src/hassmic/wake_pryon.c
LIBS    := libpryon.so libopus.so libz.so
# NDK system libraries the backend needs (not stock: no stubs for them)
SYSLIBS := -lOpenSLES

# No Wi-Fi motion yet (KMOD): the kernel is donut's 4.4.22+, but this gen4m driver is another build, with nicRxFillRFB
# called at nicRxProcessDataPacket+0x6c where donut's and cupcake's have it at +0x50.  Its SW_RFB_T has to be read first.
