{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  vpnOnly ? true,
  version ? "7.4.3.5411",
  url ? "https://filestore.fortinet.com/forticlient/downloads/forticlient_vpn_${version}_amd64.deb",
  hash ? "sha256-0sA2bey/C5B/vw2TBrisC3BdLZy063uUauBs5TiNTlo=",
}:

stdenv.mkDerivation {
  pname = if vpnOnly then "forticlient-vpn" else "forticlient";
  inherit version;

  src = fetchurl { inherit url hash; };

  nativeBuildInputs = [ dpkg ];

  unpackPhase = ''
    runHook preUnpack
    mkdir source
    dpkg-deb --fsys-tarfile "$src" | tar -x -C source --no-same-owner
    runHook postUnpack
  '';

  installPhase = ''
    runHook preInstall
    payload=source/opt/forticlient
    for executable in fctsched forticlient-cli fortitray gui/FortiClient; do
      test -x "$payload/$executable"
    done
    test -s "$payload/.config.db.init"
    mkdir -p "$out/opt"
    cp -a "$payload" "$out/opt/forticlient"
    runHook postInstall
  '';

  # Keep the vendor binaries byte-for-byte; the NixOS module provides an FHS runtime.
  dontFixup = true;

  meta = {
    description =
      if vpnOnly then
        "Fortinet FortiClient VPN-only for Linux"
      else
        "Full Fortinet FortiClient for Linux";
    homepage = "https://www.fortinet.com/support/product-downloads#vpn";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
