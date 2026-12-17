# Shared build settings for the tweak and its preferences bundle.
#
# Theos chooses the jailbreak layout from THEOS_PACKAGE_SCHEME:
#
#   make package                                -> rootful  (iphoneos-arm,   files in /Library,     iOS 14+)
#   make package THEOS_PACKAGE_SCHEME=rootless  -> rootless (iphoneos-arm64, files in /var/jb,     iOS 15+)
#
# The GitHub Actions workflow (.github/workflows/build.yml) builds both for you.

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
    # Rootless jailbreaks: Dopamine, palera1n (rootless), etc.
    ARCHS = arm64 arm64e
    TARGET = iphone:clang:latest:15.0
else
    # Rootful jailbreaks: checkra1n, unc0ver, Taurine, etc.
    # arm64e for iOS 14+ needs a modern Xcode toolchain, which the macOS GitHub runner provides.
    ARCHS = arm64 arm64e
    TARGET = iphone:clang:latest:14.0
endif
