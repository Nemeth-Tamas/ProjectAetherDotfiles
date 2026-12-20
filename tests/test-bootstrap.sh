#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cat > "$tmp/systemd-detect-virt" <<'STUB'
#!/usr/bin/env bash
[[ "$AETHER_TEST_VIRT" == vm ]]
STUB
chmod +x "$tmp/systemd-detect-virt"
export PATH="$tmp:$PATH"
export AETHER_TEST_VIRT=none
passed=0
check() {
    local name=$1 expected=$2 output
    shift 2
    output=$(bash bootstrap.sh "$@")
    if ! grep -Fxq -- "$expected" <<< "$output"; then
        printf 'FAIL %s: expected %s\n%s\n' "$name" "$expected" "$output" >&2
        exit 1
    fi
    printf 'PASS %s\n' "$name"
    passed=$((passed + 1))
}
reject() {
    local name=$1 rc=0
    shift
    bash bootstrap.sh "$@" >"$tmp/output" 2>&1 || rc=$?
    [[ "$rc" == 2 ]] || { printf 'FAIL %s: exit %s\n' "$name" "$rc"; exit 1; }
    printf 'PASS %s\n' "$name"
    passed=$((passed + 1))
}
bash -n bootstrap.sh
check bare-metal desktop=Hyprland --dry-run
check bare-keyboard keyboard=hu --dry-run
check default-locale locale=en_US.UTF-8 --dry-run
check vm desktop=KDE --vm --dry-run
check vm-keyboard keyboard=us --vm --dry-run
check hungarian locale=hu_HU.UTF-8 --vm --locale hu_HU.UTF-8 --dry-run
check independent-keyboard keyboard=hu --vm --keyboard hu --dry-run
check independent-locale locale=en_GB.UTF-8 --keyboard de --locale en_GB.UTF-8 --dry-run
check theme "theme=Tokyo Night" --dry-run
check plan-only mode=plan-only --dry-run
check no-changes 'No changes made.' --dry-run
check shell-default shell=sidebar --bare-metal --dry-run
check shell-waybar shell=waybar --bare-metal --shell waybar --dry-run
check shell-sidebar shell=sidebar --bare-metal --shell sidebar --dry-run
export AETHER_TEST_VIRT=vm
check vm-auto profile=vm --dry-run
check explicit-override profile=bare-metal --bare-metal --dry-run
reject bad-locale --locale xyz --dry-run
reject bad-keyboard --keyboard xyz --dry-run
reject missing-value --locale
reject missing-before-option --keyboard --vm
reject conflicting-target --vm --bare-metal
reject unknown-option --install
reject bad-shell --bare-metal --shell xyz --dry-run
reject missing-shell-value --bare-metal --shell
reject vm-shell --vm --shell waybar --dry-run
printf '=== %s CLI TESTS PASSED ===\n' "$passed"
