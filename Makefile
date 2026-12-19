TARGET := iphone:clang:latest:12.0
ARCHS = arm64

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AODWake
AODWake_FILES = Tweak.x \
	AODWakeManager.m \
	AWPrefs.m \
	AWTheme.m \
	AWImageUtil.m \
	AWWallpaperStore.m \
	AWWeather.m \
	AWLockContentView.m \
	AWLockScreenPresenter.m \
	AWGalleryViewController.m \
	AWEditorSheetView.m \
	AWPhotoPickerController.m
AODWake_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable
AODWake_FRAMEWORKS = UIKit Foundation CoreFoundation QuartzCore CoreGraphics CoreImage ImageIO

include $(THEOS_MAKE_PATH)/tweak.mk
