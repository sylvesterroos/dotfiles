# Python client for the Hindsight memory API used by the Hermes plugin.
{ nix-update-script, pythonPackages }:
pythonPackages.buildPythonPackage rec {
  pname = "hindsight_client";
  version = "1.3.2";
  pyproject = true;

  src = pythonPackages.fetchPypi {
    inherit pname version;
    hash = "sha256-r3F9vIV/RyWvGBvbuViZOAPzKMcsItFI80bMcfnOczs=";
  };

  build-system = [ pythonPackages.hatchling ];

  dependencies = with pythonPackages; [
    aiohttp-retry
    aiohttp
    pydantic
    python-dateutil
    typing-extensions
    urllib3
    yarl
  ];
  pythonImportsCheck = [ "hindsight_client" ];

  passthru.updateScript = nix-update-script { extraArgs = [ "--flake" ]; };
}
