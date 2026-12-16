{ inputs, ... }:
{
  flake.modules.homeManager.desktop =
    { pkgs, ... }:
    {
      home.packages = [
        inputs.discord-phoenix.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
    };
}
