# The socratic-tutor skill from janestreet/agent_skills.
# modules/llm-agents/llm-agents.nix links it into the shared agent skill root.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:

stdenvNoCC.mkDerivation {
  pname = "socratic-tutor";
  version = "0-unstable-2026-11-30";

  src = fetchFromGitHub {
    owner = "janestreet";
    repo = "agent_skills";
    rev = "45a7e47ad18b692e0df94df5619bc38b482f3d51";
    hash = "sha256-Pqx/s/QdyNF63jaYKomoSoYDZM/Sdl5+7g05GesJRSw=";
  };

  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -D --mode=0644 socratic-tutor/SKILL.md $out/share/socratic-tutor/SKILL.md
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--flake"
      "--version=branch"
    ];
  };

  meta = {
    description = "Socratic tutoring skill for coding agents";
    homepage = "https://github.com/janestreet/agent_skills";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
}
