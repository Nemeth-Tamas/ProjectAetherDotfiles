# Resolves the Arch package manifests in packages/*.txt through nix/package-map.json,
# so the manifests stay the single list of what Aether installs.
{ config, lib, pkgs, aetherSrc, ... }:
let
  cfg = config.aether;
  isVm = cfg.profile == "vm";
  packageMap = builtins.fromJSON (builtins.readFile ./package-map.json);

  readManifest = name:
    lib.filter (l: l != "" && !(lib.hasPrefix "#" l))
      (map lib.trim (lib.splitString "\n" (builtins.readFile (aetherSrc + "/packages/${name}.txt"))));

  manifests =
    [ "shared" (if isVm then "kde" else "hyprland") ]
    ++ lib.optionals cfg.apps.enable [ "apps" "apps-aur" ];

  unfreeNames = lib.concatMap (e: lib.optional (builtins.isAttrs e && e ? unfree) e.unfree) (lib.attrValues packageMap);
  # Separate instance so the host's own nixpkgs.config is never touched.
  pkgsUnfree = import pkgs.path {
    localSystem = pkgs.stdenv.hostPlatform.system;
    config.allowUnfreePredicate = p: builtins.elem (lib.getName p) unfreeNames;
  };

  attr = set: path:
    lib.attrByPath (lib.splitString "." path) (throw "nix/package-map.json: nixpkgs has no attribute '${path}'") set;

  specials = {
    python = pkgs.python3.withPackages (ps: [ ps.pip ps.virtualenv ] ++ lib.optional isVm ps.dbus-python);
    rofi = pkgs.rofi.override { plugins = [ pkgs.rofi-calc pkgs.rofi-emoji ]; };
  };

  resolve = name:
    let
      e = packageMap.${name} or (throw "nix/package-map.json has no entry for Arch package '${name}' (listed in packages/*.txt)");
    in
    if builtins.isString e then { pkgs = [ (attr pkgs e) ]; }
    else if builtins.isList e then { pkgs = map (attr pkgs) e; }
    else if e ? skip then { }
    else if e ? special then { pkgs = [ specials.${e.special} ]; }
    else if e ? font then { fonts = [ (attr pkgs e.attr) ]; }
    else if e ? unfree then lib.optionalAttrs cfg.apps.unfree { pkgs = [ (attr pkgsUnfree e.attr) ]; }
    else throw "nix/package-map.json: unsupported entry for '${name}'";

  resolved = map resolve (lib.concatMap readManifest manifests);
  collect = key: lib.unique (lib.concatMap (r: r.${key} or [ ]) resolved);
in
lib.mkIf cfg.enable {
  environment.systemPackages = collect "pkgs";
  fonts.packages = collect "fonts";
}
