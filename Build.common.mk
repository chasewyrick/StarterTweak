# Shared build settings for the tweak and its preferences bundle.
#
# Theos chooses the jailbreak layout from THEOS_PACKAGE_SCHEME:
#
#   make package                                -> rootful  (iphoneos-arm,   files in /Library,     iOS 14+)
#   make package THEOS_PACKAGE_SCHEME=rootless  -> rootless (iphoneos-arm64, files in /var/jb,     iOS 15+)
#
# The GitHub Actions workflow (.github/workflows/build.yml) builds both for you.
#
# NOTE: The SDK version in TARGET is pinned to 16.5 on purpose. "latest" would make Theos pick
# Xcode's own newest SDK, which does not ship private frameworks such as Preferences.framework,
# so the Settings bundle would fail to link ("ld: framework 'Preferences' not found").
# The patched iPhoneOS16.5.sdk from https://github.com/theos/sdks includes them.
# If you change the SDK version here, install the same one in the workflow (install-sdk iPhoneOS16.5).

ifeq ($(THEOS_PACKAGE_SCHEME),rootless)
    # Rootless jailbreaks: Dopamine, palera1n (rootless), etc.
    ARCHS = arm64 arm64e
    TARGET = iphone:clang:16.5:15.0
else
    # Rootful jailbreaks: checkra1n, unc0ver, Taurine, etc.
    # arm64e for iOS 14+ needs a modern Xcode toolchain, which the macOS GitHub runner provides.
    ARCHS = arm64 arm64e
    TARGET = iphone:clang:16.5:14.0
endif
