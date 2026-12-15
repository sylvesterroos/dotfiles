# Custom packages, that can be defined similarly to ones from nixpkgs
# You can build them using 'nix build .#example'
pkgs: {
  # example = pkgs.callPackage ./example { };
  desktop-back-and-forth = pkgs.callPackage ./desktop-back-and-forth { };
  dbdelve = pkgs.callPackage ./dbdelve { };
  forticlient = pkgs.callPackage ./forticlient { };
  grill-me = pkgs.callPackage ./grill-me { };
  playkeeper = pkgs.callPackage ./playkeeper { };
  proton-drive-cli = pkgs.callPackage ./proton-drive-cli { };
  socratic-tutor = pkgs.callPackage ./socratic-tutor { };
  simplify-code = pkgs.callPackage ./simplify-code { };
  usgc-machine-report = pkgs.callPackage ./usgc-machine-report { };
  wine-icon = pkgs.callPackage ./wine-icon { };
  shader-wallpaper = pkgs.kdePackages.callPackage ./shader-wallpaper { };
  terraform-provider-netbird = pkgs.callPackage ./terraform-provider-netbird { };
  # Hermes builds these against its own interpreter; these attributes serve
  # builds and updates.
  hermes-plugin-hindsight = pkgs.callPackage ./hermes-plugin-hindsight {
    pythonPackages = pkgs.python3Packages;
  };
  hermes-plugin-homeassistant = pkgs.callPackage ./hermes-plugin-homeassistant {
    pythonPackages = pkgs.python3Packages;
  };
  hermes-plugin-librarian = pkgs.callPackage ./hermes-plugin-librarian {
    pythonPackages = pkgs.python3Packages;
  };
  hermes-plugin-pim = pkgs.callPackage ./hermes-plugin-pim {
    pythonPackages = pkgs.python3Packages;
  };
  hindsight-client = pkgs.callPackage ./hindsight-client {
    pythonPackages = pkgs.python3Packages;
  };
}
