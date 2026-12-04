{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    flake-parts.url = "github:hercules-ci/flake-parts";
    devshell = {
      url = "github:numtide/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      imports = [ inputs.devshell.flakeModule ];
      perSystem =
        { pkgs, ... }:
        {
          devshells.default.packages = with pkgs; [
            treefmt
            nixfmt
            yamlfmt
            yamllint
            prettier
            markdownlint-cli2
            nushell
            pinact
            zizmor
          ];
        };
    };
}
