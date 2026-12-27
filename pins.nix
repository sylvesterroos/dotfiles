# Packages held back or patched ahead of upstream.
# `nu pins.nu` reports which pins can be dropped at the locked inputs.
{
  # Package groups served from an older nixpkgs revision by the `pins`
  # overlay. `broken` names the multiverse selector the packages fail on,
  # tip when absent; a group can be dropped once all its packages build there.
  nixpkgs = {
    zotero = {
      rev = "b1b875982b17";
      packages = [ "zotero" ];
      reason = "zotero 10.0.2+ fails to build against current Firefox";
      upstream = "https://github.com/NixOS/nixpkgs/pull/574462";
    };
    kernel-modules = {
      rev = "fe13242281a6";
      packages = [
        "linuxPackages_zen"
        "aggregateModules"
      ];
      reason = "out-of-tree modules fail to build or merge since kernel.dev gained System.map and module signing";
      upstream = "https://github.com/NixOS/nixpkgs/issues/576406";
    };
    copyparty = {
      rev = "fe13242281a6";
      broken = "26.05";
      packages = [ "copyparty" ];
      reason = "Pillow 13, backported to 26.05, rejects Image.fromarray modes that pillow-jpls and imageio still pass, so both fail their tests";
    };
    devenv = {
      rev = "fe13242281a6";
      packages = [ "devenv" ];
      reason = "devenv 2.4.0's bundled Nix 2.35 does not compile against the libgit2 2.0.0 that nixComponents_git now overrides";
      upstream = "https://github.com/NixOS/nixpkgs/pull/607650";
    };
    proton-vpn = {
      rev = "fe13242281a6";
      packages = [
        "proton-vpn"
        "proton-vpn-cli"
      ];
      reason = "proton-vpn 4.22.0 fails pythonMetadataCheckPhase because its wheel is named proton-vpn-gtk-app; keep the GUI and CLI on matching package sets";
      upstream = "https://github.com/NixOS/nixpkgs/pull/607213";
    };
    libreoffice = {
      rev = "cdaea047fcab";
      packages = [ "libreoffice-qt" ];
      reason = "the current libreoffice-qt 26.8.3.1 output is not cached; use the latest successful Hydra build of the same version";
      upstream = "https://hydra.nixos.org/build/358590469";
    };
  };

  # Upstream fixes the `pins` overlay adds to a package, named by its
  # attribute path. A patch can be dropped once the package's source on tip
  # already contains it.
  patches = {
    fprintd-suspended-release = {
      package = [ "fprintd" ];
      patch = ./patches/fprintd-close-device-after-suspend.patch;
      reason = "fprintd keeps the device open after a verify is cancelled by suspend, so every claim after resume fails; Goodix MOC readers lack driver suspend support";
      upstream = "https://gitlab.freedesktop.org/libfprint/fprintd/-/merge_requests/259";
    };
  };

  # Flake inputs locked to a commit in flake.nix. A pin held back names the
  # upstream commit that fails as `broken`; it can go once upstream moves past
  # it and builds. A pin running ahead of upstream names the fix it carries as
  # `upstream`; it can go once that fix lands.
  inputs = { };
}
