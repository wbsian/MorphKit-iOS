TARGET := iphone:clang:latest:15.0
ARCHS = arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = MorphKitPrefs

MorphKitPrefs_FILES = MKRootListController.m MKStatusController.m MKAppListController.m MKAppDetailController.m MKManualConfigController.m MKTemplateListController.m MKAppData.m ../src/MKConfig.m
MorphKitPrefs_FRAMEWORKS = UIKit Foundation
MorphKitPrefs_PRIVATE_FRAMEWORKS = Preferences
MorphKitPrefs_INSTALL_PATH = /Library/PreferenceBundles
MorphKitPrefs_CFLAGS = -fobjc-arc -Wno-deprecated-declarations -I../src

include $(THEOS_MAKE_PATH)/bundle.mk
