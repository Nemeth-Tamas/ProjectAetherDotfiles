#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/aur-build.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export AETHER_TEST_ACTIONS="$tmp/actions"
timeout() {
    printf 'timeout %s\n' "$*" >>"$AETHER_TEST_ACTIONS"
    [[ "${AETHER_TEST_FETCH_FAIL:-0}" == 0 ]] || return 124
    local dst="${@: -1}"
    mkdir -p "$dst"
    printf 'pkgname=demo\n' >"$dst/PKGBUILD"
}
git() { echo 'mocked recipe'; }
aur_confirm() { return "${AETHER_TEST_APPROVAL:-0}"; }
makepkg() {
    printf 'makepkg %s\n' "$*" >>"$AETHER_TEST_ACTIONS"
    return "${AETHER_TEST_BUILD_FAIL:-0}"
}
check() {
    local expected=$1 rc=0
    : >"$AETHER_TEST_ACTIONS"
    aur_review_and_build demo "$tmp" 1 || rc=$?
    [[ "$rc" == "$expected" ]] || { echo "FAIL: expected $expected got $rc"; exit 1; }
    grep -q '^timeout --kill-after=5s 90s' "$AETHER_TEST_ACTIONS"
}
AETHER_TEST_APPROVAL=3 check 3
! grep -q '^makepkg ' "$AETHER_TEST_ACTIONS"
AETHER_TEST_APPROVAL=1 check 1
! grep -q '^makepkg ' "$AETHER_TEST_ACTIONS"
AETHER_TEST_FETCH_FAIL=1 check 1
! grep -q '^makepkg ' "$AETHER_TEST_ACTIONS"
AETHER_TEST_BUILD_FAIL=3 check 1
grep -q '^makepkg -si$' "$AETHER_TEST_ACTIONS"
check 0
grep -q '^makepkg -si$' "$AETHER_TEST_ACTIONS"
echo 'PASS: AUR fetch timeout, intentional skip, unavailable approval, build failure and rebuild'
