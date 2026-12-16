{
  config,
  inputs,
  lib,
  ...
}:
let
  # Every host trusts the builds each signing host signs.
  signingKeys = lib.filter (key: key != null) (
    lib.mapAttrsToList (_: host: host.nixSigningKey) config.configurations.nixos
  );
in
{
  flake.modules.nixos.base =
    { config, ... }:
    {
      nix.settings = {
        experimental-features = (import "${inputs.self}/flake.nix").nixConfig.experimental-features;
        auto-optimise-store = true;
        # A substituter that fails must not abort a build the host can do itself.
        fallback = true;
        # Nix waits connect-timeout on every substituter attempt, and a tailnet
        # peer that is off drops the SYN, so bachus would cost 15 s x 5 for every
        # store path a build cannot find in a public cache.
        connect-timeout = 3;
        filetransfer-retry-attempts = 1;
        substituters = [
          "https://devenv.cachix.org"
          "https://nix-community.cachix.org"
          "https://hermes-agent.cachix.org"
          "https://cache.numtide.com"
          "https://symbolics.cachix.org"
        ];
        trusted-public-keys = signingKeys ++ [
          "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
          "nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU="
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
          "hermes-agent.cachix.org-1:jN3pjR50Mxi4SESKC/FIMNM6/LCosvPk2VUwzVvebzU="
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
          "symbolics.cachix.org-1:Wdgpxequ4fzP4FAckIf4MqMG9OpNxWz6CttNwiGf4AI="
        ];
      };

      nix.registry.mv = {
        from = {
          id = "mv";
          type = "indirect";
        };
        to = {
          type = "github";
          owner = "fzakaria";
          repo = "nixpkgs-multiverse";
        };
      };

      sops.secrets."nix-access-tokens/github.com".sopsFile = "${inputs.self}/secrets/shared.yaml";

      sops.templates."nix-access-tokens.conf".content = ''
        access-tokens = github.com=${config.sops.placeholder."nix-access-tokens/github.com"}
      '';

      nix.extraOptions = ''
        !include ${config.sops.templates."nix-access-tokens.conf".path}
      '';
    };
}
