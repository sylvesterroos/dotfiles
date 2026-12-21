# Autolith keeps one profile per directory name (AUTOLITH_DIRECTORY_NAME).
# Each profile syncs its configuration and its learned data through bachus.
# Conversations, images, self-modification history and the state root
# (credentials, leases, permissions) stay on the machine that wrote them.
let
  profiles = [
    "autolith"
    "autolith-work"
  ];

  # Memories, facts with procedures, and rules.
  learned = [
    "/memories.sexp"
    "/knowledge.sexp"
    "/context-rules.sexp"
  ];

  folders = builtins.listToAttrs (
    builtins.concatMap (profile: [
      {
        name = "${profile}-config";
        value = {
          path = "~/.config/${profile}";
          ignorePatterns = [ "(?d)**.lock" ];
        };
      }
      {
        name = "${profile}-data";
        value = {
          path = "~/.local/share/${profile}";
          ignorePatterns = map (path: "!" + path) learned ++ [ "*" ];
        };
      }
    ]) profiles
  );

  shareWith = devices: builtins.mapAttrs (_: folder: folder // { inherit devices; }) folders;
in
{
  flake.modules.homeManager.desktop =
    { lib, pkgs, ... }:
    let
      launcher = "%h/.nix-profile/bin/autolith";
      # A server already running, for example from the CLI, satisfies the
      # unit without spawning a second one.
      startScript = pkgs.writeShellScript "autolith-start" ''
        set -eu
        launcher=$1
        shift
        # Autolith holds server.lock with an fcntl record lock.
        lock="''${XDG_STATE_HOME:-$HOME/.local/state}/''${AUTOLITH_DIRECTORY_NAME:-autolith}/world/endpoints/server.lock"
        if [ -e "$lock" ] && ! ${lib.getExe' pkgs.util-linux "flock"} --nonblock --fcntl "$lock" true; then
          exit 0
        fi
        exec "$launcher" "$@"
      '';
    in
    {
      home.packages = [
        (pkgs.writeShellScriptBin "autolith-work" ''
            AUTOLITH_DIRECTORY_NAME=autolith-work AUTOLITH_COMMAND_NAME=autolith-work \
          exec autolith "$@"
        '')
      ];

      # A server started from Ghostty can keep the terminal scope alive until
      # its 90-second shutdown timeout. Start it outside the terminal so
      # `autolith stop` gets a chance to shut down the server and its workers.
      systemd.user.services = lib.genAttrs profiles (profile: {
        Unit = {
          Description = "Autolith server (${profile})";
          ConditionFileIsExecutable = launcher;
        };
        Service = {
          Type = "oneshot";
          RemainAfterExit = true;
          Environment = [
            "AUTOLITH_DIRECTORY_NAME=${profile}"
            "AUTOLITH_COMMAND_NAME=${profile}"
            # autolith.service starts without an ordering edge on the agent unit.
            "SSH_AUTH_SOCK=%t/ssh-agent"
          ];
          ExecStart = "${startScript} ${launcher} start";
          ExecStop = "${launcher} stop";
          TimeoutStartSec = "60s";
          TimeoutStopSec = "10s";
        };
        Install.WantedBy = [ "default.target" ];
      });

      services.syncthing.settings.folders = shareWith [ "server" ];
    };

  flake.modules.nixos.bachus.services.syncthing.settings.folders = shareWith [
    "creek"
    "delta"
    "framework"
  ];
}
