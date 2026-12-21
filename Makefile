.PHONY: build test

# builds, installs /Applications/Grove.app and symlinks `grove` onto PATH
build:
	./Scripts/build-app.sh

test:
	./Scripts/test.sh
