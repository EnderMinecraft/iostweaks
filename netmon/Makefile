TARGET := iphone:clang:16.5:15.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = NetMon
NetMon_FILES = Tweak.m
NetMon_USE_SUBSTRATE = 0
NetMon_CFLAGS = -fobjc-arc
NetMon_FRAMEWORKS = Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
