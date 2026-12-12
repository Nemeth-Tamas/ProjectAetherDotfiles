#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '%s\n' '#en_US.UTF-8 UTF-8' 'LANG=en_US.UTF-8' 'en_US.UTF-8 UTF-8' '#hu_HU.UTF-8 UTF-8' 'de_DE.UTF-8 UTF-8' '# unrelated' > "$tmp/in"
bash "$repo/scripts/normalize-locales.sh" "$tmp/in" > "$tmp/out"
printf '%s\n' 'de_DE.UTF-8 UTF-8' '# unrelated' 'en_US.UTF-8 UTF-8' 'en_GB.UTF-8 UTF-8' 'hu_HU.UTF-8 UTF-8' > "$tmp/expected"
cmp "$tmp/out" "$tmp/expected"
bash "$repo/scripts/normalize-locales.sh" "$tmp/out" > "$tmp/repeat"
cmp "$tmp/out" "$tmp/repeat"
echo 'Locale normalization regression checks passed.'
