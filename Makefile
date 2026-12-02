TARGET := iphone:clang:latest:15.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

LIBRARY_NAME = FileImportFix
FileImportFix_FILES = FileImportFix.m
FileImportFix_CFLAGS = -fobjc-arc
FileImportFix_FRAMEWORKS = UIKit UniformTypeIdentifiers

include $(THEOS_MAKE_PATH)/library.mk
