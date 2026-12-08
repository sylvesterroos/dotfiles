{
  flake.modules.homeManager.qmobiel-vpn =
    { pkgs, ... }:
    let
      profile = pkgs.writeText "qmobiel-vpn.xml" ''
        <forticlient_configuration>
          <vpn>
            <sslvpn>
              <options><enabled>1</enabled></options>
              <connections>
                <connection>
                  <name>Qmobiel</name>
                  <server>vpn.qmobiel.nl:10443</server>
                  <sso_enabled>1</sso_enabled>
                  <use_external_browser>1</use_external_browser>
                </connection>
              </connections>
            </sslvpn>
          </vpn>
        </forticlient_configuration>
      '';
    in
    {
      home.packages = [
        (pkgs.writeShellScriptBin "qmobiel-vpn" ''
          if [ "$#" -eq 0 ]; then
            exec forticlient-gui
          elif [ "$#" -eq 1 ] && [ "$1" = setup ]; then
            exec forticlient vpn import ${profile}
          fi
          printf 'Usage: qmobiel-vpn [setup]\n' >&2
          exit 2
        '')
      ];
    };
}
