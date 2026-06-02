{
  nixpkgs,
  treefmt-nix,
  ...
}:
system:
{
  python ? null,
  pythonPackages ? null,
  debugpy ? false,

  # Dependencies
  buildInputs ? pkgs: [ ],
  nativeBuildInputs ? pkgs: [ ],
  devPackages ? pkgs: [ ],

  # treeFmt
  formatters ? { },
  fmtSettings ? { },
  fmtExcludes ? [ ],

  # General
  overrides ? { },
}:
let
  pkgs = nixpkgs.legacyPackages.${system};
  util = import ../util.nix;
  inherit (util) override;
  tryOverride = util.tryOverride overrides;

  pythonPkg = override python pkgs.python3;
  pyPkgs =
    if debugpy then
      pythonPkg.withPackages (
        p: [ p.debugpy ] ++ (if builtins.isNull pythonPackages then [ ] else (pythonPackages p))
      )
    else if builtins.isNull pythonPackages then
      pythonPkg
    else
      pythonPkg.withPackages pythonPackages;

  fmtConfig =
    let
      programs = override formatters {
        nixfmt.enable = true;
        ruff-format.enable = true;
      };
    in
    tryOverride "treefmt" {
      inherit programs;
      projectRootFile = "flake.nix";
      settings = override fmtSettings (
        (util.fmtSettings [ "requirements.txt" ] fmtExcludes)
        // (
          if programs.ruff-format.enable or false then
            {
              formatter.ruff-format.options = [
                "--line-length"
                "100"
                "--config"
                "format.quote-style='single'"
              ];
            }
          else
            { }
        )
      );
    };

  treefmt = (treefmt-nix.lib.evalModule pkgs fmtConfig).config.build;
in
{
  formatter = treefmt.wrapper;
  devShells.default = pkgs.mkShell {
    packages = [
      pyPkgs
      pkgs.pyright
    ];
    buildInputs = buildInputs pkgs;
    nativeBuildInputs = nativeBuildInputs pkgs;

    shellHook = ''
      SOURCE_DATE_EPOCH=$(date +%s)

      if test ! -d .venv; then
        "${pyPkgs}/bin/python" -m venv .venv
      fi
      source ./.venv/bin/activate

      mkdir -p ./.venv/${pyPkgs.sitePackages}
      ln -sf ${pyPkgs}/${pyPkgs.sitePackages}/* ./.venv/${pyPkgs.sitePackages}/.
      export PYTHONPATH=$(pwd)/.venv/${pythonPkg.sitePackages}/:$PYTHONPATH

      if [ -f requirements.txt ]; then
        pip install -r requirements.txt
      fi
    '';
  };
}
