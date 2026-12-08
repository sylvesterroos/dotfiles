# Rex is the terminal and multiplexer: a server on each Linux host keeps the
# sessions, and the app on macOS and Windows attaches to it. Hosts reach each
# other's servers over SSH, the access they already have.
{ config, inputs, ... }:
let
  hosts = builtins.attrNames config.configurations.nixos;

  rexFor = pkgs: inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # The app lists every other host beside this machine, and `rex -S <label>`
  # reaches it from a shell.
  savedHosts =
    current:
    builtins.concatMap (
      host:
      if host == current then [ ] else [ ''rex.host { label = "${host}", endpoint = "ssh://${host}" }'' ]
    ) hosts;

  initLua = current: ''
    -- Every other host runs a Rex server reached over SSH.
    ${builtins.concatStringsSep "\n" (savedHosts current)}

    -- Open Hermes in a new window, with a profile picked from
    -- ~/.hermes/profiles.
    rex.action {
      name = "hermes_profile",
      title = "Hermes: Open Profile",
      category = "Hermes",
      keywords = "agent profile",
      run = function()
        local home = os.getenv("HOME")
        local items = { "default" }
        local found = rex.exec {
          "find", home .. "/.hermes/profiles",
          "-mindepth", "1", "-maxdepth", "1", "-type", "d", "-printf", "%f\n",
        }
        for profile in ((found and found.stdout or ""):gmatch("[^\n]+")) do
          table.insert(items, profile)
        end
        local profile = rex.ui.pick { title = "Hermes profile", items = items }
        if profile == nil then return end
        rex.session.new_window {
          layout = rex.layout.block {
            flavor = "com.superlogical.terminal.shell",
            options = { cwd = home, command = { "hermes", "-p", profile } },
          },
        }
      end,
    }

    rex.bind("ctrl+alt+h", "hermes_profile")
  '';
in
{
  flake.modules.homeManager.desktop =
    { osConfig, ... }:
    {
      imports = [ inputs.rex.homeManagerModules.default ];

      programs.rex = {
        enable = true;
        # Every host here installs the xterm-rex terminfo entry, and this
        # repository keeps ssh configuration system-wide.
        sshGuard = false;
        config = initLua osConfig.networking.hostName;
      };

      # The personal server holds this account's sessions.
      services.rex.enable = true;
    };

  flake.modules.nixos.desktop.users.users.sylvester.linger = true;

  # Bachus has no home-manager; its server starts with the first connection and
  # linger keeps the sessions alive while nobody is logged in.
  flake.modules.nixos.bachus =
    { pkgs, ... }:
    {
      users.users.sylvester = {
        packages = [ (rexFor pkgs) ];
        linger = true;
      };
    };
}
