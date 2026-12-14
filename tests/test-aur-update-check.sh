#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/aur-update-check.sh
# Mock the external commands; no network or package operations.
pacman() { [[ "$fixture_installed" != missing ]] || return 1; printf 'yay %s\n' "$fixture_installed"; }
curl() { [[ "$fixture_remote" != offline ]] || return 22; printf '%s\n' "$fixture_remote"; }
vercmp() { [[ "$1" == "$fixture_installed" && "$2" == "$fixture_expected_remote" ]] || return 1; printf '%s\n' "$fixture_compare"; }
check() {
    local rc=0
    aur_needs_update yay || rc=$?
    [[ "$rc" == "$1" ]] || { echo "FAIL: expected $1, got $rc"; exit 1; }
}
fixture_installed=missing; fixture_remote=offline
check 0
fixture_installed=12.5.0-1; fixture_expected_remote=12.5.0-1; fixture_compare=0
fixture_remote='{"results":[{"Name":"yay","Version":"12.5.0-1"}]}'
check 1
fixture_installed=12.4.0-1; fixture_compare=-1
check 0
fixture_installed=12.6.0-1; fixture_compare=1
check 1
fixture_installed=1:12.0.0-2; fixture_expected_remote=1:12.0.0-3; fixture_compare=-1
fixture_remote='{"results":[{"Name":"yay","Version":"1:12.0.0-3"}]}'
check 0
fixture_remote=offline
check 2
fixture_remote='{"results":[]}'
check 2
fixture_remote='{"results":[{"Name":"another-package","Version":"1.0-1"}]}'
check 2
fixture_remote='not json'
check 2
echo '=== 9 AUR UPDATE CHECKS PASSED (mocked network and version comparison) ==='
