#!/bin/bash
# Xcode Cloud runs this after clone, on the machine that has the repository.
# A Test action builds on that machine (build-for-testing) and runs on another
# (test-without-building). post_clone does not run on the test runner.
# sh ios/build.sh with no argument builds the engine only. It does not archive.
set -euo pipefail

action="${CI_XCODEBUILD_ACTION:-}"
echo "ci_post_clone: CI_XCODEBUILD_ACTION=${action:-unset}"
if [ "$action" = "test-without-building" ]; then
    echo "ci_post_clone: the test runner has no repository checkout. Skipping the engine build."
    exit 0
fi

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
python3 ios/stamp-test-plan.py
