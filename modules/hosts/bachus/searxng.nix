{
  flake.modules.nixos.bachus =
    { lib, pkgs, ... }:
    let
      port = 8889;
    in
    {
      services.searx = {
        enable = true;
        openFirewall = true;
        environmentFile = "/var/lib/searx/secret.env";
        settings = {
          server = {
            port = port;
            bind_address = "0.0.0.0";
            method = "GET";
            limiter = false;
            secret_key = "$SEARX_SECRET_KEY";
          };
          search.formats = [
            "html"
            "json"
          ];
        };
      };

      # Generate a persistent local secret outside the Nix store, before searx-init.
      systemd.tmpfiles.rules = [ "d /var/lib/searx 0750 root root - -" ];

      systemd.services.searx-secret-init = {
        description = "Generate SearXNG secret key";
        wantedBy = [ "multi-user.target" ];
        before = [ "searx-init.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          if [ ! -s /var/lib/searx/secret.env ]; then
            umask 077
            printf 'SEARX_SECRET_KEY=%s\n' "$(${lib.getExe' pkgs.openssl "openssl"} rand -hex 32)" > /var/lib/searx/secret.env
          fi
          chmod 600 /var/lib/searx/secret.env
        '';
      };

      systemd.services.searx-init = {
        requires = [ "searx-secret-init.service" ];
        after = [ "searx-secret-init.service" ];
      };
    };
}
