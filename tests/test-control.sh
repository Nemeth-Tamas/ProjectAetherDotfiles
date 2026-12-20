#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
mkdir -p "$HOME" "$tmp/project"
bash "$repo/aetherctl" --help | grep -q 'Aether Control'
bash "$repo/aetherctl" status | grep -q null
bash "$repo/aetherctl" diff | grep -q 'No deployment baseline'
cd "$tmp/project"
bash "$repo/aetherctl" nix init
cmp flake.nix "$repo/templates/nix/flake.nix"
if bash "$repo/aetherctl" nix init; then echo 'FAIL overwrites project' >&2; exit 1; fi
source "$repo/scripts/lock.sh"
aether_lock
if env -u AETHER_LOCK_HELD bash -c 'source "$1"; aether_lock' _ "$repo/scripts/lock.sh"; then
    echo 'FAIL concurrent lock' >&2; exit 1
fi
# aetherctl shell: argument validation and delegation to aether-shell.
mkdir -p "$HOME/.local/bin"
printf '#!/usr/bin/env bash\nprintf "aether-shell %%s\\n" "$*" > "$HOME/shell-call"\n' > "$HOME/.local/bin/aether-shell"
chmod +x "$HOME/.local/bin/aether-shell"
bash "$repo/aetherctl" shell waybar
[[ $(cat "$HOME/shell-call") == 'aether-shell set waybar' ]] || { echo 'FAIL aetherctl shell waybar' >&2; exit 1; }
bash "$repo/aetherctl" shell toggle
[[ $(cat "$HOME/shell-call") == 'aether-shell toggle' ]] || { echo 'FAIL aetherctl shell toggle' >&2; exit 1; }
bash "$repo/aetherctl" overview
[[ $(cat "$HOME/shell-call") == 'aether-shell overview' ]] || { echo 'FAIL aetherctl overview' >&2; exit 1; }
if bash "$repo/aetherctl" shell bogus >/dev/null 2>&1; then echo 'FAIL aetherctl shell bogus accepted' >&2; exit 1; fi
if bash "$repo/aetherctl" shell sidebar extra >/dev/null 2>&1; then echo 'FAIL aetherctl shell extra arg accepted' >&2; exit 1; fi
echo 'PASS CLI, Nix template non-overwrite and lock contention'
