{
  flake.modules.nixos.bachus =
    { config, ... }:
    {
      # `tailscale-provision` defines each service below and approves bachus
      # (tag:server) as its host. Each entry is reachable at
      # https://<name>.<tailnet>
      my.tailnet-services.services = [
        {
          name = "jellyfin";
          routes."/" = "http://127.0.0.1:8096";
          netbird = true;
        }
        {
          name = "audiobookshelf";
          routes."/" = "http://127.0.0.1:${toString config.services.audiobookshelf.port}";
        }
        {
          name = "immich";
          routes."/" = "http://127.0.0.1:${toString config.services.immich.port}";
        }
        {
          name = "home-assistant";
          routes."/" = "http://127.0.0.1:8123";
        }
        {
          name = "qui";
          routes."/" = "http://127.0.0.1:7476";
        }
        {
          name = "files";
          routes."/" = "http://127.0.0.1:3923";
          netbird = true;
        }
        {
          name = "syncthing";
          routes."/" = "http://127.0.0.1:8384";
        }
        {
          # Hermes for every device on the tailnet: the webapp (Hermes
          # Mobile, Desktop and the browser) at the root, the
          # OpenAI-compatible API server under /api-server (the mount path
          # is stripped, so /api-server/v1/... reaches it as /v1/...).
          name = "hermes-agent";
          routes = {
            "/" = "http://127.0.0.1:9120";
            "/api-server" = "http://127.0.0.1:8642";
          };
        }
        {
          # Hermes memory for every device on the tailnet: the control plane
          # UI at the root, the API under /memory (HINDSIGHT_API_BASE_PATH).
          name = "hindsight";
          routes = {
            "/" = "http://127.0.0.1:9999";
            "/memory" = "http://127.0.0.1:8888";
          };
        }
        {
          name = "playkeeper";
          # The panel speaks only TLS, with its own self-signed certificate.
          routes."/" = "https+insecure://127.0.0.1:8444";
        }
      ];
    };
}
