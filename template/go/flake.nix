{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    flake-utils.url = "github:numtide/flake-utils";
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
      };
    };
    gomod2nix = {
      url = "github:nix-community/gomod2nix";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-utils.follows = "flake-utils";
      };
    };
    helper.url = "github:m-lima/nix-template";
  };

  outputs =
    {
      flake-utils,
      helper,
      ...
    }@inputs:
    let
      pname = builtins.abort "This project needs a pname";
      version = builtins.abort "this project needs a version";
      toml = builtins.abort "Execute gomod2nix to generate the `gomod2nix.toml` file";
    in
    flake-utils.lib.eachDefaultSystem (
      system: helper.lib.go.helper inputs system ./. { inherit pname version toml; }
    );
}
