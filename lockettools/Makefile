TARGET := iphone:clang:16.5:15.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = LocketTools
LocketTools_FILES = Tweak.m LPConfig.m LPMediaTools.m LPArchive.m
LocketTools_USE_SUBSTRATE = 0
LocketTools_CFLAGS = -fobjc-arc -Wall -Wno-unused-function
LocketTools_FRAMEWORKS = Foundation UIKit AVFoundation StoreKit QuartzCore CoreGraphics CoreMotion LocalAuthentication UserNotifications MediaPlayer Photos PhotosUI CoreMedia UniformTypeIdentifiers
LocketTools_LIBRARIES = z

include $(THEOS_MAKE_PATH)/tweak.mk
