# Project Aether

A reproducible Arch Linux engineering workstation with a cohesive Tokyo Night visual identity.

## Target profiles

- Bare metal: Hyprland (Wayland).
- Virtual machine: KDE Plasma, sharing the same theme, shell, tools and conventions where practical.

## Planned bootstrap interface

```sh
bash bootstrap.sh --locale en_US.UTF-8 --keyboard hu
bash bootstrap.sh --vm --locale en_US.UTF-8 --keyboard us
```

The bootstrap is not implemented yet. Planned requirements include independent locale and keyboard selection, interactive and unattended modes, dry runs, idempotency, configuration backups, explicit privilege escalation, package manifests, diagnostics, and automated tests.

English and Hungarian locale support is planned. SSH configuration must be explicit, with password authentication available for trusted networks and MaxAuthTries set to 20 when the SSH profile is enabled. Never store credentials, private keys, Wi-Fi secrets or machine-specific sensitive data in this repository.

## Roadmap

- [ ] Bootstrap argument parsing, profile selection and tests
- [ ] Base packages and shared shell configuration
- [ ] Hyprland profile
- [ ] KDE VM profile
- [ ] Tokyo Night theme and consistent keyboard shortcuts
- [ ] Engineering, networking and embedded development tools
- [ ] Lab network profiles and diagnostics
- [ ] Recovery and reproducibility testing
