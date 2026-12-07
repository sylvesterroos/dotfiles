# Python client for the Hindsight memory API used by the Hermes plugin.
{ nix-update-script, pythonPackages }:
pythonPackages.buildPythonPackage rec {
  pname = "hindsight_client";
  version = "1.3.1";
  pyproject = true;

  src = pythonPackages.fetchPypi {
    inherit pname version;
    hash = "sha256-Ph2iPFDdgIGVuBUpKQB/iSCaVgcWyWdtqrHJsrleKMk=";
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
