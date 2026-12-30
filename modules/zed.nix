{ inputs, ... }:
{
  flake.modules.homeManager.desktop =
    { pkgs, lib, ... }:
    let
      nib = inputs.nib.packages.${pkgs.stdenv.hostPlatform.system};
    in
    {
      programs.zed-editor.enable = true;

      home.sessionVariables = {
        VISUAL = lib.getExe pkgs.zed-editor;
        GIT_EDITOR = "${lib.getExe pkgs.zed-editor} --wait";
      };

      home.packages = [
        pkgs.bubblewrap
        nib.default
        (pkgs.writeShellScriptBin "zed" ''
          exec ${lib.getExe pkgs.zed-editor} "$@"
        '')
      ];

      # A symlinked dev extension with a prebuilt extension.wasm; Zed indexes
      # it on startup and picks up target changes through installed/.
      xdg.dataFile."zed/extensions/installed/nib".source = nib.zed-extension;
    };
}
