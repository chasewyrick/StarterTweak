include Build.common.mk

# Respring SpringBoard automatically after installing or upgrading the package.
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = StarterTweak

StarterTweak_FILES = Tweak.x
StarterTweak_CFLAGS = -fobjc-arc
StarterTweak_FRAMEWORKS = UIKit

include $(THEOS_MAKE_PATH)/tweak.mk

# Builds the Settings pane bundle (see Preferences/Makefile).
SUBPROJECTS += Preferences
include $(THEOS_MAKE_PATH)/aggregate.mk
