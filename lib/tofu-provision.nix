# A systemd unit that applies an OpenTofu configuration on every switch. State
# lives in /var/lib/<name>; each credential is exported under its own name.
{
  pkgs,
  name,
  description,
  plugins,
  configuration,
  credentials,
  replaceProviders ? { },
}:
{
  inherit description;
  wantedBy = [ "multi-user.target" ];
  path = [ (pkgs.opentofu.withPlugins plugins) ];
  script = ''
    ${pkgs.lib.concatMapStrings (variable: ''
      ${variable}=$(< "$CREDENTIALS_DIRECTORY/${variable}")
      export ${variable}
    '') (builtins.attrNames credentials)}
    ln -sf ${pkgs.writeText "main.tf.json" (builtins.toJSON configuration)} main.tf.json
    ${pkgs.lib.concatStrings (
      pkgs.lib.mapAttrsToList (from: to: ''
        if [ -f terraform.tfstate ]; then
          tofu state replace-provider -auto-approve -lock-timeout=30s ${pkgs.lib.escapeShellArg from} ${pkgs.lib.escapeShellArg to}
        fi
      '') replaceProviders
    )}
    if ! tofu init -input=false -upgrade; then
      rm -rf .terraform .terraform.lock.hcl
      tofu init -input=false -upgrade
    fi
    tofu apply -input=false -auto-approve
  '';
  serviceConfig = {
    Type = "oneshot";
    RemainAfterExit = true;
    StateDirectory = name;
    StateDirectoryMode = "0700";
    WorkingDirectory = "/var/lib/${name}";
    LoadCredential = pkgs.lib.mapAttrsToList (variable: path: "${variable}:${path}") credentials;
    Restart = "on-failure";
    RestartSec = 30;
  };
}
