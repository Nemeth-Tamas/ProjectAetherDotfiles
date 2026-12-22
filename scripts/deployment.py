#!/usr/bin/env python3
"""Journal and restore managed desktop files, never package or disk state."""
import difflib
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import tempfile
import uuid
from datetime import datetime, timezone

HOME = Path.home()
STATE = HOME / ".local/state/aether"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
DATA = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share"))
REPO = Path(__file__).resolve().parents[1]


def is_nixos():
    release = Path(os.environ.get("AETHER_OS_RELEASE", "/etc/os-release"))
    try:
        lines = release.read_text().splitlines()
    except OSError:
        return False
    for line in lines:
        if line.startswith("ID="):
            return line[3:].strip().strip("\"'") == "nixos"
    return False


def atomic_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, temp = tempfile.mkstemp(dir=path.parent)
    try:
        with os.fdopen(fd, "w") as f:
            json.dump(value, f, indent=2)
            f.flush()
            os.fsync(f.fileno())
        os.replace(temp, path)
    finally:
        if os.path.exists(temp):
            os.unlink(temp)


def read_json(path):
    return json.loads(path.read_text())


def digest(path):
    if path.is_symlink():
        return "link:" + os.readlink(path)
    if not path.exists():
        return None
    if not path.is_file():
        raise ValueError(f"Not a regular managed file: {path}")
    return f"{stat.S_IMODE(path.stat().st_mode):o}:" + hashlib.sha256(path.read_bytes()).hexdigest()


def paths(profile):
    common = ["kitty/kitty.conf", "starship.toml", "aether/wallpaper.png",
              "aether/wallpaper-default.png", "rofi/config.rasi", "rofi/confirm.rasi", "rofi/clipboard.rasi",
              "nix/nix.conf"]
    hypr = ["hypr/hyprland.lua", "hypr/hyprlock.conf", "hypr/hyprpaper.conf",
            "hypr/hypridle.conf", "waybar/config.jsonc", "waybar/style.css",
            "systemd/user/aether-clipboard.service", "systemd/user/aether-idle-suspend.service",
            "swayosd/style.css", "gtk-3.0/settings.ini", "gtk-4.0/settings.ini",
            "qt5ct/colors/tokyo-night.conf", "qt6ct/colors/tokyo-night.conf",
            "qt5ct/qt5ct.conf", "qt6ct/qt6ct.conf"]
    kde = ["autostart/aether-appearance.desktop", "kdeglobals",
           "plasma-org.kde.plasma.desktop-appletsrc", "kscreenlockerrc",
           "kglobalshortcutsrc", "kwinrc", "kxkbrc"]
    actions = [line.split("|")[0] for line in
               (REPO / "config/desktop/command-center.txt").read_text().splitlines() if line]
    result = [CONFIG / p for p in common + (hypr if profile == "bare-metal" else kde)]
    result += [HOME / ".zshrc", STATE / "profile",
               HOME / ".local/bin/aether-power-menu", HOME / ".local/bin/aether-tools",
               HOME / ".local/bin/aetherctl"]
    result += [DATA / "applications" / f"aether-{a}.desktop" for a in
               ["shutdown", "reboot", "rofi-filebrowser", "rofi-ssh", "rofi-run", "rofi-calc",
                "rofi-window"] + [a for a in actions if profile != "vm" or not a.startswith("clipboard")]]
    if profile == "bare-metal":
        result.append(HOME / ".local/bin/aether-idle-suspend")
        result.append(HOME / ".local/bin/aether-shell")
        result += [CONFIG / "quickshell/aether" / f.name
                   for f in sorted((REPO / "config/quickshell/aether").iterdir()) if f.is_file()]
    else:
        result += [DATA / "color-schemes/AetherTokyoNight.colors",
                   HOME / ".local/bin/aether-kde-appearance",
                   HOME / ".local/bin/aether-kde-shortcuts", STATE / "kde-appearance.pending"]
    return sorted(set(result))


# Only direct Aether-managed files participate in drift detection. KDE runtime
# preferences, wallpaper and profile state may legitimately change on login.
def drift_managed(path):
    return path not in {str(p) for p in [
        STATE / "profile", STATE / "kde-appearance.pending",
        CONFIG / "aether/wallpaper.png", CONFIG / "aether/wallpaper-default.png",
        *[CONFIG / x for x in ("kdeglobals", "plasma-org.kde.plasma.desktop-appletsrc",
                               "kscreenlockerrc", "kglobalshortcutsrc", "kwinrc", "kxkbrc")]]}


def current():
    file = STATE / "deployed.json"
    return read_json(file) if file.exists() else None


def drift():
    record = current()
    if not record:
        return []
    return [p for p, expected in record["checksums"].items()
            if drift_managed(p) and digest(Path(p)) != expected]


def capture(folder, files):
    folder.mkdir(mode=0o700, parents=True)
    records = []
    for i, path in enumerate(files):
        value = digest(path)
        if value is not None:
            shutil.copy2(path, folder / str(i), follow_symlinks=False)
        records.append({"path": str(path), "backup": str(i), "before": value})
    atomic_json(folder / "files.json", records)
    return records


def restore(folder, records):
    for entry in reversed(records):
        path = Path(entry["path"])
        if entry["before"] is None:
            path.unlink(missing_ok=True)
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            with tempfile.TemporaryDirectory(dir=path.parent) as tmp:
                staged = Path(tmp) / "restore"
                shutil.copy2(folder / entry["backup"], staged, follow_symlinks=False)
                os.replace(staged, path)


SYSTEM_FILES = [
    "/etc/locale.gen", "/etc/locale.conf", "/etc/vconsole.conf",
    "/etc/X11/xorg.conf.d/00-keyboard.conf",
    "/etc/sddm.conf.d/90-aether-theme.conf",
    "/usr/share/sddm/themes/aether/Main.qml",
    "/usr/share/sddm/themes/aether/metadata.desktop",
    "/usr/share/sddm/themes/aether/background.png",
    "/usr/local/bin/aether-snapshot", "/etc/pacman.d/hooks/10-aether-snapshot.hook",
    "/etc/systemd/system/aether-snapshot.service", "/etc/systemd/system/aether-snapshot.timer",
]
POWER_FILES = [
    "/usr/local/lib/aether/aether-power", "/usr/local/bin/aether-charge",
    "/etc/systemd/system/aether-power.service", "/etc/systemd/system/aether-power.timer",
    "/etc/systemd/system/aether-charge.service", "/etc/systemd/system/aether-charge.timer",
    "/etc/systemd/logind.conf.d/90-aether-power.conf",
]


def root_backup(folder, profile):
    # The caller already has normal sudo access. Never execute backup contents.
    subprocess.run(["sudo", "-v"], check=True)
    root = folder / "system-files"
    root.mkdir(mode=0o700)
    # NixOS owns these files declaratively; there is nothing to journal or restore.
    files = [] if is_nixos() else SYSTEM_FILES + (POWER_FILES if profile == "bare-metal" else [])
    records = []
    for i, path in enumerate(files):
        present = subprocess.check_output(
            ["sudo", "bash", "-c", 'if [[ -e "$1" || -L "$1" ]]; then echo yes; else echo no; fi', "_", path],
            text=True).strip() == "yes"
        if present:
            subprocess.run(["sudo", "cp", "-a", "--", path, str(root / str(i))], check=True)
        records.append({"path": path, "backup": str(i), "present": present})
    atomic_json(root / "files.json", records)
    return records


def root_restore(folder, records):
    root = folder / "system-files"
    for r in reversed(records):
        if r["present"]:
            subprocess.run(["sudo", "cp", "-aT", "--remove-destination", "--",
                            str(root / r["backup"]), r["path"]], check=True)
        else:
            subprocess.run(["sudo", "rm", "-f", "--", r["path"]], check=True)
    subprocess.run(["sudo", "systemctl", "daemon-reload"], check=True)


def git_revision():
    return subprocess.check_output(["git", "-C", str(REPO), "rev-parse", "HEAD"], text=True).strip()


def package_inventory():
    if is_nixos():
        system = os.path.realpath("/run/current-system")
        try:
            packages = subprocess.check_output(["nix-store", "--query", "--references", "/run/current-system/sw"], text=True).splitlines()
        except (OSError, subprocess.CalledProcessError):
            packages = []
        return [system, *sorted(packages)]
    return subprocess.check_output(["pacman", "-Q"], text=True).splitlines()


def validate():
    subprocess.run([sys.executable, "-m", "json.tool", str(REPO / "config/waybar/config.jsonc")],
                   stdout=subprocess.DEVNULL, check=True)
    for path in [*REPO.glob("*.sh"), *REPO.glob("scripts/*.sh"), *REPO.glob("config/aether/*.sh")]:
        subprocess.run(["bash", "-n", str(path)], check=True)
    subprocess.run([sys.executable, str(REPO / "system/aether-charge"), "--self-test"], check=True)


def run(profile, locale, keyboard):
    pending = [p for p in (STATE / "deployments").glob("*/journal.json")
               if read_json(p)["result"] == "running"]
    if pending:
        raise ValueError(f"Interrupted deployment requires manual review: {pending[0]}")
    old = current()
    if old and old["profile"] != profile:
        raise ValueError("Profile switch is not an in-place update; use a clean target")
    changed = drift()
    if changed:
        print("Local configuration drift:\n" + "\n".join(changed), file=sys.stderr)
        if os.environ.get("AETHER_ALLOW_DRIFT") != "1":
            print("Aborting before installation; use aetherctl update --apply --overwrite-drift "
                  "after reviewing changes.", file=sys.stderr)
            return 1
    validate()
    folder = STATE / "deployments" / (datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ") + "-" + uuid.uuid4().hex[:8])
    records = capture(folder, paths(profile))
    meta = {"id": folder.name, "revision": git_revision(), "profile": profile,
            "result": "running", "previous": old}
    system_records = root_backup(folder, profile)
    atomic_json(folder / "journal.json", meta)
    rc = 1
    try:
        rc = subprocess.call(["bash", str(REPO / "scripts/install-engine.sh"), profile, locale, keyboard])
        if rc:
            raise RuntimeError(f"installer exit {rc}")
        meta["packages"] = package_inventory()
        meta["checksums"] = {r["path"]: digest(Path(r["path"])) for r in records}
        capture(folder / "after", [Path(r["path"]) for r in records])
        meta["result"] = "passed"
        atomic_json(folder / "journal.json", meta)
        atomic_json(STATE / "deployed.json", {k: v for k, v in meta.items() if k != "previous"})
        print(f"PASS: deployment {folder.name}")
        return 0
    except (Exception, KeyboardInterrupt) as exc:
        print(f"FAIL: {exc}; restoring managed configuration files", file=sys.stderr)
        meta["result"] = "failed-config-restored"
        for restore_fn, entries in ((restore, records), (root_restore, system_records)):
            try:
                restore_fn(folder, entries)
            except Exception as rollback_error:
                meta["result"] = "failed-restore-incomplete"
                print(f"FAIL rollback: {rollback_error}", file=sys.stderr)
        atomic_json(folder / "journal.json", meta)
        print("Packages, service enablement, shell/group changes and live desktop state are NOT rolled back.",
              file=sys.stderr)
        return rc or 1


def rollback():
    record = current()
    if not record:
        raise ValueError("No successful deployment to roll back")
    if drift():
        raise ValueError("Local drift detected; review before rollback")
    folder = STATE / "deployments" / record["id"]
    meta = read_json(folder / "journal.json")
    records = read_json(folder / "files.json")
    # Guard against overwriting post-deployment changes, including mutable KDE state.
    if any(digest(Path(p)) != expected for p, expected in record["checksums"].items()):
        raise ValueError("Managed files changed since install; refusing automatic rollback")
    restore(folder, records)
    if meta["previous"]:
        atomic_json(STATE / "deployed.json", meta["previous"])
    else:
        (STATE / "deployed.json").unlink()
    meta["result"] = "rolled-back-user-files"
    atomic_json(folder / "journal.json", meta)
    print("PASS: user configuration restored; system and packages unchanged. Log out/in to reload.")


def main():
    os.umask(0o077)
    args = sys.argv[1:]
    if args and args[0] == "run" and len(args) == 4:
        return run(*args[1:])
    if args == ["diff"]:
        changed = drift()
        record = current()
        if not record:
            print("No deployment baseline yet")
        elif not changed:
            print("No tracked configuration drift")
        else:
            baseline = STATE / "deployments" / record["id"] / "after"
            entries = {r["path"]: r for r in read_json(baseline / "files.json")}
            for path in changed:
                print(f"DRIFT: {path}")
                entry = entries[path]
                if entry["before"] is not None and Path(path).is_file() and not Path(path).is_symlink():
                    try:
                        before = (baseline / entry["backup"]).read_text().splitlines(keepends=True)
                        after = Path(path).read_text().splitlines(keepends=True)
                        print("".join(difflib.unified_diff(before, after, fromfile="deployed", tofile=path)), end="")
                    except (UnicodeError, OSError):
                        print("(binary or unreadable file)")
        return int(bool(changed))
    if args == ["status"]:
        data = current()
        print(json.dumps({k: v for k, v in data.items() if k not in ("packages", "checksums")} if data else None, indent=2))
        return 0
    if args == ["history"]:
        for folder in sorted((STATE / "deployments").glob("*"), reverse=True):
            if (folder / "journal.json").exists():
                info = read_json(folder / "journal.json")
                print(info["id"], info["revision"][:12], info["result"])
        return 0
    if args == ["rollback"]:
        rollback()
        return 0
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        sys.exit(1)
