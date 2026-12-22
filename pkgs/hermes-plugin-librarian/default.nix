# The librarian tools for Hermes: ref-aware reads of cached remote git
# repositories, packaged so Hermes finds them through the
# `hermes_agent.plugins` entry point once the package is on PYTHONPATH.
{
  git,
  pythonPackages,
}:
# Vendored: the source lives in this repository, so nothing upstream can
# update it. Drop the default updateScript buildPythonPackage attaches,
# which cannot work on a local src and fails the weekly update workflow.
(pythonPackages.buildPythonPackage {
  pname = "hermes-librarian";
  version = "0.1.0";
  pyproject = true;

  src = ./.;

  build-system = [ pythonPackages.setuptools ];

  nativeCheckInputs = [
    git
    pythonPackages.pytestCheckHook
  ];
}).overrideAttrs
  (old: {
    passthru = builtins.removeAttrs (old.passthru or { }) [ "updateScript" ];
  })
