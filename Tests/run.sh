#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
TEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/litemon-tests.XXXXXX")
trap 'rm -rf "$TEST_TMP"' EXIT
swiftc -module-cache-path "$TEST_TMP/ModuleCache" \
    Sources/SystemBatteryHistory.swift Tests/SystemBatteryHistoryTests.swift -o "$TEST_TMP/SystemBatteryHistoryTests"
"$TEST_TMP/SystemBatteryHistoryTests" "$@"
