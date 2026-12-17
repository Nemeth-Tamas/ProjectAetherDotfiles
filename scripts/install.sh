#!/usr/bin/env bash
set -euo pipefail
[[ $# == 3 ]] || { echo 'Invoke through bootstrap.sh --apply'; exit 2; }
case "$1" in bare-metal|vm) ;; *) exit 2;; esac
case "$2" in en_US.UTF-8|en_GB.UTF-8|hu_HU.UTF-8) ;; *) exit 2;; esac
case "$3" in hu|us|gb|de) ;; *) exit 2;; esac
(( EUID != 0 )) || { echo 'Run as intended desktop user.'; exit 1; }
source /etc/os-release
[[ "$ID" == arch ]] || { echo 'Arch Linux required.'; exit 1; }
repo=$(cd "$(dirname "$0")/.." && pwd)
source "$repo/scripts/lock.sh"
aether_lock
exec python3 "$repo/scripts/deployment.py" run "$@"
