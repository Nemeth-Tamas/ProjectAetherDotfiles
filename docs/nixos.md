# Project Aether on NixOS

NixOS is a second backend for the same workstation. The frontend is shared with Arch and is not forked: `config/` (Hyprland Lua, Waybar, Rofi, Kitty, zshrc, KDE palette, SDDM theme, Qt/GTK settings), the unit files in `system/`, the scripts in `config/aether/` and the manifests in `packages/` are consumed as they are. Only the backend differs: packages, services, locale and the login theme are declared by a NixOS module instead of pacman and systemctl.

| Profile | Desktop | Notes |
| --- | --- | --- |
| `--bare-metal` | Hyprland | Power policy, adaptive charging, GNOME Keyring |
| `--vm` | KDE Plasma 6 | KWallet, no battery services |

## How it is split

| Layer | Arch | NixOS |
| --- | --- | --- |
| System: packages, services, locale, keyboard, greeter, power units | `pacman`, `localectl`, `systemctl` in `install-engine.sh` | `nixosModules.default` (`nix/`), applied by `nixos-rebuild switch` |
| User: `~/.config`, `~/.local`, wallpaper, KDE appearance | `install-engine.sh` | the same `install-engine.sh`, with the system steps skipped |
| Journal, drift detection, rollback | `deployment.py` | the same `deployment.py` (user files only) |

`bootstrap.sh`, `update.sh`, `apps.sh` and `aetherctl` keep their command lines. On NixOS they detect the OS from `/etc/os-release` and delegate the system layer to `scripts/nixos.sh`.

## First installation

1. Install NixOS (minimal or graphical ISO) with a normal user, preferably choosing **no desktop environment** so nothing competes with SDDM, Hyprland or Plasma. Boot into it.
2. Get Git and the repository:

```bash
nix-shell -p git
mkdir -p ~/projects && cd ~/projects
git clone -b main https://github.com/Nemeth-Tamas/ProjectAetherDotfiles.git
cd ProjectAetherDotfiles
```

3. Review the plan, then apply (as your desktop user, not root):

```bash
bash bootstrap.sh --vm --locale en_US.UTF-8 --keyboard us --dry-run
bash bootstrap.sh --vm --locale en_US.UTF-8 --keyboard us --apply
# bare metal:
bash bootstrap.sh --bare-metal --locale en_US.UTF-8 --keyboard hu --apply
```

4. Reboot.

`--apply` on NixOS does the following:

1. Creates the machine-local host flake in `~/.config/aether/nixos` (override with `AETHER_HOST_DIR`). It copies `/etc/nixos/configuration.nix` and `hardware-configuration.nix` there once; from then on that directory owns the machine configuration. `flake.nix` and `aether.nix` are generated and rewritten on every run; edit `configuration.nix` for anything of your own.
2. Locks inputs (the repository checkout as input `aether`, nixpkgs `nixos-unstable`).
3. Runs `nixos-rebuild switch --flake ~/.config/aether/nixos#<hostname> --sudo`. Evaluation runs as your user; only activation uses sudo.
4. Deploys the user configuration exactly as on Arch.

The host flake refers to your checkout (`git+file://…`), so keep the checkout where it is, as on Arch. If you move it, run `bootstrap.sh --apply` again.

## Updating

```bash
./update.sh               # pull main, update all inputs, switch, redeploy user files
./update.sh --desktop     # same as above
./update.sh --apps        # pull main, switch (applications are part of the system)
./update.sh --system      # update all inputs and switch, without pulling the repository
aetherctl nixos status    # host flake, lock and active generation
```

Rolling back a system change is a normal NixOS operation (`sudo nixos-rebuild switch --rollback` or the boot menu). `aetherctl rollback --apply` restores the user files only, as on Arch.

## Module options

```nix
aether = {
  enable = true;
  profile = "vm";            # "vm" = KDE Plasma, "bare-metal" = Hyprland
  user = "alice";            # must exist in users.users
  locale = "en_US.UTF-8";    # en_US, en_GB or hu_HU; all three are generated
  keyboard = "us";           # hu, us, gb or de
  apps.enable = true;        # packages/apps.txt and apps-aur.txt equivalents
  apps.unfree = true;        # 1Password and Antigravity only
  snapshots.enable = false;  # needs the Aether Btrfs layout
};
```

## Package mapping

`nix/package-map.json` maps every Arch name in `packages/*.txt` to a nixpkgs attribute, or states why it is skipped (for example `mesa` is `hardware.graphics`, `hyprland` is `programs.hyprland`). `tests/test-nixos-packages.sh` fails when a manifest entry has no decision, so adding a package to the Arch manifest also requires a mapping. A skip entry always says which module or mechanism replaces it.

## Compatibility shims

Some frontend files hardcode Arch paths. The module provides them through `systemd.tmpfiles` instead of editing the files:

| Path | Used by | Points to |
| --- | --- | --- |
| `/usr/share/zsh/plugins/zsh-autosuggestions`, `…/zsh-syntax-highlighting` | `config/zshrc` | the nixpkgs plugin directories |
| `/bin/bash` | `.desktop` and user unit `Exec=` lines | the system bash |
| `/usr/lib/plasma-changeicons` (VM) | `apply-kde-appearance.sh` | plasma-workspace libexec |
| `/var/lib/aether/greeter/background.png` | SDDM theme, `set-wallpaper.sh` | writable copy of your wallpaper, seeded from `config/wallpaper.svg` |

`system/*.service|timer` and `90-aether-power.conf` are read by the module and used as they are, with only the `ExecStart` path substituted.

## Differences from Arch

- No AUR. `yay` is skipped; 1Password and Antigravity come from nixpkgs (unfree, enabled by `apps.unfree`).
- Pre-pacman snapshots do not exist. `snapshots.enable` installs the daily timer only; NixOS generations are the system rollback.
- `rustup`, pip wheels and vendor binaries run through `nix-ld`.
- SSH defaults (`PermitRootLogin = no`, `MaxAuthTries = 20`) are declared, but only as defaults your `configuration.nix` can override.
- Docker is installed but not started at boot, as on Arch. The user is not added to the `docker` group.

## Trying it without installing

On any Linux machine with Nix and KVM, build a throwaway VM from the stub hosts (user `aether`, password `aether`; test only):

```bash
nixos-rebuild build-vm --flake .#aether-test-vm        # KDE Plasma profile
nixos-rebuild build-vm --flake .#aether-test-bare-metal
./result/bin/run-aether-test-vm
```

The stub hosts also run in CI as an evaluation check. The user-layer files are not part of a build-vm image; run `bootstrap.sh --apply` inside it for the full result.

## Status

Evaluated for both profiles; the module, the host flake flow and the user-layer deployment are covered by mocked tests. Not yet verified on a running system: boot into SDDM and the Aether greeter, Hyprland and Plasma sessions, Qt theming through qt5ct/qt6ct, the polkit agent unit, keyring unlock, the power and charge timers on hardware, and the compatibility shims. ## VM acceptance checklist

Run after `bootstrap.sh --vm --apply` and a reboot, from the KDE VM:

```bash
cat /etc/aether/system.json                       # module active, profile=vm
aetherctl status && aetherctl doctor              # journal and drift
systemctl --failed --no-pager                     # expect none
ls -l /usr/share/zsh/plugins /bin/bash            # compatibility shims
ls -l /run/current-system/sw/share/sddm/themes/aether
zsh -ic 'echo $ZSH_AUTOSUGGEST_STRATEGY'          # autosuggestions loaded
```

Then check visually: Aether greeter and wallpaper, Plasma with the Tokyo Night palette and top panel, Super + D command center, Kitty and Starship, `kwalletmanager`. For bare metal add: Hyprland starts without `hyprctl configerrors`, Waybar, `systemctl --user cat hyprpolkitagent.service`, `systemctl status aether-power.timer aether-charge.timer`.
