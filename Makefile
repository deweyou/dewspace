APP = .build/DewSpace.app

.PHONY: build run test
build:
	swift build
	mkdir -p $(APP)/Contents/MacOS
	cp .build/debug/DewSpace $(APP)/Contents/MacOS/
	cp Info.plist $(APP)/Contents/
	codesign --force --sign - $(APP)

run: build
	open $(APP)

test:
	swift test
