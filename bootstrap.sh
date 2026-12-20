#!/usr/bin/env bash
# M3.2: explicit apply; defaults to a non-mutating plan.
set -euo pipefail

usage() {
    cat <<'HELP'
Project Aether bootstrap (M3.2)
Usage: bash bootstrap.sh [options]
  --vm                  KDE Plasma profile (default: Hyprland)
  --bare-metal          Hyprland profile
  --locale LOCALE       en_US.UTF-8, en_GB.UTF-8 or hu_HU.UTF-8
  --keyboard LAYOUT     hu, us, gb or de
  --shell SHELL         Hyprland desktop shell: sidebar (default) or waybar; both are installed
  --non-interactive     Use defaults for unspecified settings
  --dry-run             Print plan without prompting or changing the system
  --apply               Install selected profile and configure the current user
  --help                Show this help
Defaults: English (US), hu keyboard on bare metal, us on VM, sidebar shell on bare metal.
Change the shell later with: aetherctl shell sidebar|waybar|toggle
Without --apply, no packages or configuration are changed.
HELP
}
die() { printf 'Error: %s\n' "$*" >&2; exit 2; }
profile=
locale=
keyboard=
shell=${AETHER_SHELL:-}
noninteractive=0
apply=0
dryrun=0
while (( $# )); do
    case "$1" in
        --vm|--bare-metal)
            if [[ "$1" == --vm ]]; then requested=vm; else requested=bare-metal; fi
            [[ -z "$profile" || "$profile" == "$requested" ]] || die 'Conflicting target profiles'
            profile=$requested
            shift ;;
        --locale|--keyboard)
            (( $# >= 2 )) && [[ "$2" != --* && -n "$2" ]] || die "Missing value for $1"
            if [[ "$1" == --locale ]]; then locale=$2; else keyboard=$2; fi
            shift 2 ;;
        --shell)
            (( $# >= 2 )) && [[ "$2" != --* && -n "$2" ]] || die "Missing value for $1"
            shell=$2
            shift 2 ;;
        --dry-run) dryrun=1; noninteractive=1; shift ;;
        --non-interactive) noninteractive=1; shift ;;
        --apply) apply=1; shift ;;
        --help|-h) usage; exit 0 ;;
        *) die "Unknown option: $1" ;;
    esac
done

if (( apply && dryrun )); then die 'Cannot combine --apply and --dry-run'; fi

detected=unknown
if command -v systemd-detect-virt >/dev/null 2>&1; then
    if systemd-detect-virt --vm --quiet; then detected=vm; else detected=none; fi
fi
if [[ -z "$profile" ]]; then
    if [[ "$detected" == vm ]]; then profile=vm; else profile=bare-metal; fi
    if [[ -t 0 && -t 1 && "$noninteractive" == 0 ]]; then
        printf 'Target [bare-metal/vm] (%s): ' "$profile"
        read -r answer
        if [[ -n "$answer" ]]; then profile=$answer; fi
    fi
fi
case "$profile" in
    vm) desktop=KDE; default_keyboard=us ;;
    bare-metal) desktop=Hyprland; default_keyboard=hu ;;
    *) die "Invalid target profile: $profile" ;;
esac
if [[ -z "$locale" ]]; then
    locale=en_US.UTF-8
    if [[ -t 0 && -t 1 && "$noninteractive" == 0 ]]; then
        printf 'Locale [en_US.UTF-8/en_GB.UTF-8/hu_HU.UTF-8] (%s): ' "$locale"
        read -r answer
        if [[ -n "$answer" ]]; then locale=$answer; fi
    fi
fi
case "$locale" in
    en_US.UTF-8|en_GB.UTF-8|hu_HU.UTF-8) ;;
    *) die "Unsupported locale: $locale" ;;
esac
if [[ -z "$keyboard" ]]; then
    keyboard=$default_keyboard
    if [[ -t 0 && -t 1 && "$noninteractive" == 0 ]]; then
        printf 'Keyboard [hu/us/gb/de] (%s): ' "$keyboard"
        read -r answer
        if [[ -n "$answer" ]]; then keyboard=$answer; fi
    fi
fi
case "$keyboard" in
    hu|us|gb|de) ;;
    *) die "Unsupported keyboard: $keyboard" ;;
esac
if [[ "$profile" == bare-metal ]]; then
    if [[ -z "$shell" ]]; then
        shell=sidebar
        if [[ -t 0 && -t 1 && "$noninteractive" == 0 ]]; then
            printf 'Desktop shell [sidebar/waybar] (%s): ' "$shell"
            read -r answer
            if [[ -n "$answer" ]]; then shell=$answer; fi
        fi
    fi
    case "$shell" in
        sidebar|waybar) ;;
        *) die "Unsupported shell: $shell" ;;
    esac
elif [[ -n "$shell" ]]; then
    die '--shell applies to the Hyprland (bare-metal) profile only'
fi
if [[ "$detected" == vm && "$profile" == bare-metal ]]; then
    printf 'Warning: Hyprland explicitly selected on a detected VM.\n' >&2
fi
printf '=== PROJECT AETHER / M3.2 ===\n'
printf 'profile=%s\ndesktop=%s\nlocale=%s\nkeyboard=%s\n' "$profile" "$desktop" "$locale" "$keyboard"
if [[ "$profile" == bare-metal ]]; then printf 'shell=%s\n' "$shell"; fi
printf 'theme=Tokyo Night\n'
if (( apply )); then
    printf 'mode=apply\n'
    if [[ "$profile" == bare-metal ]]; then export AETHER_SHELL=$shell; else unset AETHER_SHELL; fi
    exec bash "$(dirname "${BASH_SOURCE[0]}")/scripts/install.sh" "$profile" "$locale" "$keyboard"
fi
printf 'mode=plan-only\nNo changes made.\n'
