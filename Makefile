# Use the SDK of the selected Xcode. Without this, xcrun can pick the SDK of
# the Command Line Tools, which may not match the compiler.
export SDKROOT := $(shell xcrun --sdk macosx --show-sdk-path)
export PATH := $(shell dirname "$$(xcrun --find swift)"):$(PATH)

SOURCES := Package.swift Sources Tests
BUNDLE_ID := io.github.endalk200.soffit

.PHONY: help build test lint format check install

help: ## List the commands
	@awk -F ':.*## ' '/^[a-z]+:.*## / { printf "make %-8s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

build: ## Build build/Soffit.app
	scripts/bundle.sh

test: ## Run the tests
	swift test

lint: ## Check the formatting and style without changing files
	swift format lint --strict --parallel --recursive $(SOURCES)

format: ## Format the code in place
	swift format --in-place --parallel --recursive $(SOURCES)

check: lint test build ## Run every check: lint, test, and build

install: build ## Build Soffit, copy it to /Applications, and open it
	osascript -e 'if application id "$(BUNDLE_ID)" is running then quit application id "$(BUNDLE_ID)"' || true
	@for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -xq Soffit || break; sleep 0.5; done
	rsync --archive --delete build/Soffit.app/ /Applications/Soffit.app/
	open /Applications/Soffit.app
