TARGET := iphone:clang:latest:12.0
ARCHS = arm64

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AODWake
AODWake_FILES = Tweak.x AODWakeManager.m
AODWake_CFLAGS = -fobjc-arc
AODWake_FRAMEWORKS = UIKit CoreFoundation QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
