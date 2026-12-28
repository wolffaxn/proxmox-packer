{
  description = "proxmox-packer";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachSystem [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config = { allowUnfree = true; };
        };
      in
      {
        # for `nix develop`
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            git
            openssh
            openssl
            packer
            python3
          ];
        };
      }
    );
}
