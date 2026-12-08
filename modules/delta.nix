{ inputs, ... }:
{
  flake.modules.homeManager.desktop =
    { pkgs, ... }:
    {
      home.packages = [
        inputs.delta.packages.${pkgs.stdenv.hostPlatform.system}.delta
      ];
    };
}
