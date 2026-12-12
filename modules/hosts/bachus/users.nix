{
  flake.modules.nixos.bachus =
    { pkgs, ... }:
    {
      users.groups.nixadmins = { };

      users.users = {
        root.initialPassword = "password";

        sylvester = {
          uid = 1000;
          initialPassword = "password";
          isNormalUser = true;
          description = "Sylvester Roos";
          shell = pkgs.bash;
          createHome = true;
          extraGroups = [
            "wheel"
            "networkmanager"
            "plugdev"
            "nixadmins"
          ];
        };

        rikr = {
          uid = 1001;
          initialPassword = "password";
          isNormalUser = true;
          shell = pkgs.bash;
          createHome = true;
          extraGroups = [
            "wheel"
            "networkmanager"
            "plugdev"
            "nixadmins"
          ];

          # sylvester pins 100000:65536 for podman, so rikr takes the next range.
          subUidRanges = [
            {
              startUid = 165536;
              count = 65536;
            }
          ];
          subGidRanges = [
            {
              startGid = 165536;
              count = 65536;
            }
          ];
        };
      };
    };
}
