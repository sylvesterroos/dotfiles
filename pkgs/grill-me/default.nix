# The grill-me skill from NousResearch/hermes-agent, which ships it as an optional
# skill. modules/llm-agents.nix links it into the shared agent skill root.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:

stdenvNoCC.mkDerivation {
  pname = "grill-me";
  version = "0.23.0";

  src = fetchFromGitHub {
    owner = "NousResearch";
    repo = "hermes-agent";
    rev = "v0.23.0";
    hash = "sha256-PzkocTi9jbkuht4cvpmXu/hTIAUNtE/xyivPoncNq8Y=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -D --mode=0644 optional-skills/software-development/grill-me/SKILL.md $out/share/grill-me/SKILL.md
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--flake" ];
  };

  meta = {
    description = "Adversarial plan interview skill for coding agents";
    homepage = "https://github.com/NousResearch/hermes-agent";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
