# Project Aether

A reproducible Arch Linux engineering workstation with a Tokyo Night visual identity.

## Install on an existing Arch base

Run as your intended desktop user with sudo access. Back up your data first. The installer uses a full pacman upgrade, installs desktop packages, writes backed-up user configuration and enables SDDM. It never partitions disks or reboots. Existing SSH and Wi-Fi authentication settings are preserved.

```sh
bash bootstrap.sh --bare-metal --locale en_US.UTF-8 --keyboard hu --dry-run
bash bootstrap.sh --bare-metal --locale en_US.UTF-8 --keyboard hu --apply
# VM profile (experimental; KDE theme not yet implemented)
bash bootstrap.sh --vm --locale en_US.UTF-8 --keyboard us --apply
```

Without --apply the bootstrap only prints its plan. --non-interactive selects defaults, not automatic pacman confirmation. User config backups are placed in ~/.aether-backup.* and logs in ~/.local/state/aether. Run `bash tests/test-bootstrap.sh` for CLI checks.

Hyprland config targets the current Lua API (0.57+). Initial shortcuts: Super+Enter terminal, Super+D launcher, Super+E files, Super+B browser, Super+Q close, Super+L lock, Super+Shift+Q logout. Physical number keys select workspaces.

## Status

- CLI planning and tests implemented.
- Initial Hyprland and shared package deployment implemented; awaiting physical acceptance.
- KDE VM packages included, full theme and guest integration deferred.
- SSH provisioning, complete engineering tools, power/idle policy, recovery and advanced theme work remain pending.

Never commit credentials, private keys or Wi-Fi secrets.

## Application provisioning

`bash apps.sh --dry-run` lists the independent engineering package profile. `bash apps.sh --apply` installs the official packages, grants Wireshark capture and serial access, and offers reviewed AUR builds for 1Password, its CLI, and Antigravity IDE. Use `--no-aur` for official packages only. No DHCP/TFTP, container or other network services are automatically started. Existing installed AUR packages are skipped; updates need separate review. Vendor IDE download fallback: https://antigravity.google/download/linux .

## Laptop power and recovery

Bare-metal bootstrap installs automatic power-source policy (balanced on external power, power-saver on battery), battery-only idle suspend after 10 minutes, and battery-only idle locking after 5 minutes. Lid close suspends on battery and is ignored on external power or dock. Manual suspend remains available; desktop idle inhibitors are respected. Waybar can cycle power profiles until the next power-source transition. Btrfs root/EFI snapshots are enabled only on the matching Aether layout; see [recovery](docs/recovery.md). GTK/Qt dark theming is deployed for Hyprland; KDE is deferred.

## Updates and keyring

- `bash update.sh --system`: full official Arch update (default).
- `bash update.sh --desktop`: fast-forward main and reapply the saved profile.
- `bash update.sh --apps`: fast-forward main, install official app updates and review AUR recipes for updates. No unattended third-party builds.

Hyprland includes GNOME Keyring and libsecret. SDDM's existing PAM hooks handle unlock at password login; no PAM overrides or plaintext passwords are installed. Seahorse is available for inspection. Antigravity IDE can explicitly select `"password-store": "gnome-libsecret"` in its Runtime Arguments. Do not select basic storage. Battery entry caps backlight at 40% if higher; a manually adjusted brightness is not overwritten on AC reconnect. Qt palettes are explicitly Tokyo Night; GTK uses a matching dark base and Papirus-Dark icons. Runtime testing remains required.
