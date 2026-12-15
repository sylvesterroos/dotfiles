{
  flake.modules.homeManager.base =
    {
      config,
      lib,
      osConfig,
      pkgs,
      ...
    }:
    let

      # Bake the `devenv hook nu` output into the store so we don't regenerate it
      # on every shell startup. See https://devenv.sh/auto-activation/
      devenvHookNu = pkgs.runCommand "devenv-hook.nu" { nativeBuildInputs = [ pkgs.devenv ]; } ''
        devenv hook nu > $out
      '';

      # Static extern completions for installed packages. Adapted from ncc:
      # https://github.com/RGBCube/ncc/blob/70dc2cdb5a9761f05e222c2d9e979807da955945/modules/nushell/completions.mod.nix
      completionSources = pkgs.buildEnv {
        name = "nushell-completion-sources";
        paths = config.home.packages ++ osConfig.environment.systemPackages;
        extraOutputsToInstall = [
          "out"
          "man"
        ];
        pathsToLink = [
          "/bin"
          "/share/fish/vendor_completions.d"
          "/share/zsh/site-functions"
          "/share/man"
          "/share/nushell/vendor/autoload"
        ];
        ignoreCollisions = true;
      };

      nushellCompletions = pkgs.stdenvNoCC.mkDerivation {
        name = "nushell-completions.nu";

        PATH = lib.makeBinPath [
          pkgs.carapace
          pkgs.fish
          pkgs.zsh
          pkgs.mandoc
          pkgs.coreutils
        ];

        XDG_DATA_DIRS = "${completionSources}/share";
        FPATH = "${completionSources}/share/zsh/site-functions:${pkgs.zsh}/share/zsh/${pkgs.zsh.version}/functions";
        MANPATH = "${completionSources}/share/man";

        args = [ ];
        realBuilder = pkgs.writers.writeNu "generate-completions.nu" ''
          use std assert

          let scratch = $env.TMPDIR? | default (pwd)
          $env.HOME = $scratch
          $env.XDG_CONFIG_HOME = $scratch
          $env.XDG_CACHE_HOME = $scratch

          let excluded = do {
            let builtins = scope commands
            | each { get name | split row " " | first }

            let native = glob "${completionSources}/share/nushell/vendor/autoload/**/*.nu"
            | each --flatten { open --raw $in | parse --regex '(?m)^\s*(?:export\s+)?extern\s+"?(?<name>[^"\s\[]+)' | get name }

            [ ...$builtins ...$native ] | uniq
          }

          ls "${completionSources}/bin"
          | each { get name | path basename }
          | where { $in not-in $excluded }
          | sort
          | par-each --keep-order {|command|
            for source in [ carapace fish zsh man ] {
              try { generate completions $command --source $source }
              | if ($in | is-not-empty) { return $in }
            }

            let help = ^timeout --kill-after=1s 2s ("${completionSources}/bin" | path join $command) --help | complete
            if $help.exit_code == 0 and ($help.stdout | is-not-empty) {
              try { $help.stdout | generate completions $command --source help }
              | if ($in | is-not-empty) { return $in }
            }
          }
          | compact
          | str join "\n\n"
          | save $env.out

          assert (nu-check --debug $env.out)
        '';
      };
    in
    {
      programs.nushell = {
        enable = true;
        loadSessionVariables = true;

        configFile.source = ./config.nu;

        extraConfig = ''
          source ${nushellCompletions}

          ${builtins.readFile ./functions/gw.nu}

          source ${devenvHookNu}
        '';

        shellAliases = {
          vi = "hx";
          vim = "hx";
          nano = "hx";
        };
      };

      home.packages = with pkgs; [ nufmt ];

      # Completions
      programs.fish.enable = true;
      programs.carapace = {
        enable = true;
        enableNushellIntegration = true;
      };

      # Loaded from the user data autoload directory so it runs after the
      # system nh autoload wrapper and the fzf integration, which both wrap
      # the external completer.
      xdg.dataFile."nushell/vendor/autoload/completions.nu".source = ./completions.nu;

      xdg.configFile."topiary/languages.ncl".source = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/blindFS/topiary-nushell/main/languages.ncl";
        sha256 = "sha256-VX4peVa8RV/jgQWro5Supp7DRi5HBsnmU6ZaYAPf59s=";
      };

      xdg.configFile."topiary/queries/nu.scm".source = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/blindFS/topiary-nushell/main/queries/nu.scm";
        sha256 = "sha256-78UggUotcfH9IoZ5COISYYEPSL69SPdkQuNXi95CMJU=";
      };
    };
}
