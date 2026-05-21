{
  nixpkgs,
  flake-utils,
  treefmt-nix,
  ...
}:
{
  python ? null,
  pythonPackages ? null,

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
flake-utils.lib.eachDefaultSystem (
  system:
  let
    pkgs = nixpkgs.legacyPackages.${system};
    util = import ../util.nix;
    inherit (util) override;
    tryOverride = util.tryOverride overrides;

    pythonPkg = override python pkgs.python3;
    pyPkgs =
      if builtins.isNull pythonPackages then pythonPkg else pythonPkg.withPackages pythonPackages;

    fmtConfig = tryOverride "treefmt" {
      projectRootFile = "flake.nix";
      programs = override formatters {
        nixfmt.enable = true;
        mypy = {
          enable = true;
          package = pythonPkg.withPackages (
            p: [ p.mypy ] ++ (if builtins.isNull pythonPackages then [ ] else (pythonPackages p))
          );
        };
      };
      settings = override fmtSettings (
        util.fmtSettings [ "requirements.txt" ".mypy_cache/*" ] fmtExcludes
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
)
