# Project Aether

**A reproducible Arch Linux engineering workstation, with a cohesive Tokyo Night visual identity.**

Project Aether separates the desktop, engineering applications, and ongoing updates into independent entrypoints. The primary target is a bare-metal Hyprland laptop. A KDE Plasma VM profile is included but has not yet been comprehensively tested.

The same frontend also runs on NixOS (bare-metal Hyprland and KDE Plasma VM); see **[Project Aether on NixOS](docs/nixos.md)**. The commands below are the Arch Linux path; on NixOS the same `bootstrap.sh`, `update.sh` and `aetherctl` entrypoints delegate the system layer to a NixOS module.

## Documentation

- **[Full keyboard shortcuts and Waybar controls](docs/keyboard-shortcuts.md)**
- **[Workspace overview and sidebar shell](docs/sidebar.md)**
- [Btrfs snapshots and recovery](docs/recovery.md)
- [Router lab preparation and physical acceptance](docs/router-lab.md)
- [NixOS backend](docs/nixos.md)
- [Hyprland configuration (Lua)](config/hypr/hyprland.lua)
- [Package manifests](packages/)
- [GitHub Actions](https://github.com/Nemeth-Tamas/ProjectAetherDotfiles/actions)

## Features

| Area | Implementation |
| --- | --- |
| Bare metal | Hyprland (Lua configuration), Waybar with a Quickshell workspace overview (default), or a persistent Quickshell sidebar (both installed; you choose the default), Rofi, Hyprpaper, Hyprlock, Hypridle, SwayNC, SwayOSD |
| Virtual machines | KDE Plasma with native Aether Tokyo Night palette, shared wallpaper, Papirus-Dark icons, Noto/JetBrains Mono fonts and a floating top panel; further polish in progress |
| Appearance | Tokyo Night terminal, floating Waybar, on-demand workspace overview with weather, Rofi and Qt palettes; complementary dark GTK theme, Papirus-Dark icons, Adwaita cursors |
| Login | Shared Aether SDDM greeter, automatically staged and enabled on both profiles |
| Shell | Zsh, Starship, Kitty, history/completion autosuggestions, selectable completion menu, syntax highlighting, modern CLI utilities |
| Networking | NetworkManager, SSH, Wireshark, serial and router-lab tools |
| Development | Git, compilers, Rustup, Python, Node.js, containers, Antigravity IDE (AUR) |
| Office | LibreOffice (Fresh): documents, spreadsheets and presentations |
| Credentials | Hyprland: GNOME Keyring / Seahorse; KDE: KWallet / KWalletManager; optional 1Password and CLI |
| Laptop power | External-power stay-awake policy; automatic battery power-saver, brightness cap and idle suspend |
| Recovery | Root-only Btrfs snapshots with matching EFI archives, when the expected layout is present |

## Requirements and first installation

Start from an existing, bootable Arch Linux system with a normal user, working Internet, sudo and Git. The bootstrap does **not** partition disks, install the base OS, create users, change SSH authentication, or reboot automatically. Use a fresh system or back up your existing configuration first. Review the repository before executing scripts.

```bash
sudo pacman -Syu --needed git
mkdir -p ~/projects
cd ~/projects
git clone -b main https://github.com/Nemeth-Tamas/ProjectAetherDotfiles.git
cd ProjectAetherDotfiles
```

Run the following commands from the repository directory as your intended desktop user, **not root**.

### Bare-metal profile (English + Hungarian keyboard)

```bash
bash bootstrap.sh --bare-metal --locale en_US.UTF-8 --keyboard hu --dry-run
bash bootstrap.sh --bare-metal --locale en_US.UTF-8 --keyboard hu --apply
```

### Virtual machine profile (English + US keyboard)

```bash
bash bootstrap.sh --vm --locale en_US.UTF-8 --keyboard us --dry-run
bash bootstrap.sh --vm --locale en_US.UTF-8 --keyboard us --apply
```

### Other language/layout combinations

```bash
bash bootstrap.sh --vm --locale hu_HU.UTF-8 --keyboard us --apply
bash bootstrap.sh --bare-metal --locale en_GB.UTF-8 --keyboard gb --dry-run
bash bootstrap.sh --non-interactive --dry-run
bash bootstrap.sh
bash bootstrap.sh --help
```

Without `--apply`, bootstrap prints a plan and makes no changes. With no arguments and a terminal, it prompts for missing selections. It detects VMs automatically unless the target is specified explicitly. `--non-interactive` chooses defaults for missing values; it does not skip Pacman or sudo confirmation.

| Bootstrap option | Meaning |
| --- | --- |
| `--bare-metal` | Select Hyprland |
| `--vm` | Select KDE Plasma |
| `--locale LOCALE` | Select en_US.UTF-8, en_GB.UTF-8 or hu_HU.UTF-8 |
| `--keyboard LAYOUT` | Select hu, us, gb or de independently of locale |
| `--shell SHELL` | Hyprland only: `waybar` (default) or `sidebar`. Both are installed; this picks the one that starts at login |
| `--non-interactive` | Use defaults for missing values |
| `--dry-run` | Print plan without prompting or modifying the host |
| `--apply` | Apply selected configuration |
| `--help`, `-h` | Display usage |

Conflicting profile flags and simultaneous `--apply --dry-run` are rejected. Default locale is English (US), keyboard is HU on bare metal and US on VM. All three supported locales are generated.

The installer performs a complete Pacman upgrade, installs packages, backs up managed files, configures the current user, enables services and sets graphical.target. Existing Wi-Fi credentials and SSH authentication are preserved. User config is copied from the repository, not symlinked. Re-run the installer to apply changes.

After reviewing successful output, save your work and reboot:

```bash
sudo reboot
```

## Application installer

The independent application installer does not change the desktop configuration.

```bash
bash apps.sh --dry-run
bash apps.sh --apply
bash apps.sh --apply --no-aur
bash apps.sh --apply --refresh-aur
bash apps.sh --apply --rebuild-aur
bash apps.sh --help
```

| Application option | Meaning |
| --- | --- |
| `--dry-run` (or no arguments) | List packages without installing |
| `--apply` | Install official packages and offer reviewed AUR builds |
| `--no-aur` | Skip all AUR packages |
| `--refresh-aur` | Check installed versions against AUR metadata; review and build only missing or newer packages |
| `--rebuild-aur` | Explicitly review and rebuild all managed AUR packages (e.g. after a library ABI change) |
| `--help`, `-h` | Display usage |

See [official packages](packages/apps.txt) and [AUR packages](packages/apps-aur.txt) for the actual lists. The AUR recipes are displayed for manual approval. No unattended AUR builds. An already-installed AUR package is skipped unless refresh is requested. Refresh uses the official AUR RPC metadata and Arch's `vercmp` before cloning; equal or newer installed versions are skipped without a build or approval prompt. An unavailable or malformed metadata response is reported as an error, not treated as an instruction to rebuild. Some recipes may require additional review of patches, source URLs, signing keys or dependencies. Recipe clones have a 90-second timeout and display progress. Source downloads/builds begin only after approval and can take longer. Declining a recipe skips it and continues with subsequent packages; an intentional partial result exits 3, while a genuine error exits 1. The installer reports failures and can be re-run.

The application installer also provisions [yay](https://github.com/Jguer/yay) from the AUR using the reviewed source-build workflow. It is available on both profiles after `./update.sh` (or `./apps.sh --apply`). Use `yay -S package-name` for additional packages and `yay -Syu` for interactive official/AUR upgrades. The Aether updater continues to use its existing reviewed installer; it does not switch to yay automatically. Run yay as your normal user, not root.

Antigravity fallback: [official Linux download](https://antigravity.google/download/linux). The AUR package is community-maintained. 1Password's signing fingerprint is checked before importing its desktop package signing key.

Wireshark capture and serial group membership are granted by the application installer. Log out and back in (including SSH sessions) before using new groups. Do not run Wireshark as root. No DHCP/TFTP or container services are automatically started.

```bash
id
wireshark --version
dumpcap -D
adb version
op --version
docker --version
```

Docker can be started explicitly when needed:

```bash
sudo systemctl start docker
sudo docker info
sudo systemctl stop docker
```

## Update and maintenance commands

For everyday updates, run this from the repository directory:

```bash
./update.sh
```

If you are upgrading from the older updater, run `git pull --ff-only origin main` once first.

| Command | Behavior |
| --- | --- |
| `./update.sh` or `./update.sh --all` | Pull main, upgrade official packages, redeploy the saved desktop profile, then update engineering apps and review AUR packages |
| `./update.sh --system` | Full official Arch upgrade via sudo pacman -Syu |
| `./update.sh --desktop` | Fast-forward main, read saved profile and reapply bootstrap (includes full Pacman upgrade) |
| `./update.sh --apps` | Fast-forward main, install official app updates and review AUR updates |
| `./update.sh --desktop --shell waybar` | Same, and switch the default desktop shell (`waybar` or `sidebar`; with `--all` or `--desktop` on Hyprland only; otherwise the saved choice is kept) |
| `./update.sh --help` | Show available commands |

The default full update preserves the saved profile, locale and keyboard. It runs the existing desktop and application installers in order, so both retain their full Pacman upgrade steps, backups and normal confirmation behavior. Already-current managed AUR packages are skipped without cloning, rebuilding or prompting. Only missing or newer versions require review. Declining a required build, failed metadata checks or failed installations prevent a complete-success message. Use `bash apps.sh --apply --rebuild-aur` for an explicit rebuild if a library ABI change breaks a package. The updater stops on errors. Desktop deployment journals and restores tracked configuration files on failure; package transactions and completed application stages are not automatically rolled back.

Review upstream changes before deployment; never use partial Arch upgrades. If Git has conflicting local changes, resolve them before proceeding. After kernel upgrades, reboot at a convenient time. Desktop startup configuration and service changes may require logout/login or reboot. No automatic reboot is performed.

## Aether Control and Nix development environments

After a desktop deployment, `aetherctl` is installed in ~/.local/bin (it points to the repository checkout; keep that checkout). Open a fresh Zsh terminal to pick up the managed PATH, or run `export PATH="$HOME/.local/bin:$PATH"` in the current terminal. You can also use `./aetherctl` directly from the repository even before the first deployment.

```bash
aetherctl status
aetherctl doctor
aetherctl diff
aetherctl history
aetherctl update --plan
aetherctl update --apply
aetherctl rollback --apply
aetherctl snapshot list
aetherctl snapshot create
aetherctl charge status
aetherctl lab status
aetherctl shell status        # saved default and what is running
aetherctl shell waybar        # Waybar + workspace overview (default)
aetherctl shell sidebar       # persistent Quickshell sidebar instead of Waybar
aetherctl shell toggle
aetherctl overview            # workspace overview (also Super + O)
```

Updates require a clean main branch matching origin/main after fast-forward. Managed-file drift blocks desktop deployment before Pacman; review `aetherctl diff` and use `aetherctl update --apply --overwrite-drift` only if you intend to replace those changes. KDE runtime preferences and generated wallpaper are excluded from drift blocking.

Deployment journals record revision, result, packages, configuration checksums and private before/after copies under ~/.local/state/aether/deployments. A failure during installation attempts to restore tracked user and system configuration files and reload systemd unit definitions. It does **not** undo packages, service enablement, account changes, live session effects or disk changes. Manual `rollback --apply` restores the latest deployment's user files only and refuses if there are intervening edits. It can remove the installed command itself; use the repository copy thereafter. An interrupted journal blocks subsequent installs until investigated. Preserve journal directories for recovery; they contain private data. Do not delete the checkout, journals or backups blindly. On a new machine the first install has no previous deployment baseline.

### Project-specific Nix shells

Nix is installed alongside Arch, not instead of Pacman. It does not manage desktop or system packages. Both profiles install the official Arch `nix` package, enable `nix-daemon.service` (creating `/nix/store` if the package did not, which it currently does not), and deploy a per-user `~/.config/nix/nix.conf` that enables `nix-command` and `flakes`. No group membership is needed (the Arch package has no `nix-users` group) and no third-party install script or automatic direnv execution is used.

```bash
aetherctl nix status
cd ~/projects/my-project
aetherctl nix init
git add flake.nix
nix flake lock
git add flake.lock
aetherctl nix develop
```

The example targets x86_64-linux, includes Python, Node.js and C/C++ tooling, and never overwrites an existing flake. Customize packages per project; commit the generated lock file to pin nixpkgs. Flakes only see files tracked by Git. Review flakes from other projects before entering their shells.

Machines provisioned before Nix was part of the default install can run `./update.sh --desktop` to pick it up, or use `aetherctl nix setup --apply` to install only Nix (it does not deploy the flakes config, so pass `--extra-experimental-features "nix-command flakes"` to `nix` until the desktop deployment has run). Daemon startup on the Aether VM has been verified; physical-machine installation and flake evaluation are pending acceptance.

## Desktop, shortcuts and wallpaper

See the [complete keyboard shortcuts and Waybar reference](docs/keyboard-shortcuts.md), including the [KDE VM mappings](docs/keyboard-shortcuts.md#kde-plasma-vm-shortcuts).

The bare-metal profile deploys Hyprland Lua configuration (targeting 0.57+). It does not use a legacy hyprland.conf. Hyprland's random splash text and built-in logo are disabled; animations are unchanged.

### Wallpaper

**Tokyo Night photo:** [Download the original wallpaper suggestion from Unsplash (2560 px)](https://images.unsplash.com/photo-1660477703315-516fe0575770?w=2560&q=95).

Both desktop profiles automatically download and cache this photo during bootstrap and desktop updates. Existing custom PNG or JPEG wallpaper selections take priority. If the photo is unavailable, the bundled SVG is used until a later update can download it. KDE applies its native Aether color scheme and wallpaper in an active graphical session or at the next Plasma login; Hyprland uses its managed Hyprpaper configuration. No third-party photo is bundled.

On KDE, bootstrap and desktop updates also configure a single existing panel as a 36-pixel floating top panel spanning the screen. Existing widgets and multi-panel layouts are preserved; no panels are created or removed. Plasma may temporarily unfloat the panel when a window is maximized. The native KDE lock screen uses the shared Aether wallpaper; authentication and automatic locking policies are unchanged.

This is the original suggested photo. The installer downloads it when no custom or cached wallpaper is available.

Download it locally (or choose your own image), then apply it to the Hyprland profile:

```bash
bash scripts/set-wallpaper.sh ~/Pictures/Wallpapers/tokyo-rain.jpg
```

The script saves a local PNG, persists your selection across bootstrap runs and updates the staged SDDM background when present. Log out and back in to reload it. Third-party photos are intentionally not bundled.

### Aether Command Center

Super + D opens the launcher in both profiles (the Arch icon also opens it in Hyprland). Click a tab or press Tab / Shift + Tab to switch between Apps, Windows, Files, SSH and Run. Calculator opens separately. Search for the mode by its shortcut name from Apps if preferred. Search Apps for Find Files, Git Projects, Serial Console, Web Search, Quick Links, System Tools, Emoji Picker and Clipboard History. On KDE, Rofi exposes Apps, Files, SSH and Run; Switch Windows opens native Overview instead of Rofi's compositor-specific window mode, and clipboard history is handled by native Klipper. The calculator, emoji and clipboard tools use official Arch packages. On Hyprland, Super + V opens the history as a popup at the pointer and pastes the chosen entry. Ordinary clipboard text and images are persisted locally (not encrypted); marked-sensitive entries are skipped. Use Clear Clipboard History to clear it. See [Command Center shortcuts](docs/keyboard-shortcuts.md#aether-command-center).

Hyprland clipboard watcher status and manual start/stop (from the graphical session):

```bash
systemctl --user status aether-clipboard.service
systemctl --user import-environment WAYLAND_DISPLAY
systemctl --user start aether-clipboard.service
systemctl --user stop aether-clipboard.service
```

### Rofi power actions

Press Super + D and search for Shut down or Restart. Each opens a themed confirmation menu, with Cancel selected by default. The script uses systemd's normal authorization and inhibitors, and never forces shutdown. The managed entries are installed in the user's applications directory. The script can also be opened from a graphical terminal:

```bash
bash ~/.local/bin/aether-power-menu shutdown
bash ~/.local/bin/aether-power-menu reboot
```

### Login screen

Both desktop profiles stage and enable the same Aether SDDM theme during bootstrap and desktop updates. The current session is not restarted; the theme takes effect at the next SDDM start. The shared wallpaper is copied to the greeter directory so it is readable before login. From Kitty on the graphical desktop, preview it:

```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/aether
```

Close the preview when finished. Verify session selector, fields and controls. Test-mode does not validate real authentication or power actions. To stage or enable the theme manually:

```bash
bash scripts/install-greeter.sh --stage
bash scripts/install-greeter.sh --enable
```

Log out and log back in after enabling. To remove the Aether theme override if needed, use SSH or a TTY:

```bash
bash scripts/install-greeter.sh --disable
```

Then reboot, or restart SDDM only after saving all graphical work. Restarting SDDM terminates graphical sessions. None of the greeter scripts restart SDDM automatically. The next desktop bootstrap or update will re-enable the managed theme.

### Desktop diagnostics

Run inside Hyprland (not a plain SSH shell):

```bash
hyprctl configerrors
hyprctl binds
hyprctl reload
rofi -no-config -show drun
```

## Keyring and Antigravity

GNOME Keyring, libsecret and Seahorse are installed by the Hyprland profile. SDDM's existing PAM setup is expected to unlock the login keyring on password login; Aether does not overwrite PAM configuration. Check from the installed system:

```bash
grep pam_gnome_keyring /etc/pam.d/sddm
```

Check from a graphical terminal:

```bash
busctl --user status org.freedesktop.secrets
gnome-keyring-daemon --start --components=secrets
seahorse
```

If Antigravity cannot detect the keyring, fully quit the application and set its Runtime Arguments (`Preferences: Configure Runtime Arguments`) to include:

```json
{
  "password-store": "gnome-libsecret"
}
```

Merge that property into any existing JSON rather than discarding other settings. Restart the IDE. If the keyring is still locked or missing, inspect it using Seahorse. Never use the plaintext basic password-store fallback.

### KDE credentials

The KDE manifest installs KWallet PAM integration, KWalletManager and libsecret. The native ksecretd provider was observed on the development VM. Initial wallet creation, automatic unlock and Antigravity credential persistence are still pending acceptance. Aether does not change PAM, generate wallet passwords, remove existing GNOME Keyring installations or use plaintext storage. Complete the wallet wizard when convenient; use a password-protected wallet if testing PAM unlock.

## VM guest integration

The KDE VM uses the Arch kernel's built-in Hyper-V support where available. No host configuration, extra guest daemon or laptop lid/power policy is installed by the VM profile. Optional guest file-copy/KVP integration and enhanced-session support are outside the current tested scope.

## Laptop power policy

| Behavior | External power recognized by UPower | Battery |
| --- | --- | --- |
| Default power profile | balanced | power-saver |
| Automatic brightness cap on transition | Restore previous value if unchanged | 40% if previously higher |
| Idle lock | None | 5 minutes |
| Idle display off | None | 5 minutes 30 seconds |
| Idle suspend | None | 10 minutes |
| Lid close | Ignore | Suspend |
| Manual suspend | Available | Available |

The system checks the power source approximately every 15 seconds. USB-C power is handled as external power if detected by the firmware/UPower. Docked lid close is ignored. Desktop idle inhibitors are respected by Hypridle; the policy is not a blanket prohibition on manual suspend or emergency battery shutdown. Power and display behavior still need physical testing, particularly unplugging while already idle and suspend/resume.

```bash
powerprofilesctl list
powerprofilesctl get
powerprofilesctl set power-saver
powerprofilesctl set balanced
# Only if listed as available:
powerprofilesctl set performance
brightnessctl
busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery
systemctl status aether-power.timer --no-pager
journalctl -u aether-power.service -b --no-pager
systemctl --user status aether-idle-suspend.service --no-pager
```

Manual profile selection persists until the next power-source transition. The manual brightness value is preserved on AC reconnect if you changed it after the automatic cap.

### Adaptive battery charging (bare metal)

Aether uses the kernel's `charge_control_end_threshold` interface when exactly one supported, present battery is detected. No firmware modifications, forced discharges, or extra power-management packages are needed. Unsupported machines are skipped; the VM profile does not provision this service.

- Adaptive (default): 80% limit. After 30 days without an observed 100% reading, the next detected external-power session opens a full-charge opportunity for up to 24 hours. An observed 100% ends it immediately; an unsuccessful attempt is retried no sooner than seven days later. The first installation starts a fresh observation interval.
- Desk: fixed 60% limit; periodic full-charge opportunities disabled.
- Travel: 100% limit for 24 hours, then restore the selected mode. Cancel early by choosing adaptive or desk.
- Changing the limit does not forcibly discharge a battery above the limit. The timer reconciles every two minutes while the machine is awake and at boot. Charging behavior while powered off depends on firmware. This is a time-based heuristic, not a learned departure predictor or a battery-health restoration procedure.

```bash
sudo aether-charge status
sudo aether-charge adaptive
sudo aether-charge desk
sudo aether-charge travel
systemctl status aether-charge.timer --no-pager
journalctl -u aether-charge.service -b --no-pager
python system/aether-charge --self-test
```

The root-only state in `/var/lib/aether-charge/policy.json` persists across updates and reboots. The installer runs the hardware-independent policy tests before installing the controller. Check actual threshold readback and charging behavior on the physical laptop; do not run a competing charge-threshold manager. For an existing bare-metal Aether install, deploy only the system power components with `bash scripts/install-system.sh` after fast-forwarding main. This also reapplies the existing laptop power policy.

To opt out, stop and disable the timer, wait for the service to finish, then restore the firmware limit (if supported):

```bash
sudo systemctl disable --now aether-charge.timer
sudo systemctl stop aether-charge.service
echo 100 | sudo tee /sys/class/power_supply/BAT0/charge_control_end_threshold
```

Adjust BAT0 to the actual battery path. The next bare-metal desktop update re-enables managed provisioning.

## Snapshots and recovery

Snapshot provisioning is enabled only on the matching Btrfs layout: root subvolume @, /.snapshots mounted from @snapshots and a FAT EFI partition mounted at /boot. Both desktop profiles use the same guarded snapshot installer. It is not enabled on arbitrary filesystems. VM snapshots are separate from host Hyper-V checkpoints; neither replaces off-device backups.

| Type | Retention |
| --- | --- |
| Daily | 7 |
| Before Pacman transactions | 5 |
| Manual | Until manually removed |

```bash
sudo aether-snapshot manual
sudo ls -lh /.snapshots
systemctl list-timers aether-snapshot.timer
journalctl -u aether-snapshot.service --no-pager
sudo btrfs filesystem usage /
```

A snapshot contains a read-only root subvolume and matching EFI archive. Home, logs, cache and swap are excluded. Snapshot failure does not abort Pacman. Snapshots are not a substitute for off-device backups. Use the [recovery guide](docs/recovery.md) before attempting restoration from a live USB. Automatic rollback, bootable snapshot menu entries and physical restore testing are not implemented.

## SSH and machine-specific settings

Aether preserves existing SSH and network settings; the bootstrap does not currently enforce the displayed 20-attempt SSH preference on fresh installations. For an existing SSH server, inspect the effective settings:

```bash
sudo sshd -T | grep -E '^(maxauthtries|passwordauthentication|permitrootlogin) '
sudo systemctl status sshd --no-pager
ip -br addr
nmcli device status
```

The intended trusted-LAN configuration is password SSH, MaxAuthTries 20, and no root login. Use strong unique passwords and restrict access to trusted networks; do not expose password SSH to the Internet. Host-specific settings and secrets belong outside this public repository.

## Physical acceptance and lab preparation

```bash
bash scripts/check-workstation.sh
bash tests/test-power-menu.sh
```

The report reads power state, snapshot metadata and EFI archive integrity, plus interface and tool inventory. It does not change networking, sleep, or shut down. The power menu test mocks both Rofi and systemctl; it never performs real power actions. See the [physical test and router lab guide](docs/router-lab.md).

## Tests and troubleshooting

```bash
bash tests/test-bootstrap.sh
bash tests/test-shell.sh
node tests/test-shell-logic.js
python3 tests/test-shell-qml.py
bash -n bootstrap.sh
bash -n apps.sh
bash -n update.sh
bash -n scripts/install.sh
python3 -m json.tool config/waybar/config.jsonc >/dev/null
systemctl --failed
journalctl -b -p err --no-pager
```

CI runs shell syntax checks, Waybar JSON parsing, the bootstrap CLI regression tests and the mocked desktop-shell tests. These do not replace graphical runtime, power, VM or recovery testing.

| Location | Purpose |
| --- | --- |
| ~/.local/state/aether/profile | Saved profile, locale and keyboard |
| ~/.local/state/aether/install-*.log | Desktop installation logs |
| ~/.local/state/aether/apps-*.log | Application installation logs |
| ~/.aether-backup.* | Previous managed configuration files |
| ~/.config/ | Deployed desktop configuration |
| ~/.config/aether/wallpaper-custom.png | User-selected wallpaper |
| /.snapshots/ | Root snapshots and EFI archives (root-only) |

Never publish logs containing private machine details or authentication secrets. Backups may contain sensitive system configuration; keep them private.

## Repository layout

```text
bootstrap.sh          Desktop profile and configuration entrypoint
apps.sh               Independent application provisioning
update.sh             Maintenance entrypoint
packages/             Shared, Hyprland, KDE, apps and AUR manifests
config/               Desktop themes, shell, keybindings and session settings
scripts/              Install engine, greeter, wallpaper and system provisioning
system/               Power policy, systemd services/timers and snapshot hook
tests/                CLI regression tests
docs/                 Keyboard shortcuts, recovery and NixOS guides
flake.nix, nix/       NixOS module, package map and test hosts
templates/            Machine-local NixOS host flake template
.github/workflows/    CI
```

## Rolling back the sidebar shell

The Quickshell workspace overview and sidebar shell were added on top of commit `7e7de92` ("NixOS VM: provide qdbus6 alias for the KDE appearance and shortcut scripts"), the last Waybar-only state. To go back to it:

```bash
git revert --no-edit 7e7de92..HEAD   # keeps history; or: git reset --hard 7e7de92 && git push --force-with-lease origin main
./update.sh --desktop
```

For a quick fix without reverting, use `aetherctl shell waybar`; see [Sidebar shell](docs/sidebar.md).

## Project status

- Physical Arch base and first Hyprland desktop: working on Aether.
- Rofi, hardware feedback and initial greeter rendering: physically verified.
- Quickshell workspace overview (Super + O, Waybar button) with an on-demand widget column, plus an optional persistent sidebar shell, selectable via bootstrap/update/aetherctl: implemented; mocked tests pass; runtime acceptance on Hyprland pending.
- Expanded Waybar, laptop power, snapshots and keyring integration: implemented; complete runtime acceptance pending.
- KDE VM profile: appearance, greeter, lock screen, shortcuts, command center and shared snapshot provisioning implemented. Window movement, credential unlock, guest enhancements, and clean-checkpoint acceptance remain open.
- Full router-lab profiles, isolated DHCP/TFTP workflows and recovery tooling: planned.
- SSH provisioning for new installations: pending.

This is a work in progress, not a fully validated distribution. Never commit credentials, private keys, Wi-Fi secrets, or private snapshot archives.
