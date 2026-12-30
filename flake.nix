{
  nixConfig = {
    experimental-features = [
      "flakes"
      "nix-command"
      "pipe-operators"
    ];

    flake-registry = "";
  };

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/*";
    multiverse.url = "github:fzakaria/nixpkgs-multiverse";

    home-manager = {
      url = "https://flakehub.com/f/nix-community/home-manager/0.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    plasma-manager = {
      url = "github:nix-community/plasma-manager";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sylvesterroos-com = {
      url = "git+https://github.com/sylvesterroos/sylvesterroos.com";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
    nix-alien.url = "github:thiagokokada/nix-alien";
    nix-flatpak.url = "https://flakehub.com/f/gmodena/nix-flatpak/0.*";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    # Secure Boot, on a release tag as upstream recommends.
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    bootvine = {
      url = "git+https://codeberg.org/wvhulle/bootvine";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    linux-wallpaper-engine.url = "github:jagrat7/linux-wallpaper-engine";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    import-tree.url = "github:vic/import-tree";

    helium = {
      url = "github:amaanq/helium-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    copyparty = {
      url = "github:9001/copyparty";
      # upstream's input is broken
      inputs.nixpkgs.follows = "nixpkgs";
    };

    ublock = {
      url = "github:imputnet/uBlock";
      flake = false;
    };

    # Fork carrying NateSavage/pznix#1 (Mod IDs from mod.info); return to
    # github:NateSavage/pznix once it merges.
    pznix = {
      url = "github:sylvesterroos/pznix/mod-info-ids";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Delta, the agent app and CLI from the Zed team (unfree).
    delta = {
      url = "github:zed-industries/delta-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nix language server and linter, with its Zed extension.
    nib.url = "github:manic-systems/nib";

    # Rex terminal multiplexer: each Linux host runs the server, and the app on
    # macOS and Windows is the client.
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
    # Agent CLIs and apps, updated daily. Follows its own nixpkgs so
    # cache.numtide.com serves the builds.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # Discord Phoenix, Discord's native desktop client.
    discord-phoenix = {
      url = "github:efetutorial/discord-phoenix-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs: inputs.flake-parts.lib.mkFlake { inherit inputs; } (inputs.import-tree ./modules);
}
