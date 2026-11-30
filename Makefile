.PHONY: test app install clean

test:
	swift test

app:
	./scripts/build-app.sh

install:
	./scripts/build-app.sh --install

clean:
	rm -rf .build build
