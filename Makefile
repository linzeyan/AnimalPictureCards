# Animals ("動物圖卡") — iPad picture cards of land, sea and air animals for small children.
#
#   make test     unit tests on the simulator
#   make test-ui  UI flow on the simulator; screenshots land in build/ui-shots/named
#   make test-stress  every feature under load; memory and CPU per phase in build/stress/
#   make run      build, install and launch on the simulator
#   make device   Release build installed on the iPad mini 4 over USB
#   make check    everything that gates a release; run before push or tag
#   make screenshots  App Store screenshots → screenshots/
#   make release  check, archive and export an .ipa for App Store Connect
#
# Animals.xcodeproj is generated from project.yml via xcodegen — not hand-edited and
# not committed. Edit project.yml, then `make generate`.

SHELL     := /bin/bash
PROJECT   := Animals.xcodeproj
SCHEME    := Animals
DERIVED   := build
BUNDLE_ID := com.zeyanlin.animalpicturecards
TEAM_ID   := NKJSLB6HBR
# The smallest iPad simulator: if the header fits its 744pt portrait width, it fits
# the iPad mini 4's 768pt.
SIMULATOR ?= iPad mini (A17 Pro)
SIM_OS    ?= 27.0
DESTINATION := platform=iOS Simulator,name=$(SIMULATOR),OS=$(SIM_OS)
UI_RESULT := $(DERIVED)/ui.xcresult
UI_SHOTS  := $(DERIVED)/ui-shots
# App Store takes one set of 13-inch iPad screenshots and scales it for the others.
STORE_SIM    ?= iPad Pro 13-inch (M5)
STORE_RESULT := $(DERIVED)/store.xcresult
STORE_SHOTS  := $(DERIVED)/store-shots
SCREENSHOTS  := screenshots
ARCHIVE   := $(DERIVED)/$(SCHEME).xcarchive
EXPORT    := $(DERIVED)/export

.DEFAULT_GOAL := help
.PHONY: help setup generate icons stylize-icons media media-review icon build test test-ui test-stress screenshots run device check release archive ipa open clean

help: ## Show this help
	@grep -E '^[a-zA-Z0-9_-]+:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

setup: ## Install tools (xcodegen via mise)
	mise use -g xcodegen

generate: ## Regenerate Animals.xcodeproj from project.yml
	xcodegen generate --quiet

icons: ## Fetch the grid icons (Noto Emoji, OFL) listed in animals.json
	uv run tools/fetch_icons.py

stylize-icons: ## Redraw the photo-based grid icons with the local image model (slow; run make media first, make icons after)
	uv run tools/stylize_icons.py

media: ## Fetch photos and sounds pinned in tools/media_sources.json (needs ffmpeg)
	uv run tools/media.py fetch

media-review: ## Write build/media-review.html to look at every photo and hear every sound
	uv run tools/media.py review
	open build/media-review.html

icon: ## Render the app icon from Noto Emoji (needs rsvg-convert)
	uv run tools/make_icon.py

build: generate ## Compile the app for the simulator
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) \
		-destination 'generic/platform=iOS Simulator' \
		-derivedDataPath $(DERIVED) build

test: generate ## Run the unit tests on the simulator
	xcodebuild test -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED) \
		-destination '$(DESTINATION)' -only-testing:AnimalsTests

test-ui: generate ## Run the UI flow and export its screenshots to build/ui-shots
	rm -rf $(UI_RESULT) $(UI_SHOTS)
	@# Screenshots are exported even when a step fails: they show where it went wrong.
	xcodebuild test -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED) \
		-destination '$(DESTINATION)' -only-testing:AnimalsUITests \
		-skip-testing:AnimalsUITests/StoreScreenshots -skip-testing:AnimalsUITests/StressUITests \
		-resultBundlePath $(UI_RESULT); status=$$?; \
	xcrun xcresulttool export attachments --path $(UI_RESULT) --output-path $(UI_SHOTS); \
	python3 -I tools/name_shots.py $(UI_SHOTS); \
	exit $$status

test-stress: ## Stress every feature on the simulator; memory and CPU per phase → build/stress/<time>/summary.txt
	python3 -I docs/scripts/stress.py

# The status bar shows at run time despite UIStatusBarHidden, so it is pinned to
# Apple's 9:41 and a full battery. ASC refuses screenshots with an alpha channel.
screenshots: generate ## App Store screenshots (13-inch iPad, 2752x2064 landscape) → screenshots/
	rm -rf $(STORE_RESULT) $(STORE_SHOTS) $(SCREENSHOTS)
	xcrun simctl boot '$(STORE_SIM)' 2>/dev/null || true
	xcrun simctl bootstatus '$(STORE_SIM)' -b >/dev/null
	xcrun simctl status_bar '$(STORE_SIM)' override --time 9:41 --dataNetwork wifi --wifiBars 3 \
		--batteryState charged --batteryLevel 100
	xcodebuild test -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED) \
		-destination 'platform=iOS Simulator,name=$(STORE_SIM),OS=$(SIM_OS)' \
		-only-testing:AnimalsUITests/StoreScreenshots -resultBundlePath $(STORE_RESULT)
	xcrun xcresulttool export attachments --path $(STORE_RESULT) --output-path $(STORE_SHOTS)
	python3 -I tools/name_shots.py $(STORE_SHOTS)
	mkdir -p $(SCREENSHOTS)
	for f in $(STORE_SHOTS)/named/store-*.png; do \
		out=$(SCREENSHOTS)/$$(basename "$$f" | sed 's/^store-//'); \
		magick "$$f" -alpha off "$$out"; \
		size=$$(magick identify -format '%wx%h' "$$out"); \
		[[ $$size == 2752x2064 ]] || { echo "$$out is $$size, want 2752x2064"; exit 1; }; \
	done
	@ls $(SCREENSHOTS)

run: build ## Install and launch on the simulator
	xcrun simctl boot '$(SIMULATOR)' 2>/dev/null || true
	open -a Simulator
	xcrun simctl install booted $(DERIVED)/Build/Products/Debug-iphonesimulator/$(SCHEME).app
	xcrun simctl launch booted $(BUNDLE_ID)

# Same route as Coloring: Xcode 27 doesn't list iOS 15 devices and `devicectl` needs
# iOS 17, so the mini 4 is installed through libimobiledevice
# (`brew install ideviceinstaller`). The UDID is explicit so a plugged-in iPhone isn't
# picked instead. Release: it's what a child uses.
IPAD_UDID ?= 000b0f27b97f1a516b007cba6237f6a2c925a39b
device: generate ## Build Release and install on the iPad mini 4 (iOS 15)
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release -derivedDataPath $(DERIVED) \
		-destination 'generic/platform=iOS' -allowProvisioningUpdates build
	ideviceinstaller -u $(IPAD_UDID) install $(DERIVED)/Build/Products/Release-iphoneos/$(SCHEME).app

check: test ## Everything that gates a release

release: check archive ipa ## Check, archive and export an uploadable .ipa

archive: generate ## Archive a signed Release build (auto signing)
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
		-destination 'generic/platform=iOS' -archivePath $(ARCHIVE) \
		-allowProvisioningUpdates archive

ipa: ## Export an uploadable .ipa from the archive (run `make archive` first)
	@# The system rsync first: a Homebrew rsync in PATH breaks the IPA packaging step
	@# with "Copy failed" (extended-attributes incompatibility).
	PATH="/usr/bin:/bin:/usr/sbin:/sbin:$$PATH" xcodebuild -exportArchive \
		-archivePath $(ARCHIVE) -exportOptionsPlist exportOptions.plist \
		-exportPath $(EXPORT) -allowProvisioningUpdates
	@echo "IPA → $(EXPORT)/$(SCHEME).ipa  (upload via Transporter)"

open: generate ## Open the project in Xcode
	open $(PROJECT)

clean: ## Remove build output
	rm -rf $(DERIVED)
