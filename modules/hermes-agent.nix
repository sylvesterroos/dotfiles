# Hermes Agent: what a user needs to run it, and the profiles every machine
# shares. Each host installs Hermes; the desktops and bachus keep the same
# agents through Syncthing, with long-term memory in Hindsight.
{ inputs, ... }:
let
  llmAgentsFor = pkgs: inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};

  hermesFor =
    { pkgs, plugins }:
    let
      system = pkgs.stdenv.hostPlatform.system;
      llmAgents = llmAgentsFor pkgs;
      hermesPkgs = inputs.llm-agents.inputs.nixpkgs.legacyPackages.${system};
      python = hermesPkgs.python3;
      # Plugin packages are built against Hermes' interpreter so the wrapper's
      # HERMES_PYTHON env loads them.
      pluginPackages = map (path: hermesPkgs.callPackage path { pythonPackages = python.pkgs; }) (
        [ "${inputs.self}/pkgs/hermes-plugin-hindsight" ] ++ plugins
      );
      base = llmAgents.hermes-agent;
      # Same environment the wrapper gets; the install stamp names its site
      # directory so Hermes' package manager can check plugin requirements
      # against the Nix closure instead of refusing the install.
      pythonEnv = python.withPackages (
        ps:
        base.unwrapped.dependencies
        ++ builtins.concatMap (name: base.unwrapped.optional-dependencies.${name}) base.extras
        ++ pluginPackages
      );
      unwrapped = base.unwrapped.overridePythonAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          ${python.interpreter} -c ${pkgs.lib.escapeShellArg ''
            import json, os, sys
            path = sys.argv[1]
            data = json.load(open(path))
            data["pythonPath"] = sys.argv[2:]
            os.chmod(path, 0o644)
            open(path, "w").write(json.dumps(data))
          ''} "$out/${python.sitePackages}/install-stamp.json" "$out/${python.sitePackages}" "${pythonEnv}/${python.sitePackages}"
        '';
      });
    in
    base.override {
      extras = base.extras;
      hermes-agent-unwrapped = unwrapped;
      extraPythonPackages = _: pluginPackages;
    };

  env =
    {
      lib,
      pkgs,
      plugins,
    }:
    let
      llmAgents = llmAgentsFor pkgs;
      hermes = hermesFor { inherit pkgs plugins; };
    in
    {
      packages = [
        hermes
        # Desktop launches this same plugin-enabled Hermes build.
        (llmAgents.hermes-desktop.override { hermes-agent = hermes; })
        llmAgents.agent-browser
        llmAgents.claude-code # Anthropic authentication
        pkgs.imagemagick
      ];

      sessionVariables = {
        HERMES_TUI = "1";
        AGENT_BROWSER_EXECUTABLE_PATH = lib.getExe pkgs.chromium;
      };
    };

  # What makes up a profile, relative to its root (`~/.hermes` for the
  # default profile, `~/.hermes/profiles/<name>` for the others). The default
  # profile and every named profile sync the same parts.
  synced = [
    "config.yaml"
    ".env"
    "SOUL.md"
    "skills"
    "memories"
    "plugins"
    "hindsight"
  ];
  # Churn inside synced paths: usage counters, locks, curator state, caches.
  local = [
    "skills/.usage.json"
    "skills/.locks"
    "skills/.curator_*"
    "skills/.hub/{audit.log,index-cache,quarantine,scan-cache}"
  ];
  roots = [
    "/"
    "/profiles/*/"
  ];
  under = paths: builtins.concatMap (root: map (path: root + path) paths) roots;

  # Everything outside `synced` (databases, sessions, logs, caches, cron jobs
  # and per-device credentials) stays on its machine. The first matching
  # pattern wins. Syncthing only descends into directories it includes, so
  # `profiles` is included and each profile's unlisted entries are ignored.
  profiles = {
    path = "~/.hermes";
    ignorePatterns = [
      "(?d)**.lock"
      "(?d)__pycache__"
    ]
    ++ map (path: "(?d)" + path) (under local)
    ++ map (path: "!" + path) (under synced)
    ++ [
      "/profiles/*/*"
      "!/profiles"
      "*"
    ];
  };
in
{
  flake.modules.nixos.base =
    { lib, ... }:
    {
      options.my.hermes-agent.plugins = lib.mkOption {
        type = lib.types.listOf lib.types.path;
        default = [ ];
        description = "Hermes plugin package directories this host adds, built against Hermes' Python.";
      };
    };

  flake.modules.homeManager.base =
    {
      lib,
      osConfig,
      pkgs,
      ...
    }:
    let
      hermes = env {
        inherit lib pkgs;
        inherit (osConfig.my.hermes-agent) plugins;
      };
    in
    {
      home.packages = hermes.packages;
      home.sessionVariables = hermes.sessionVariables;
    };

  # The gateway unit lives in Nix so a Hermes update cannot leave the running
  # service on an old store path. `hermes gateway install` writes the same
  # shape into ~/.config, which would shadow this unit and re-freeze the path.
  flake.modules.nixos.hermes-gateway =
    { config, lib, pkgs, ... }:
    let
      hermes = hermesFor {
        inherit pkgs;
        inherit (config.my.hermes-agent) plugins;
      };
      hermesHome = "/home/sylvester/.hermes";
      sitePackages = "${hermes.unwrapped}/${hermes.unwrapped.python.sitePackages}";
      gatewayHook =
        module:
        pkgs.writeShellScript "hermes-gateway-${lib.removePrefix "gateway." module}" ''
          exec ${hermes.pythonEnv}/bin/python3 -I -c ${lib.escapeShellArg ''
            import runpy, sys
            sys.path.insert(0, ${builtins.toJSON sitePackages})
            runpy.run_module(${builtins.toJSON module}, run_name="__main__", alter_sys=True)
          ''}
        '';
    in
    {
      systemd.user.services.hermes-gateway = {
        description = "Hermes Agent Gateway - Messaging Platform Integration";
        wantedBy = [ "default.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        restartTriggers = [ hermes ];
        environment = {
          HERMES_HOME = hermesHome;
          HERMES_SUPERVISED_CHILD = "1";
        };
        # Each entry contributes its bin directory; Hermes' wrapper puts Node
        # in front of it.
        path = [
          "/run/wrappers"
          "/etc/profiles/per-user/%u"
          "/run/current-system/sw"
          "%h/.local"
        ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${hermes}/bin/hermes gateway run";
          WorkingDirectory = hermesHome;
          Restart = "always";
          RestartSec = 5;
          RestartForceExitStatus = 75;
          SuccessExitStatus = 75;
          RestartPreventExitStatus = 78;
          KillMode = "mixed";
          KillSignal = "SIGTERM";
          ExecReload = "/bin/kill -USR1 $MAINPID";
          ExecStop = "${gatewayHook "gateway.systemd_stop_mark"}";
          ExecStopPost = "${gatewayHook "gateway.cgroup_cleanup"}";
          TimeoutStopSec = 70;
          StandardOutput = "journal";
          StandardError = "journal";
        };
      };
    };

  # The Discord bot connects from bachus alone. Its token arrives on the
  # desktops with the synced `.env`, so their gateways pin the adapter off
  # through Hermes' managed scope, which overlays every profile's config.
  # The token stays, so the Discord tools still send from the desktops.
  flake.modules.nixos.desktop =
    { pkgs, ... }:
    {
      environment.etc."hermes/config.yaml".source =
        (pkgs.formats.yaml { }).generate "hermes-managed.yaml"
          {
            platforms.discord.enabled = false;
          };
    };

  flake.modules.nixos.without-home-manager =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      hermes = env {
        inherit lib pkgs;
        inherit (config.my.hermes-agent) plugins;
      };
    in
    {
      users.users.sylvester.packages = hermes.packages;

      # NixOS has no per-user session variables; scope a /etc/profile snippet.
      environment.loginShellInit = ''
        if [ "$USER" = 'sylvester' ]; then
          export HERMES_TUI="${hermes.sessionVariables.HERMES_TUI}"
          export AGENT_BROWSER_EXECUTABLE_PATH='${hermes.sessionVariables.AGENT_BROWSER_EXECUTABLE_PATH}'
        fi
      '';
    };

  flake.modules.homeManager.desktop.services.syncthing.settings.folders.hermes = profiles // {
    devices = [ "server" ];
  };

  flake.modules.nixos.bachus.services.syncthing.settings.folders.hermes = profiles // {
    devices = [
      "creek"
      "delta"
      "framework"
    ];
  };
}
