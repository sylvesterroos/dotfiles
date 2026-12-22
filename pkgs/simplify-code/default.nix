# The simplify-code skill from NousResearch/hermes-agent, which ships it in its base
# skill set. modules/llm-agents/llm-agents.nix copies it into the shared agent skill root.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:

stdenvNoCC.mkDerivation {
  pname = "simplify-code";
  version = "1.0.4";

  src = fetchFromGitHub {
    owner = "NousResearch";
    repo = "hermes-agent";
    rev = "v1.0.4";
    hash = "sha256-+nMQaz8QX5fsDquer7iZLQ53M09ZlkL/3ZqfyAbo1fY=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -D --mode=0644 skills/software-development/simplify-code/SKILL.md $out/share/simplify-code/SKILL.md
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [ "--flake" ];
  };

  meta = {
    description = "Parallel review and cleanup skill for coding agents";
    homepage = "https://github.com/NousResearch/hermes-agent";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
