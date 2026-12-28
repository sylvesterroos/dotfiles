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
      lifecycleScript = pkgs.writeShellScript "autolith-lifecycle" ''
        set -eu
        operation=$1
        launcher=$2
        endpoints="''${XDG_STATE_HOME:-$HOME/.local/state}/''${AUTOLITH_DIRECTORY_NAME:-autolith}/world/endpoints"
        lock="$endpoints/server.lock"
        record="$endpoints/systemd-launcher"
        gcRoot="$endpoints/systemd-launcher.gc-root"
        temporary=

        serverRunning() {
          [ -e "$lock" ] && ! ${lib.getExe' pkgs.util-linux "flock"} --nonblock --fcntl "$lock" true
        }

        clearLauncher() {
          ${lib.getExe' pkgs.coreutils "rm"} -f "$record" "$gcRoot"
        }

        trap '[ -z "$temporary" ] || ${lib.getExe' pkgs.coreutils "rm"} -f "$temporary"' EXIT

        case "$operation" in
          start)
            # A server already running, for example from the CLI, satisfies the
            # unit without spawning a second one. Autolith holds server.lock
            # with an fcntl record lock.
            if serverRunning; then
              exit 0
            fi

            # Stop through the same protocol version that started the server,
            # even after the profile advances. Keep its closure alive until stop.
            launcher=$(${lib.getExe' pkgs.coreutils "readlink"} -f "$launcher")
            ${lib.getExe' pkgs.coreutils "mkdir"} -p "$endpoints"
            case "$launcher" in
              /nix/store/*)
                ${lib.getExe' pkgs.nix "nix-store"} --realise "$launcher" --add-root "$gcRoot" --indirect >/dev/null
                ;;
            esac
            temporary=$(${lib.getExe' pkgs.coreutils "mktemp"} "$record.XXXXXX")
            printf '%s\n' "$launcher" >"$temporary"
            ${lib.getExe' pkgs.coreutils "mv"} -f "$temporary" "$record"
            temporary=
            exec "$launcher" start
            ;;
          stop)
            if ! serverRunning; then
              clearLauncher
              exit 0
            fi
              if [ ! -e "$record" ]; then
                printf 'Autolith server has no recorded launcher; stop it with the launcher that started it.\n' >&2
                exit 1
              fi
              IFS= read -r launcher <"$record"
              if [ ! -x "$launcher" ]; then
                printf 'Recorded Autolith launcher is unavailable: %s\n' "$launcher" >&2
                exit 1
              fi
            "$launcher" stop
            clearLauncher
            ;;
          *)
            printf 'Usage: %s start|stop LAUNCHER\n' "$0" >&2
            exit 64
            ;;
        esac
      '';
      restartScript = pkgs.writeShellScriptBin "autolith-restart" ''
        set -eu
        profile=''${AUTOLITH_COMMAND_NAME:-autolith}
        if [ "$#" -gt 1 ]; then
          printf 'Usage: autolith-restart [autolith|autolith-work]\n' >&2
          exit 64
        fi
        if [ "$#" -eq 1 ]; then
          profile=$1
        fi
        case "$profile" in
          autolith | autolith-work) ;;
          *)
            printf 'Unknown Autolith profile: %s\n' "$profile" >&2
            exit 64
            ;;
        esac

        # The requester must be outside the service cgroup that restart stops.
        unit="autolith-restart-$profile-$(${lib.getExe' pkgs.coreutils "date"} +%s)-$$"
        ${lib.getExe' pkgs.systemd "systemd-run"} --user --collect --no-block \
          --unit="$unit" --property=Type=oneshot \
          ${lib.getExe' pkgs.systemd "systemctl"} --user restart "$profile.service"
        printf 'Restart queued; inspect with: journalctl --user -u %s\n' "$unit"
      '';
    in
    {
      home.packages = [
        (pkgs.writeShellScriptBin "autolith-work" ''
          AUTOLITH_DIRECTORY_NAME=autolith-work AUTOLITH_COMMAND_NAME=autolith-work \
            exec autolith "$@"
        '')
        restartScript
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
          ExecStart = "${lifecycleScript} start ${launcher}";
          ExecStop = "${lifecycleScript} stop ${launcher}";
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
