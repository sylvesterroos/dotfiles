{
  flake.modules.nixos.desktop =
    { pkgs, ... }:
    {
      services.printing = {
        enable = true;
        drivers = with pkgs; [ cups-brother-mfcl2800dw ];

        # nixpkgs follows services.avahi.enable here and cups-browsed then
        # creates a queue for every printer it discovers. Printers are added by
        # hand on this host.
        browsed.enable = false;
      };

      # plasmashell's tray Printers applet blocks its exit once CUPS goes
      # down, so every shutdown waited out the 40 s stop-sigterm timeout
      # for a SIGKILL (KDE bugs 527720, 528725). Ordering user@1000 after
      # CUPS stops the user session first, so plasmashell exits while
      # CUPS still runs; drop this when Plasma fixes the applet.
      systemd.services."user@1000" = {
        overrideStrategy = "asDropin";
        unitConfig.After = [
          "cups.service"
          "cups.socket"
        ];
      };

      # CUPS offers network printers found over mDNS as dnssd:// queues that
      # print over IPP; without avahi only the snmp backend finds them and its
      # lpd:// URIs carry Brother hostnames that nothing resolves.
      services.avahi = {
        enable = true;
        nssmdns4 = true;
      };
    };
}
