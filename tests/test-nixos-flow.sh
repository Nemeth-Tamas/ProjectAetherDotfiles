#!/usr/bin/env bash
# NixOS system layer orchestration with mocked nix, nixos-rebuild and sudo. Nothing is built or switched.
set -euo pipefail
cd "$(dirname "$0")/.."
repo=$PWD
(( EUID != 0 )) || { echo 'Run as a non-root user.' >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/home" "$tmp/etc-nixos" "$tmp/sandbox/scripts"
export HOME="$tmp/home" PATH="$tmp/bin:$PATH" AETHER_TEST_LOG="$tmp/calls"
export AETHER_HOST_DIR="$tmp/host" AETHER_NIXOS_SOURCE="$tmp/etc-nixos" AETHER_OS_RELEASE="$tmp/os-release"
printf 'ID=nixos\n' > "$AETHER_OS_RELEASE"
printf '{ ... }: { }\n' > "$tmp/etc-nixos/configuration.nix"
printf '{ ... }: { }\n' > "$tmp/etc-nixos/hardware-configuration.nix"
cat > "$tmp/bin/nix" <<'STUB'
#!/usr/bin/env bash
printf 'nix %s\n' "$*" >> "$AETHER_TEST_LOG"
# `nix flake lock DIR` creates the lock file, as the real command does.
if [[ "$1 $2" == 'flake lock' ]]; then touch "$3/flake.lock"; fi
STUB
cat > "$tmp/bin/nixos-rebuild" <<'STUB'
#!/usr/bin/env bash
printf 'nixos-rebuild %s\n' "$*" >> "$AETHER_TEST_LOG"
STUB
chmod +x "$tmp/bin/"*
: > "$AETHER_TEST_LOG"
fail() { printf 'FAIL %s\n' "$1" >&2; cat "$AETHER_TEST_LOG" >&2; exit 1; }
host=$(< /proc/sys/kernel/hostname)

# init renders both files, copies the installer configuration once, and never calls nix.
bash scripts/nixos.sh init vm en_GB.UTF-8 hu >/dev/null
grep -Fq 'Project Aether host flake' "$AETHER_HOST_DIR/flake.nix" || fail 'flake marker'
grep -Fq "git+file://$repo" "$AETHER_HOST_DIR/flake.nix" || fail 'repo url'
grep -Fq "nixosConfigurations.\"$host\"" "$AETHER_HOST_DIR/flake.nix" || fail 'hostname'
grep -Fq 'profile = "vm";' "$AETHER_HOST_DIR/aether.nix" || fail 'profile'
grep -Fq 'locale = "en_GB.UTF-8";' "$AETHER_HOST_DIR/aether.nix" || fail 'locale'
grep -Fq 'keyboard = "hu";' "$AETHER_HOST_DIR/aether.nix" || fail 'keyboard'
grep -Fq "user = \"$USER\";" "$AETHER_HOST_DIR/aether.nix" || fail 'user'
[[ -f "$AETHER_HOST_DIR/configuration.nix" && -f "$AETHER_HOST_DIR/hardware-configuration.nix" ]] || fail 'copied config'
[[ ! -s "$AETHER_TEST_LOG" ]] || fail 'init must not call nix'
echo 'PASS init renders the host flake'

# The machine configuration is copied once; later edits in the host directory are kept.
echo '# local edit' >> "$AETHER_HOST_DIR/configuration.nix"
bash scripts/nixos.sh init bare-metal en_US.UTF-8 us >/dev/null
grep -Fq '# local edit' "$AETHER_HOST_DIR/configuration.nix" || fail 'configuration overwritten'
grep -Fq 'profile = "bare-metal";' "$AETHER_HOST_DIR/aether.nix" || fail 'aether.nix not refreshed'
echo 'PASS host configuration is preserved'

# apply: first run creates the lock, then switches with elevated activation only.
: > "$AETHER_TEST_LOG"
bash scripts/nixos.sh apply vm en_US.UTF-8 us >/dev/null
grep -Fxq "nix flake lock $AETHER_HOST_DIR" "$AETHER_TEST_LOG" || fail 'first lock'
[[ -f "$AETHER_HOST_DIR/flake.lock" ]] || fail 'lock file not created'
grep -Fxq "nixos-rebuild switch --flake $AETHER_HOST_DIR#$host --sudo" "$AETHER_TEST_LOG" || fail 'switch'
echo 'PASS apply locks and switches'

# Later applies refresh only the aether input, unless an upgrade is requested.
: > "$AETHER_TEST_LOG"
bash scripts/nixos.sh apply vm en_US.UTF-8 us >/dev/null
grep -Fxq "nix flake update aether --flake $AETHER_HOST_DIR" "$AETHER_TEST_LOG" || fail 'aether-only update'
: > "$AETHER_TEST_LOG"
AETHER_NIXOS_UPGRADE=1 bash scripts/nixos.sh apply vm en_US.UTF-8 us >/dev/null
grep -Fxq "nix flake update --flake $AETHER_HOST_DIR" "$AETHER_TEST_LOG" || fail 'full update'
: > "$AETHER_TEST_LOG"
bash scripts/nixos.sh upgrade >/dev/null
grep -Fxq "nix flake update --flake $AETHER_HOST_DIR" "$AETHER_TEST_LOG" || fail 'upgrade'
bash scripts/nixos.sh switch >/dev/null
grep -Fxq "nix flake update aether --flake $AETHER_HOST_DIR" "$AETHER_TEST_LOG" || fail 'switch refresh'
echo 'PASS lock refresh modes'

# Refuse bad input, foreign flakes and other operating systems.
rc=0; bash scripts/nixos.sh apply desktop en_US.UTF-8 us >/dev/null 2>&1 || rc=$?
[[ $rc == 1 ]] || fail "invalid profile accepted ($rc)"
rc=0; bash scripts/nixos.sh apply vm fr_FR.UTF-8 us >/dev/null 2>&1 || rc=$?
[[ $rc == 1 ]] || fail "invalid locale accepted ($rc)"
rc=0; bash scripts/nixos.sh apply vm en_US.UTF-8 fr >/dev/null 2>&1 || rc=$?
[[ $rc == 1 ]] || fail "invalid keyboard accepted ($rc)"
echo '{ }' > "$AETHER_HOST_DIR/flake.nix"
rc=0; bash scripts/nixos.sh apply vm en_US.UTF-8 us >/dev/null 2>&1 || rc=$?
[[ $rc == 1 && $(< "$AETHER_HOST_DIR/flake.nix") == '{ }' ]] || fail 'foreign flake overwritten'
printf 'ID=arch\n' > "$AETHER_OS_RELEASE"
rc=0; bash scripts/nixos.sh switch >/dev/null 2>&1 || rc=$?
[[ $rc == 1 ]] || fail 'ran on Arch'
printf 'ID=nixos\n' > "$AETHER_OS_RELEASE"
echo 'PASS input and platform guards'

# Missing installer configuration is a clear error, not a half-written host.
rm -rf "$AETHER_HOST_DIR"; rm -f "$tmp/etc-nixos/configuration.nix"
rc=0; bash scripts/nixos.sh init vm en_US.UTF-8 us >/dev/null 2>&1 || rc=$?
[[ $rc == 1 && ! -e "$AETHER_HOST_DIR/flake.nix" ]] || fail 'init without installer config'
echo 'PASS missing installer configuration'

# install.sh: NixOS runs the system layer first, then the user-layer deployment journal.
printf '{ ... }: { }\n' > "$tmp/etc-nixos/configuration.nix"
cat > "$tmp/bin/python3" <<'STUB'
#!/usr/bin/env bash
printf 'python3 %s\n' "${*##*/}" >> "$AETHER_TEST_LOG"
STUB
chmod +x "$tmp/bin/python3"
: > "$AETHER_TEST_LOG"
bash scripts/install.sh vm en_US.UTF-8 us >/dev/null
grep -Fxq "nixos-rebuild switch --flake $AETHER_HOST_DIR#$host --sudo" "$AETHER_TEST_LOG" || fail 'install.sh did not switch'
[[ $(tail -n 1 "$AETHER_TEST_LOG") == 'python3 deployment.py run vm en_US.UTF-8 us' ]] || fail 'deployment not last'
printf 'ID=ubuntu\n' > "$AETHER_OS_RELEASE"
rc=0; bash scripts/install.sh vm en_US.UTF-8 us >/dev/null 2>&1 || rc=$?
[[ $rc == 1 ]] || fail 'unsupported OS accepted'
echo 'PASS install.sh orders system layer before user layer'

# deployment.py: NixOS journals no system files and inventories the system closure.
printf 'ID=nixos\n' > "$AETHER_OS_RELEASE"
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/sudo"; chmod +x "$tmp/bin/sudo"
unset -f python3 2>/dev/null || true
rm -f "$tmp/bin/python3"
python3 -I - "$repo" <<'PY'
import importlib.util, pathlib, sys, tempfile
spec = importlib.util.spec_from_file_location("deployment", pathlib.Path(sys.argv[1]) / "scripts/deployment.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
assert m.is_nixos()
with tempfile.TemporaryDirectory() as d:
    assert m.root_backup(pathlib.Path(d), "bare-metal") == []
import os
os.environ["AETHER_OS_RELEASE"] = "/nonexistent"
assert not m.is_nixos()
PY
echo 'PASS deployment journal on NixOS'
echo '=== NIXOS FLOW TESTS PASSED (mocked) ==='
