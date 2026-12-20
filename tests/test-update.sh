#!/usr/bin/env bash
# Exercise orchestration only; no real package manager, Git or installer calls.
set -euo pipefail
cd "$(dirname "$0")/.."
(( EUID != 0 )) || { echo 'Run updater tests as a non-root user.' >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/repo" "$tmp/bin" "$tmp/home/.local/state/aether"
cp update.sh "$tmp/repo/"
mkdir -p "$tmp/repo/scripts"
cp scripts/lock.sh scripts/platform.sh "$tmp/repo/scripts/"
export HOME="$tmp/home" PATH="$tmp/bin:$PATH" AETHER_TEST_LOG="$tmp/actions"
cat > "$tmp/bin/git" <<'STUB'
#!/usr/bin/env bash
case "${3:-}" in
    branch) echo "${AETHER_TEST_BRANCH:-main}"; exit 0 ;;
    rev-parse) echo abc; exit 0 ;;
    status) printf '%s' "${AETHER_TEST_DIRTY:-}"; exit 0 ;;
esac
printf 'git %s\n' "${*:3}" >> "$AETHER_TEST_LOG"
exit "${AETHER_TEST_GIT_RC:-0}"
STUB
cat > "$tmp/bin/sudo" <<'STUB'
#!/usr/bin/env bash
printf 'sudo %s\n' "$*" >> "$AETHER_TEST_LOG"
STUB
cat > "$tmp/repo/bootstrap.sh" <<'STUB'
#!/usr/bin/env bash
printf 'bootstrap %s\n' "$*" >> "$AETHER_TEST_LOG"
exit "${AETHER_TEST_BOOTSTRAP_RC:-0}"
STUB
cat > "$tmp/repo/apps.sh" <<'STUB'
#!/usr/bin/env bash
printf 'apps %s\n' "$*" >> "$AETHER_TEST_LOG"
exit "${AETHER_TEST_APPS_RC:-0}"
STUB
chmod +x "$tmp/bin/"*
profile="$HOME/.local/state/aether/profile"
printf 'profile=vm\nlocale=en_GB.UTF-8\nkeyboard=hu\n' > "$profile"
sync='git pull --ff-only origin main'
desktop='bootstrap --vm --locale en_GB.UTF-8 --keyboard hu --apply'
apps='apps --apply --refresh-aur'
check() {
    local expected=$1 rc=$2 actual=0
    shift 2
    : > "$AETHER_TEST_LOG"
    bash "$tmp/repo/update.sh" "$@" > "$tmp/output" 2>&1 || actual=$?
    [[ "$actual" == "$rc" && $(cat "$AETHER_TEST_LOG") == "$expected" ]] || {
        printf 'FAIL %s: exit %s (expected %s)\n' "$*" "$actual" "$rc"
        cat "$tmp/output" "$AETHER_TEST_LOG"
        exit 1
    }
    printf 'PASS updater %s\n' "${*:-default}"
}
check "$sync"$'\n'"$desktop"$'\n'"$apps" 0
check "$sync"$'\n'"$desktop"$'\n'"$apps" 0 --all
check "$sync"$'\n'"$desktop" 0 --desktop
check "$sync"$'\n'"$apps" 0 --apps
check 'sudo pacman -Syu' 0 --system
check '' 0 --help
check '' 2 --unknown
check '' 2 --all --system
export AETHER_TEST_GIT_RC=7
check "$sync" 7
unset AETHER_TEST_GIT_RC
export AETHER_TEST_BOOTSTRAP_RC=8
check "$sync"$'\n'"$desktop" 8
unset AETHER_TEST_BOOTSTRAP_RC
export AETHER_TEST_APPS_RC=3
check "$sync"$'\n'"$desktop"$'\n'"$apps" 3
unset AETHER_TEST_APPS_RC
export AETHER_TEST_APPS_RC=9
check "$sync"$'\n'"$desktop"$'\n'"$apps" 9
unset AETHER_TEST_APPS_RC
printf 'profile=bare-metal\nlocale=hu_HU.UTF-8\nkeyboard=us\n' > "$profile"
check "$sync"$'\n''bootstrap --bare-metal --locale hu_HU.UTF-8 --keyboard us --apply'$'\n'"$apps" 0
printf 'profile=vm\nlocale=invalid\nkeyboard=us\n' > "$profile"
check '' 1
rm "$profile"
check '' 1
printf 'profile=vm\nlocale=en_GB.UTF-8\nkeyboard=hu\n' > "$profile"
AETHER_TEST_DIRTY=' M README.md' check '' 1
AETHER_TEST_BRANCH=feature check '' 1
# NixOS: the system layer replaces pacman and apps.sh; the repository sync and bootstrap are unchanged.
printf 'ID=nixos\n' > "$tmp/os-release-nixos"
cat > "$tmp/repo/scripts/nixos.sh" <<'STUB'
#!/usr/bin/env bash
printf 'nixos %s\n' "$*" >> "$AETHER_TEST_LOG"
exit "${AETHER_TEST_NIXOS_RC:-0}"
STUB
export AETHER_OS_RELEASE="$tmp/os-release-nixos"
printf 'profile=vm\nlocale=en_GB.UTF-8\nkeyboard=hu\n' > "$profile"
check "$sync"$'\n'"$desktop" 0
check "$sync"$'\n'"$desktop" 0 --all
check "$sync"$'\n'"$desktop" 0 --desktop
check "$sync"$'\n''nixos switch' 0 --apps
check 'nixos upgrade' 0 --system
check '' 2 --all --system
export AETHER_TEST_BOOTSTRAP_RC=8
check "$sync"$'\n'"$desktop" 8
unset AETHER_TEST_BOOTSTRAP_RC
unset AETHER_OS_RELEASE
echo '=== UPDATER TESTS PASSED (mocked) ==='
