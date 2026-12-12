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

      # CUPS offers network printers found over mDNS as dnssd:// queues that
      # print over IPP; without avahi only the snmp backend finds them and its
      # lpd:// URIs carry Brother hostnames that nothing resolves.
      services.avahi = {
        enable = true;
        nssmdns4 = true;
      };
    };
}
