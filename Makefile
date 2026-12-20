TARGET := iphone:clang:latest:12.0
ARCHS = arm64

INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AODWake
AODWake_FILES = Tweak.x \
	AWDockStyle.x \
	AWStatusBar.x \
	AWIcons.x \
	AWPrefs.m \
	AWTheme.m \
	AWImageUtil.m \
	AWWallpaperStore.m \
	AWWeather.m \
	AWLockContentView.m \
	AWLockScreenPresenter.m \
	AWGalleryViewController.m \
	AWEditorSheetView.m \
	AWSettingsSheetView.m \
	AWPhotoPickerController.m
AODWake_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable -Wno-unused-but-set-variable
AODWake_FRAMEWORKS = UIKit Foundation CoreFoundation QuartzCore CoreGraphics CoreImage ImageIO

include $(THEOS_MAKE_PATH)/tweak.mk

TWEAK_NAME = AODWakeStoreFix
AODWakeStoreFix_FILES = AWStoreFix.x
AODWakeStoreFix_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable
AODWakeStoreFix_FRAMEWORKS = UIKit Foundation CoreFoundation

include $(THEOS_MAKE_PATH)/tweak.mk

TWEAK_NAME = AODWakeWeChatPad
AODWakeWeChatPad_FILES = AWWeChatPad.x AWPrefs.m
AODWakeWeChatPad_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable
AODWakeWeChatPad_FRAMEWORKS = UIKit Foundation CoreFoundation

include $(THEOS_MAKE_PATH)/tweak.mk

TWEAK_NAME = AODWakeAppBoost
AODWakeAppBoost_FILES = AODWakeAppBoost.x AWPrefs.m
AODWakeAppBoost_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable
AODWakeAppBoost_FRAMEWORKS = UIKit Foundation CoreFoundation QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk

TWEAK_NAME = AODWakePrefsInject
AODWakePrefsInject_FILES = AODWakePrefsInject.x
AODWakePrefsInject_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable
AODWakePrefsInject_FRAMEWORKS = UIKit Foundation

include $(THEOS_MAKE_PATH)/tweak.mk

BUNDLE_NAME = AODWakePrefs
AODWakePrefs_FILES = AODWakePrefs.m
AODWakePrefs_CFLAGS = -fobjc-arc -Wno-error -Wno-deprecated-declarations -Wno-unused-function -Wno-unused-variable
AODWakePrefs_FRAMEWORKS = UIKit Foundation
AODWakePrefs_INSTALL_PATH = /Library/PreferenceBundles
AODWakePrefs_RESOURCE_DIRS = AODWakePrefs
AODWakePrefs_LDFLAGS = -undefined dynamic_lookup

include $(THEOS_MAKE_PATH)/bundle.mk