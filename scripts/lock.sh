#!/usr/bin/env bash
# Source after CLI/root checks. Inherited descriptor serializes nested installers.
aether_lock() {
    local state="$HOME/.local/state/aether"
    mkdir -p "$state" && chmod 700 "$state"
    if [[ ${AETHER_LOCK_HELD:-} == 1 && -e /proc/$$/fd/9 ]]; then return; fi
    exec 9>"$state/deploy.lock"
    flock -n 9 || { echo 'Another Aether operation is running.' >&2; exit 1; }
    export AETHER_LOCK_HELD=1
}
