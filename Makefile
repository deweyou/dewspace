APP = .build/DewSpace.app

.PHONY: build run test
build:
	swift build
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	xcrun actool AppIcon.icon Assets.xcassets --app-icon AppIcon \
		--platform macosx --minimum-deployment-target 26.0 \
		--compile $(APP)/Contents/Resources --output-format human-readable-text \
		--output-partial-info-plist .build/AppIcon.plist
	cp .build/debug/DewSpace $(APP)/Contents/MacOS/
	cp -R Resources/*.lproj $(APP)/Contents/Resources/
	cp Info.plist $(APP)/Contents/
	/usr/libexec/PlistBuddy -c "Merge .build/AppIcon.plist" $(APP)/Contents/Info.plist
	codesign --force --sign - $(APP)

run: build
	open $(APP)

test:
	swift test
