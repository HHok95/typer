#!/bin/bash
# Runs before xcodebuild, including on the test runner, which does not have the repository.
# Keep this script inside ci_scripts. Archive, build, and build-for-testing do nothing here.
set -euo pipefail

action="${CI_XCODEBUILD_ACTION:-}"
echo "ci_pre_xcodebuild: CI_XCODEBUILD_ACTION=${action:-unset}"

case "$action" in
  test-without-building)
    # The workflow picks the simulator (PR Tests: iPhone 17 Pro, iOS 27.3).
    # A paired hardware keyboard hides the software keyboard, so key taps miss.
    defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool NO
    echo "ci_pre_xcodebuild: hardware keyboard disconnected"
    ;;
  *)
    echo "ci_pre_xcodebuild: no simulator setup for this action"
    ;;
esac
