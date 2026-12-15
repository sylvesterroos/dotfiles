{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  nix-update-script,
  dbus,
  fontconfig,
  freetype,
  libglvnd,
  libx11,
  libxcb,
  libxkbcommon,
  unixodbc,
  vulkan-loader,
  wayland,
}:

let
  version = "0.8.1";

  runtimeLibs = [
    dbus
    fontconfig
    freetype
    libglvnd
    libx11
    libxcb
    libxkbcommon
    unixodbc
    vulkan-loader
    wayland
  ];
in
stdenv.mkDerivation {
  pname = "dbdelve";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ShayanAbbas1/dbdelve/releases/download/v${version}/dbdelve-${version}-linux-x86_64.tar.gz";
    hash = "sha256-H4OoCpRFTfYx/sZb32/Bfk3Av56TvnhVKpXsTsp7U20=";
  };

  dontBuild = true;

  nativeBuildInputs = [ autoPatchelfHook ];

  buildInputs = [ stdenv.cc.cc.lib ] ++ runtimeLibs;

  installPhase = ''
    runHook preInstall

    install -Dm755 dbdelve "$out/libexec/dbdelve/dbdelve"
    install -Dm755 plugins/odbc/bin/dbdelve-odbc "$out/libexec/dbdelve/plugins/odbc/bin/dbdelve-odbc"
    install -Dm644 plugins/odbc/dbdelve-plugin.toml "$out/libexec/dbdelve/plugins/odbc/dbdelve-plugin.toml"
    install -Dm644 dbdelve.desktop "$out/share/applications/dbdelve.desktop"
    for size in 16 32 64 128 256 512; do
      install -Dm644 "icons/dbdelve-$size.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/dbdelve.png"
    done
    install -Dm644 LICENSE NOTICES.md -t "$out/share/doc/dbdelve"
    cp -R licenses "$out/share/doc/dbdelve/"

    # /proc/self/exe resolves the symlink, so plugin discovery finds libexec/plugins.
    mkdir -p "$out/bin"
    ln -s ../libexec/dbdelve/dbdelve "$out/bin/dbdelve"

    runHook postInstall
  '';

  runtimeDependencies = runtimeLibs;

  appendRunpaths = [ "/run/opengl-driver/lib" ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--flake" ]; };

  meta = {
    description = "Fast, native, multi-engine database client";
    homepage = "https://dbdelve.github.io/";
    license = lib.licenses.gpl3Only;
    mainProgram = "dbdelve";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    maintainers = [ ];
  };
}
