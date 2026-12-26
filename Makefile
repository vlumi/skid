# Skid Jam — command-line build/test/lint, so you never have to open Xcode.
#
# The shared targets — generate, build, test, lint, the release lane, the App
# Store listing and screenshot sync — come from slipway (Scripts/slipway,
# configured by slipway.yml; see its README.md). This Makefile adds Skid's own:
# the build switches, running the apps, screenshot capture, and the generated
# assets. Run `make` (or `make help`) to list them all.

include Scripts/slipway/slipway.mk

# --- Build switches -----------------------------------------------------------
# Three switches reach EVERY xcodebuild this Makefile starts — slipway's
# build-ios/build-mac and the release lane included — without regenerating the
# project:
#
#   EXPERIMENTAL=1  the unfinished editor chrome, off everywhere otherwise
#                   (see docs/experimental-features.md)
#   NO_TUNING=1     strips the tuning dials, which are ON by default because
#                   TestFlight builds are RELEASE builds and tuning on a device
#                   is what they are for
#   STRICT=1        a compiler warning fails the build (what CI runs)
#
# They travel as an xcconfig named in XCODE_XCCONFIG_FILE, which xcodebuild
# reads from the environment and applies over the project's own settings —
# slipway's scripts take no extra build settings, and need none this way.
# `make test` reads the first two as SKID_EXPERIMENTAL / SKID_NO_TUNING, the
# names Package.swift looks for.
SKID_SWITCHES := $(strip \
	$(if $(EXPERIMENTAL),SKID_EXPERIMENTAL_FLAG=SKID_EXPERIMENTAL) \
	$(if $(NO_TUNING),SKID_TUNING_FLAG=) \
	$(if $(STRICT),SWIFT_TREAT_WARNINGS_AS_ERRORS=YES))
ifneq ($(SKID_SWITCHES),)
SKID_XCCONFIG := $(CURDIR)/.build-xcode/switches.xcconfig
$(shell mkdir -p $(dir $(SKID_XCCONFIG)) && \
	printf '%s\n' $(foreach s,$(SKID_SWITCHES),'$(subst =, = ,$(s))') > $(SKID_XCCONFIG))
export XCODE_XCCONFIG_FILE := $(SKID_XCCONFIG)
endif
export SKID_EXPERIMENTAL := $(if $(EXPERIMENTAL),1,0)
export SKID_NO_TUNING := $(if $(NO_TUNING),1,0)

##@ Build & test
##~ EXPERIMENTAL=1, NO_TUNING=1 and STRICT=1 apply to every build (see the Makefile)

.PHONY: icon
icon:  ## Regenerate the app icon from the game's own drawing code
	@swift run --package-path Packages/SkidCore skid-icon \
		"$(CURDIR)/Sources/Shared/Assets.xcassets/AppIcon.appiconset/icon-1024.png"

.PHONY: audio
audio:  ## Render the engine + countdown to WAV (the simulator has no audio)
	@swift run --package-path Packages/SkidCore skid-audio "$(or $(OUT),/tmp/skid-audio)"

##@ Run

.PHONY: run-mac
run-mac: build-mac  ## Build + launch the macOS app (keys: WASD = P1, arrows = P2)
	@open ".build-xcode/Build/Products/Debug/Skid Jam.app"

.PHONY: run-iphone
run-iphone: $(SLIPWAY_XCODEPROJ)  ## Build + launch on an iPhone simulator (DEVICE="SE" / "17 Pro" to pick)
	@Scripts/run-ios.sh iphone "$(DEVICE)"

.PHONY: run-ipad
run-ipad: $(SLIPWAY_XCODEPROJ)  ## Build + launch on an iPad simulator (DEVICE="Air" / "13-inch" to pick)
	@Scripts/run-ios.sh ipad "$(DEVICE)"

##@ Screenshots
##~ The shot list and how each is staged: Scripts/asc/shots.json. Then make asc-screenshots → -apply

.PHONY: shots
shots: $(SLIPWAY_XCODEPROJ)  ## Capture the store screenshots: PLATFORM=iphone|duo|ipad|mac [ONLY=<shot>] (wipes the app's data on that simulator; the Mac's is left alone)
	@Scripts/shoot.sh
