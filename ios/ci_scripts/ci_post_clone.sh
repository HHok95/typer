#!/bin/bash
# Xcode Cloud runs this after clone, before it archives or tests ios/KhmerSwift.xcodeproj.
# Builds the Rust engine into build/ios and regenerates the Xcode project from project.yml.
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export HOMEBREW_NO_AUTO_UPDATE=1
cd "$CI_PRIMARY_REPOSITORY_PATH"

if ! command -v cargo >/dev/null 2>&1; then
    curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs | sh -s -- -y --default-toolchain stable
    # shellcheck disable=SC1091
    source "$HOME/.cargo/env"
fi

rustup target add aarch64-apple-ios aarch64-apple-ios-sim

sh ios/build.sh

# project.yml is the source. Regenerating here keeps the shared KhmerSwift scheme and Keyboard Info.plist
# in place even when the committed project is stale.
brew install xcodegen
(cd ios && xcodegen generate)
# The software keyboard has to be on screen. A paired hardware keyboard would swallow the key taps.
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool NO
python3 ios/stamp-test-plan.py
