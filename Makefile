.PHONY: build run production test release-check release-preflight release
build:
	bash scripts/package.sh dev

run: build
	open ".build/DewSpace Dev.app"

production:
	bash scripts/package.sh production

test:
	swift test
	python3 -B -m unittest discover -s scripts

release-check: test
	bash scripts/release.sh check

release-preflight:
	swift package resolve
	bash scripts/release.sh preflight

release: test
	bash scripts/release.sh release
