.PHONY: build build-ios test test-scripts test-mac-scripts test-train-scripts lint lint-staged code-lines hooks coverage clean attribution-gaps

build:
	swift build

# Builds the libraries for the iPad simulator, as the apps use them there.
build-ios:
	xcodebuild -scheme TabletopKit-Package -destination 'generic/platform=iOS Simulator' -quiet build

test:
	swift test

lint:
	swiftlint --strict --quiet

# Lints as CI does, and fails only for the staged files. The pre-commit hook runs it.
lint-staged:
	@scripts/lint-staged.sh

# Fails when a module is over its size limit (docs/specs/package-size).
code-lines:
	ruby scripts/code-lines.rb

# Turns on the pre-commit hook in .githooks for this clone and all its worktrees.
hooks:
	git config core.hooksPath .githooks

# Runs the tests and fails when the libraries' line or region coverage is below 80%.
coverage:
	scripts/coverage.sh

clean:
	rm -rf .build coverage

# Checks the Mac App Store packaging script on a generated trial app, the iCloud entitlements script on a generated
# app, the library backup scripts on a made-up home folder, the store listing and TestFlight scripts against
# stand-ins for fastlane and xcodebuild, the UI-test runner and the simulator and device scripts against stand-ins
# for xcrun and xcodebuild, the coverage gate against stand-ins for swift and xcrun, the Android bundle scripts
# against a stand-in for gh, the package size check on made-up modules, and the release train in a made-up
# repository.
test-scripts: test-mac-scripts test-train-scripts

test-mac-scripts:
	scripts/test-package-appstore.sh
	scripts/test-lint-staged.sh
	scripts/test-stamp-sdk.sh
	scripts/test-select-xcode.sh
	scripts/test-add-icloud-entitlements.sh
	scripts/test-check-icloud-containers.sh
	scripts/test-libraries-backup.sh
	scripts/test-store-scripts.sh
	scripts/test-run-ipad-uitests.sh
	scripts/test-device-scripts.sh
	scripts/test-coverage.sh
	scripts/test-android-bundle.sh
	ruby scripts/test-ios-store-profiles.rb
	ruby scripts/test-app-store-connect-client.rb

# The release train and the scripts around it. These need nothing from macOS, but Ruby 3.2 or later; macOS has 2.6.
test-train-scripts:
	ruby scripts/test-testflight-internal.rb
	ruby scripts/test-changelog.rb
	ruby scripts/test-code-lines.rb
	ruby scripts/test-slow-steps.rb
	ruby scripts/test-train-repository.rb
	ruby scripts/test-train-store.rb
	ruby scripts/test-train-submission.rb
	ruby scripts/test-public-beta.rb
	ruby scripts/test-release-train.rb
	ruby scripts/test-train-expiry.rb
	ruby scripts/test-train-release.rb
	ruby scripts/test-train-kit-pin.rb

# Writes docs/source-attribution-gaps.md, the attribution facts still to fill in by hand, from the source catalog and
# the apps' source lists in docs/source-usage.
attribution-gaps:
	swift run -q SourceAttributionTool gaps docs/source-usage docs/source-attribution-gaps.md
