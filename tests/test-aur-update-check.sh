#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/aur-update-check.sh
# Mock the external commands; no network or package operations.
pacman() { [[ "$installed" != missing ]] || return 1; printf 'yay %s\n' "$installed"; }
curl() { [[ "$remote" != offline ]] || return 22; printf '%s\n' "$remote"; }
vercmp() { [[ "$1" == "$installed" && "$2" == "$expected_remote" ]] || return 1; printf '%s\n' "$compare"; }
check() {
    local rc=0
    aur_needs_update yay || rc=$?
    [[ "$rc" == "$1" ]] || { echo "FAIL: expected $1, got $rc"; exit 1; }
}
installed=missing; remote=offline
check 0
installed=12.5.0-1; expected_remote=12.5.0-1; compare=0
remote='{"results":[{"Name":"yay","Version":"12.5.0-1"}]}'
check 1
installed=12.4.0-1; compare=-1
check 0
installed=12.6.0-1; compare=1
check 1
installed=1:12.0.0-2; expected_remote=1:12.0.0-3; compare=-1
remote='{"results":[{"Name":"yay","Version":"1:12.0.0-3"}]}'
check 0
remote=offline
check 2
remote='{"results":[]}'
check 2
remote='{"results":[{"Name":"another-package","Version":"1.0-1"}]}'
check 2
remote='not json'
check 2
echo '=== 9 AUR UPDATE CHECKS PASSED (mocked network and version comparison) ==='
