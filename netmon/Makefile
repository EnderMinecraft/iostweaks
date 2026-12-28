TARGET := iphone:clang:16.5:15.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LocketNetLog
LocketNetLog_FILES = Tweak.m
LocketNetLog_USE_SUBSTRATE = 0
LocketNetLog_CFLAGS = -fobjc-arc
LocketNetLog_FRAMEWORKS = Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
