# Development tools for every host that writes code, graphical or not. These
# install through NixOS because bachus runs without home-manager.
{ ... }:
{
  flake.modules.nixos.programming =
    { pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        devenv
        nil
      ];
    };
}
