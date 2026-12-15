{
  inputs,
  ...
}:
{
  flake.modules.nixos.forticlient =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.forticlient;
      payload = "/opt/forticlient";

      # The vendor fortitray binary links against GTK 2. nixpkgs marks gtk2
      # broken ahead of its removal, which refuses evaluation
      # (https://github.com/NixOS/nixpkgs/issues/410814). Drop the mark for
      # this runtime so gtk2 elsewhere still trips the check.
      gtk2 = pkgs.gtk2.overrideAttrs (old: {
        meta = (old.meta or { }) // {
          problems = { };
        };
      });

      # The vendor binaries use hardcoded /usr/bin paths. In particular SAML
      # goes through the tray's /usr/bin/xdg-open and the desktop URL handler.
      libraries = with pkgs; [
        zlib
        zstd
        stdenv.cc.cc
        curl
        openssl
        attr
        libssh
        bzip2
        libxml2
        acl
        libsodium
        util-linux
        xz
        systemd
        glib
        glibc
        gtk2 # The VPN-only fortitray links against GTK 2.
        gtk3
        gdk-pixbuf
        pango
        cairo
        harfbuzz
        atk
        at-spi2-atk
        at-spi2-core
        dbus
        nss
        nspr
        expat
        cups
        libsecret
        libdrm
        libgbm
        mesa
        alsa-lib
        libxkbcommon
        fontconfig
        freetype
        libnotify
        libayatana-appindicator
        libx11.dev
        libx11
        libxcb
        libxcomposite
        libxcursor
        libxdamage
        libxext
        libxfixes
        libxi
        libxrandr
        libxrender
        libxscrnsaver
        libxtst
        libxshmfence
      ];

      helpers = with pkgs; [
        iptables
        iproute2
        kmod
        procps
        xdg-utils
        gnome-keyring
        networkmanager
        p11-kit
        nss.tools
        desktop-file-utils
        gzip
      ];

      # One runtime for the scheduler, CLI, GUI, tray and URL handler. The
      # vendor tree stays the root-owned writable /opt/forticlient the early
      # boot installer maintains. Bubblewrap already shares /run, /var, /home
      # and the host network; /etc is rebuilt, so bind the vendor config path
      # explicitly.
      launch = pkgs.writeShellScript "forticlient-fhs-launch" ''
        exec "$@"
      '';

      runtime = pkgs.buildFHSEnv {
        name = "forticlient-runtime";
        targetPkgs = _: libraries ++ cfg.extraLibraries ++ helpers;
        multiPkgs = null;
        runScript = "${launch}";
        unshareUser = false;
        unshareNet = false;
        unsharePid = false;
        unshareIpc = false;
        privateTmp = false;
        extraBwrapArgs = [
          "--bind /etc/forticlient /etc/forticlient"
          # The tray's xdg-open needs the host's default URI associations.
          "--ro-bind-try /etc/xdg /etc/xdg"
          "--bind ${payload} ${payload}"
        ];
        # The Electron GUI's sudo-prompt only looks for its escalation binary
        # at the literal paths /usr/bin/kdesudo and /usr/bin/pkexec, and the
        # GUI's only elevated command is `systemctl start forticlient`.
        # bubblewrap mounts are nosuid, so a real pkexec can never gain root
        # from inside the sandbox. Run the command as the invoking user
        # instead: systemctl performs its own polkit authorization over the
        # system bus, which needs no setuid and prompts through the
        # session's polkit agent.
        extraBuildCommands = ''
          ln -s ${pkexecShim} $out/usr/bin/pkexec
        '';
      };

      pkexecShim = pkgs.writeShellScript "pkexec" ''
        if [ "$1" = "--disable-internal-agent" ]; then shift; fi
        exec "$@"
      '';

      runtimeBin = "${runtime}/bin/forticlient-runtime";

      wrapper =
        name: command:
        pkgs.writeShellScriptBin name ''
          exec ${runtimeBin} ${command} "$@"
        '';

      cli = wrapper "forticlient" "${payload}/forticlient-cli";
      gui = wrapper "forticlient-gui" "${payload}/gui/FortiClient";
      tray = wrapper "forticlient-tray" "${payload}/fortitray";
      urlHandler = pkgs.writeShellScriptBin "forticlient-url-handler" ''
        if [ "$#" -eq 1 ]; then
          case "$1" in
            fabricagent://*|forticlient://*) exec ${gui}/bin/forticlient-gui "$1" ;;
          esac
        fi
        printf 'Expected one FortiClient URL\n' >&2
        exit 2
      '';

      desktop = pkgs.makeDesktopItem {
        name = "forticlient";
        desktopName = "FortiClient";
        comment = "FortiClient VPN";
        exec = "${gui}/bin/forticlient-gui";
        icon = "${cfg.package}/opt/forticlient/images/Forticlient.png";
        categories = [
          "Network"
          "Security"
        ];
        startupNotify = false;
      };

      urlDesktop = pkgs.makeDesktopItem {
        name = "forticlient-url-handler";
        desktopName = "FortiClient URL Handler";
        exec = "${urlHandler}/bin/forticlient-url-handler %u";
        noDisplay = true;
        mimeTypes = [
          "x-scheme-handler/fabricagent"
          "x-scheme-handler/forticlient"
        ];
      };

      # The unit is enabled in sysinit.target, so switch-to-configuration also
      # tries to start it on a live switch. It may only write the payload from
      # early boot: exit 1 skips the unit without failing the transaction when
      # sysinit.target is already up, and 255 keeps a query problem visible.
      installerGate = pkgs.writeShellScript "forticlient-install-gate" ''
        state=$("${pkgs.systemd}/bin/systemctl" show -p ActiveState --value sysinit.target) || exit 255
        case "$state" in
          inactive) exit 0 ;;
          active) exit 1 ;;
          *)
            printf 'forticlient-install: unexpected sysinit.target state %s\n' "$state" >&2
            exit 255
            ;;
        esac
      '';

      # Requires= on a oneshot with RemainAfterExit=yes is satisfied by the
      # installer being skipped, not by it having succeeded. Gate the scheduler
      # on the installer actually being active, so a live switch never starts
      # fctsched on the payload of the booted generation.
      schedulerGate = pkgs.writeShellScript "forticlient-scheduler-gate" ''
        state=$("${pkgs.systemd}/bin/systemctl" show -p ActiveState --value forticlient-install.service) || exit 255
        case "$state" in
          active) exit 0 ;;
          inactive | failed) exit 1 ;;
          *)
            printf 'forticlient: forticlient-install.service is %s; not starting fctsched\n' "$state" >&2
            exit 255
            ;;
        esac
      '';

      # FortiClient's updater recreates /run/forticlient when it starts, dropping
      # the service_port file confighandler wrote. The GUI opens blank because it
      # reads its WebSocket port from that file. Restart the scheduler when the
      # file has been missing longer than a fresh start needs to write it.
      portGuard = pkgs.writeShellScript "forticlient-port-guard" ''
        set -eu
        port=/run/forticlient/service_port
        [ -s "$port" ] && exit 0
        "${pkgs.systemd}/bin/systemctl" is-active --quiet forticlient.service || exit 0
        started=$("${pkgs.systemd}/bin/systemctl" show -p ActiveEnterTimestamp --value forticlient.service)
        [ -n "$started" ] || exit 0
        age=$(( $("${pkgs.coreutils}/bin/date" +%s) - $("${pkgs.coreutils}/bin/date" -d "$started" +%s) ))
        [ "$age" -ge 60 ] || exit 0
        exec "${pkgs.systemd}/bin/systemctl" restart forticlient.service
      '';

      installer = pkgs.writeShellApplication {
        name = "forticlient-install";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.diffutils
          pkgs.systemd
        ];
        text = ''
          src="''${1:-}"
          payload=/opt/forticlient
          config_dir=/etc/forticlient
          data_dir=/var/lib/forticlient
          var_db="$data_dir/config.db"
          etc_db="$config_dir/config.db"
          identity_file="$payload/.fct-package-identity"
          stage=
          seed_tmp=
          seed=0

          fail() {
            printf 'forticlient-install: %s\n' "$*" >&2
            exit 1
          }

          cleanup() {
            if [ -n "$seed_tmp" ]; then
              rm -f -- "$seed_tmp"
            fi
            if [ -n "$stage" ]; then
              rm -rf -- "$stage"
            fi
          }
          trap cleanup EXIT

          # Seed the database through a temporary file on the destination
          # filesystem. Only a completed copy is published, and the publish
          # refuses to replace anything that already exists, so an interrupted
          # or failed copy can never leave a partial database behind.
          seed_database() {
            source_db=$1
            tmp=
            [ ! -e "$var_db" ] && [ ! -L "$var_db" ] ||
              fail "$var_db appeared during install; refusing to overwrite it"
            tmp=$(mktemp -- "$data_dir/.config.db.seed.XXXXXX") ||
              fail "cannot create a staging file in $data_dir"
            seed_tmp=$tmp
            cp -- "$source_db" "$tmp" ||
              fail "$var_db could not be seeded from $source_db; reboot to retry"
            chmod 600 -- "$tmp" ||
              fail "cannot set mode 0600 on $tmp; $var_db was not created"
            mv --no-clobber -T -- "$tmp" "$var_db" ||
              fail "cannot publish $var_db; reboot to retry"
            if [ -e "$tmp" ] || [ -L "$tmp" ]; then
              fail "$var_db appeared during install; refusing to overwrite it"
            fi
            seed_tmp=
          }

          [ -n "$src" ] || fail "usage: forticlient-install <package>"
          [ -x "$src/opt/forticlient/fctsched" ] || fail "package $src has no fctsched"

          # Only run before sysinit.target: replacing the payload under a live
          # vendor process is the race this unit exists to avoid.
          state=$("${pkgs.systemd}/bin/systemctl" show -p ActiveState --value sysinit.target) ||
            fail "cannot query sysinit.target; refusing to install"
          [ "$state" = inactive ] ||
            fail "sysinit.target is $state: the payload is installed at early boot only; reboot to install it"

          [ -L /opt ] && fail "/opt is a symlink; refusing to replace it"
          [ -L "$payload" ] && fail "$payload is a symlink; refusing to replace it"
          if [ -e "$payload" ] && [ ! -d "$payload" ]; then
            fail "$payload exists but is not a directory; refusing to replace it"
          fi

          [ -d "$config_dir" ] || fail "$config_dir is missing; run systemd-tmpfiles first"
          [ -d "$data_dir" ] || fail "$data_dir is missing; run systemd-tmpfiles first"
          [ -O "$data_dir" ] || fail "$data_dir is not owned by root; refusing to modify it"

          # Decide the database before writing anything. Do not seed it from
          # tmpfiles: that runs before this check and would hide a legacy /etc
          # database. An identical /etc copy is left in place.
          if [ -f "$etc_db" ]; then
            if [ -f "$var_db" ]; then
              cmp -s -- "$etc_db" "$var_db" ||
                fail "both $etc_db and $var_db exist and differ; refusing to choose one"
            else
              fail "legacy $etc_db exists but $var_db is missing; refusing to migrate it automatically. Move it to $var_db or remove it, then reboot."
            fi
          fi
          [ -f "$var_db" ] || seed=1

          if [ -f "$identity_file" ] && [ ! -L "$identity_file" ] &&
            [ "$(cat -- "$identity_file")" = "$src" ]; then
            if [ "$seed" = 1 ]; then
              seed_database "$src/opt/forticlient/.config.db.init"
            fi
            printf 'forticlient-install: %s is already installed; no changes\n' "$src"
            exit 0
          fi

          mkdir -p /opt
          stage=$(mktemp -d /opt/.forticlient-install.XXXXXX) ||
            fail "cannot create a staging directory under /opt"
          cp -a --reflink=auto -- "$src/opt/forticlient" "$stage/forticlient" ||
            fail "cannot copy the payload"
          chown -R root:root -- "$stage/forticlient"
          chmod -R u+w,go-w -- "$stage/forticlient"
          printf '%s\n' "$src" > "$stage/forticlient/.fct-package-identity"
          chown root:root -- "$stage/forticlient/.fct-package-identity"
          chmod 600 -- "$stage/forticlient/.fct-package-identity"

          # Carry the EMS registration marker over from the live tree. It is
          # the only file copied from the old payload; never follow a symlink,
          # and never create a marker when the old tree has none.
          marker="$payload/.fct_ec_registered"
          if [ -L "$marker" ]; then
            fail "$marker is a symlink; refusing to follow it"
          fi
          if [ -e "$marker" ]; then
            cp -a -- "$marker" "$stage/forticlient/.fct_ec_registered" ||
              fail "cannot preserve $marker; $payload is unchanged"
          fi

          # Publish atomically. Nothing outside /opt changes before this step
          # succeeds; a failed exchange leaves the old payload and all state.
          if [ -e "$payload" ]; then
            mv --exchange --no-copy -T -- "$stage/forticlient" "$payload" ||
              fail "atomic exchange failed; $payload and its state are unchanged"
            rm -rf -- "$stage/forticlient"
          else
            mv --no-copy -T -- "$stage/forticlient" "$payload" ||
              fail "cannot publish $payload"
          fi

          # Seed only after the payload is published, and only when no database
          # existed anywhere. A failure here is retried on the next boot.
          if [ "$seed" = 1 ]; then
            seed_database "$src/opt/forticlient/.config.db.init"
          fi
        '';
      };
    in
    {
      options.services.forticlient = {
        enable = lib.mkEnableOption "the FortiClient VPN client";

        package = lib.mkOption {
          type = lib.types.package;
          default = pkgs.callPackage "${inputs.self}/pkgs/forticlient" { };
          defaultText = lib.literalExpression "pkgs.callPackage ./pkgs/forticlient { }";
          description = "The FortiClient package to install.";
        };

        extraLibraries = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          description = "Extra packages to expose in the shared FortiClient FHS runtime.";
        };

        trayAutostart = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Autostart the FortiClient tray on graphical login.";
        };

        runtime = lib.mkOption {
          type = lib.types.package;
          readOnly = true;
          internal = true;
          description = "The shared FHS runtime used by every FortiClient entry point.";
        };

      };

      config = lib.mkMerge [
        { services.forticlient.enable = lib.mkDefault true; }
        (lib.mkIf cfg.enable {
          assertions = [
            {
              assertion = pkgs.stdenv.hostPlatform.system == "x86_64-linux";
              message = "services.forticlient is only available on x86_64-linux.";
            }
          ];

          services.forticlient.runtime = runtime;

          systemd.tmpfiles.rules = [
            "d /etc/forticlient 0755 root root - -"
            "d /var/lib/forticlient 0755 root root - -"
            "d /run/forticlient 0755 root root - -"
            "d /var/log/forticlient 0751 root root - -"
          ];

          xdg.mime.defaultApplications = {
            "x-scheme-handler/fabricagent" = "forticlient-url-handler.desktop";
            "x-scheme-handler/forticlient" = "forticlient-url-handler.desktop";
          };

          systemd.services.forticlient-install = {
            description = "Install the FortiClient payload into /opt/forticlient before sysinit.target";
            wantedBy = [ "sysinit.target" ];
            before = [ "sysinit.target" ];
            after = [
              "local-fs.target"
              "systemd-tmpfiles-setup.service"
            ];
            unitConfig.DefaultDependencies = false;
            restartIfChanged = false;
            stopIfChanged = false;
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecCondition = installerGate;
              ExecStart = "${installer}/bin/forticlient-install ${cfg.package}";
              TimeoutStartSec = "10min";
            };
          };

          # The installer only runs in early boot (see its ExecCondition); it is
          # skipped rather than failed when a live switch adds it. A live
          # switch keeps the previous payload until the next reboot, and the
          # scheduler is gated on the installer having succeeded, so it is not
          # started on that payload either.
          systemd.services.forticlient = {
            description = "FortiClient Scheduler (fctsched)";
            wantedBy = [ "multi-user.target" ];
            requires = [
              "dbus.service"
              "forticlient-install.service"
            ];
            after = [
              "dbus.service"
              "network.target"
              "forticlient-install.service"
            ];
            restartIfChanged = false;
            stopIfChanged = false;
            serviceConfig = {
              Type = "simple";
              # Bubblewrap is the main process; fctsched is its child. Sending
              # SIGHUP to MAINPID would signal the sandbox, so the vendor
              # ExecReload is deliberately omitted.
              ExecCondition = schedulerGate;
              ExecStart = "${runtimeBin} ${payload}/fctsched";
              Restart = "always";
              RestartSec = 5;
              KillMode = "control-group";
              TimeoutStopSec = "15s";
            };
          };

          systemd.services.forticlient-port-guard = {
            description = "Restart FortiClient when its service port file is missing";
            serviceConfig = {
              Type = "oneshot";
              ExecStart = portGuard;
            };
          };

          systemd.timers.forticlient-port-guard = {
            description = "Watch the FortiClient service port file";
            wantedBy = [ "timers.target" ];
            timerConfig = {
              OnBootSec = "2min";
              OnUnitActiveSec = "30s";
              AccuracySec = "5s";
              Unit = "forticlient-port-guard.service";
            };
          };

          environment.systemPackages = [
            cli
            gui
            tray
            desktop
            urlHandler
            urlDesktop
          ];

          environment.etc = lib.mkIf cfg.trayAutostart {
            "xdg/autostart/forticlient-tray.desktop".text = ''
              [Desktop Entry]
              Type=Application
              Name=FortiClient Tray
              Exec=${tray}/bin/forticlient-tray
              X-GNOME-Autostart-enabled=true
              NoDisplay=true
            '';
          };
        })
      ];
    };
}
