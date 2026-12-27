TARGET := iphone:clang:latest:15.0
ARCHS := arm64
INSTALL_TARGET_PROCESSES := Locket

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LocketCKFix
LocketCKFix_FILES = Tweak.m
LocketCKFix_USE_SUBSTRATE = 0
LocketCKFix_CFLAGS = -fobjc-arc
LocketCKFix_FRAMEWORKS = CloudKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk
