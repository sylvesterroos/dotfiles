# What every coding agent shares: the general tools they reach for, the agent
# vault, an Obsidian vault of clippings synced through bachus, and the
# cross-agent skill root ~/.agents/skills. The pstack skills are vendored
# under skills/ beside this module, copied from the pstack plugin
# (cursor/plugins) at the pinned revision recorded in skills/README.md.
let
  packages =
    pkgs: with pkgs; [
      # Search and navigation
      eza
      fd
      ripgrep
      sd
      tree

      # Text and data
      bat
      diffutils
      gawk
      jq
      moreutils
      patch
      yq

      # Archives and compression
      gnutar
      p7zip
      unzip
      zip
      zstd

      # Network and remote work
      curl
      netcat
      openssh
      rsync
      socat
      wget
      xh

      # System inspection
      dust
      file
      less
      lsof
      ncdu
      procps

      # Version control and automation
      expect
      gh

      # Scripting and measurement
      openssl
    ];

  vault = {
    path = "~/.local/share/agent-vault";
    ignorePatterns = [ "(?d).git" ];
  };

  # Skills every agent CLI discovers through its shared user root.
  skills = {
    path = "~/.agents/skills";
  };

  # pstack skills vendored from the pinned upstream tree under ./skills.
  pstackSkills = [
    "architect"
    "arena"
    "benchmark-checklist"
    "blast-radius"
    "bro"
    "correct"
    "how"
    "in-your-own-words"
    "interrogate"
    "principle-attack-the-premise"
    "principle-boundary-discipline"
    "principle-encode-lessons-in-structure"
    "principle-foundational-thinking"
    "principle-make-operations-idempotent"
    "principle-model-the-domain"
    "principle-never-block-on-the-human"
    "principle-outcome-oriented-execution"
    "principle-prove-it-works"
    "principle-redesign-from-first-principles"
    "principle-separate-before-serializing-shared-state"
    "principle-subtract-before-you-add"
    "principle-test-behavior-not-implementation"
    "sharpen"
    "show-me-your-work"
    "tdd"
    "technical-writing"
    "unslop"
  ];
in
{
  flake.modules.homeManager.base =
    { pkgs, ... }:
    {
      home.packages = packages pkgs;

      # A mailbox change stops for a yes first: sending, deleting, trashing,
      # moving. --yes is the express permission, and the api scope keeps a
      # raw request from slipping around the mail one.
      home.sessionVariables.PROTON_CONFIRM = "mail:mutations,api:mutations";
    };

  flake.modules.nixos.without-home-manager =
    { pkgs, ... }:
    {
      users.users.sylvester.packages = packages pkgs;
    };

  flake.modules.nixos.bachus.services.syncthing.settings.folders.agent-vault = vault // {
    devices = [
      "delta"
      "creek"
      "framework"
      "windows-desktop"
      "android"
    ];
  };

  flake.modules.homeManager.desktop =
    { lib, pkgs, ... }:
    {
      services.syncthing.settings.folders.agent-vault = vault // {
        devices = [ "server" ];
      };
      services.syncthing.settings.folders.agent-skills = skills // {
        devices = [ "server" ];
      };

      my.agentSkills = lib.mkMerge [
        {
          socratic-tutor = "${pkgs.socratic-tutor}/share/socratic-tutor";
          grill-me = "${pkgs.grill-me}/share/grill-me";
          simplify-code = "${pkgs.simplify-code}/share/simplify-code";
        }
        (lib.genAttrs pstackSkills (name: ./skills/${name}))
      ];
    };

  flake.modules.nixos.bachus.services.syncthing.settings.folders.agent-skills = skills // {
    devices = [
      "delta"
      "creek"
      "framework"
      "windows-desktop"
      "android"
    ];
  };
}