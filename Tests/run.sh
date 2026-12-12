#!/bin/zsh
set -euo pipefail
cd "${0:A:h}/.."
TEST_TMP=$(mktemp -d "${TMPDIR:-/tmp}/litemon-tests.XXXXXX")
trap 'rm -rf "$TEST_TMP"' EXIT
swiftc -module-cache-path "$TEST_TMP/ModuleCache" \
    Sources/PowerStats.swift Tests/PowerStatsTests.swift -o "$TEST_TMP/PowerStatsTests"
"$TEST_TMP/PowerStatsTests"
