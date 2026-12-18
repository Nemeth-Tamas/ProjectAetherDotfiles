#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
log="$tmp/calls"
# sudo runs the command directly; systemctl and install only record their arguments.
printf '#!/usr/bin/env bash\nexec "$@"\n' > "$tmp/bin/sudo"
printf '#!/usr/bin/env bash\necho "systemctl $*" >> "%s"\n' "$log" > "$tmp/bin/systemctl"
printf '#!/usr/bin/env bash\necho "install $*" >> "%s"\nmkdir -p "${@: -1}"\n' "$log" > "$tmp/bin/install"
printf '#!/usr/bin/env bash\n[[ "$GETENT_HAS_GROUP" == 1 ]]\n' > "$tmp/bin/getent"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" AETHER_NIX_STORE="$tmp/store" GETENT_HAS_GROUP=1

# Store missing: daemon enabled, store created with the right mode/owner/group, daemon restarted.
bash "$repo/scripts/ensure-nix.sh" >/dev/null
[[ -d "$tmp/store" ]]
grep -Fxq 'systemctl enable --now nix-daemon.service' "$log"
grep -Fxq "install -d -m 1775 -o root -g nixbld $tmp/store" "$log"
grep -Fxq 'systemctl restart nix-daemon.service' "$log"
echo 'PASS missing store is created and daemon restarted'

# Store present: nothing is created or restarted.
: > "$log"
bash "$repo/scripts/ensure-nix.sh" >/dev/null
grep -Fxq 'systemctl enable --now nix-daemon.service' "$log"
if grep -q '^install ' "$log"; then echo 'FAIL store recreated' >&2; exit 1; fi
if grep -q 'restart' "$log"; then echo 'FAIL daemon restarted' >&2; exit 1; fi
echo 'PASS existing store is left alone'

# Missing nixbld group: fail loudly without creating anything.
rm -rf "$tmp/store"; : > "$log"
if GETENT_HAS_GROUP=0 bash "$repo/scripts/ensure-nix.sh" 2>"$tmp/err"; then echo 'FAIL missing group accepted' >&2; exit 1; fi
grep -q 'nixbld is missing' "$tmp/err"
[[ ! -e "$tmp/store" ]]
echo 'PASS missing nixbld group is rejected'
