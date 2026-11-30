# Python client for the Hindsight memory API used by the Hermes plugin.
{ nix-update-script, pythonPackages }:
pythonPackages.buildPythonPackage rec {
  pname = "hindsight_client";
  version = "1.3.0";
  pyproject = true;

  src = pythonPackages.fetchPypi {
    inherit pname version;
    hash = "sha256-5YiN2dzI1IqmJT2a/x/JtH9Lhd3wADwkpR8Nqz0ixvw=";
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
