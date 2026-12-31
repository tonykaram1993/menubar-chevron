APP = Menu Bar Chevron.app
APPDIR ?= $(HOME)/Applications
BIN = menubar-chevron
ID = io.github.tonykaram1993.menubar-chevron

.PHONY: build icon test install quit uninstall clean

# The signature names only the app's ID, so macOS keeps the access to the two files after an update.
build:
	swift build -c release
	rm -rf ".build/$(APP)"
	mkdir -p ".build/$(APP)/Contents/MacOS" ".build/$(APP)/Contents/Resources"
	cp Info.plist ".build/$(APP)/Contents/"
	cp Icon/AppIcon.icns ".build/$(APP)/Contents/Resources/"
	cp "$$(swift build -c release --show-bin-path)/$(BIN)" ".build/$(APP)/Contents/MacOS/"
	codesign --force --sign - -r='designated => identifier "$(ID)"' ".build/$(APP)"

# Remakes the icon file after a change to its drawing.
icon:
	rm -rf .build/AppIcon.iconset
	swift Icon/make-icon.swift Icon/AppIcon.svg .build/AppIcon.iconset
	iconutil --convert icns --output Icon/AppIcon.icns .build/AppIcon.iconset

test:
	swift test

# Quitting puts back the icons the app turned off, so wait for it before replacing the app.
quit:
	-pkill -x $(BIN) && while pgrep -x $(BIN) >/dev/null; do sleep 0.2; done

install: build quit
	mkdir -p "$(APPDIR)"
	rm -rf "$(APPDIR)/$(APP)"
	cp -R ".build/$(APP)" "$(APPDIR)/"
	open "$(APPDIR)/$(APP)"

uninstall: quit
	rm -rf "$(APPDIR)/$(APP)"

clean:
	rm -rf .build
