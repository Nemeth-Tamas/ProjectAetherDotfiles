#!/usr/bin/env bash
# Normalize only Aether's supported locales; preserve all other locale entries.
set -euo pipefail
awk '
BEGIN { wanted["en_US.UTF-8"]=1; wanted["en_GB.UTF-8"]=1; wanted["hu_HU.UTF-8"]=1 }
{
    candidate=$0
    sub(/^[[:space:]#]+/, "", candidate)
    sub(/^LANG=/, "", candidate)
    sub(/[[:space:]]+$/, "", candidate)
    split(candidate, fields, /[[:space:]]+/)
    if (fields[1] in wanted && (candidate == fields[1] || candidate == fields[1] " UTF-8")) next
    print
}
END {
    print "en_US.UTF-8 UTF-8"
    print "en_GB.UTF-8 UTF-8"
    print "hu_HU.UTF-8 UTF-8"
}' "$1"
