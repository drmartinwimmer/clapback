{
  description = "Declarative CLI command builder and runner with clap-style derive macros and composition";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs =
    {
      nixpkgs,
      rust-overlay,
      flake-utils,
      ...
    }:
    flake-utils.lib.eachDefaultSystem (
      system:
      let
        overlays = [ (import rust-overlay) ];
        pkgs = import nixpkgs {
          inherit system overlays;
        };
        toolchain = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
        rustPlatform = pkgs.makeRustPlatform {
          cargo = toolchain;
          rustc = toolchain;
        };
        clapbackPackage = rustPlatform.buildRustPackage {
          pname = "clapback";
          version = "0.2.0";
          src = ./.;
          cargoLock.lockFile = ./Cargo.lock;
          installPhase = ''
            runHook preInstall
            mkdir -p $out/lib
            runHook postInstall
          '';
        };
        devShell = pkgs.mkShell {
          buildInputs = with pkgs; [
            toolchain
            cargo-audit
            taplo
            prettier
          ];
        };
      in
      {
        devShells.default = devShell;

        packages = {
          default = clapbackPackage;
          clapback = clapbackPackage;
        };

        checks = {
          inherit devShell;
          envrc =
            pkgs.runCommand "check-envrc"
              {
                nativeBuildInputs = with pkgs; [
                  shellcheck
                  toolchain
                  cargo-audit
                  taplo
                  prettier
                ];
              }
              ''
                shellcheck -s bash ${./.envrc}
                grep -q 'strict_env' ${./.envrc}
                grep -q 'watch_file rust-toolchain.toml' ${./.envrc}
                grep -q 'IN_NIX_SHELL' ${./.envrc}

                rustc --version
                cargo --version
                rustfmt --version
                cargo clippy --version
                cargo audit --version
                taplo --version
                prettier --version

                touch "$out"
              '';
        };
      }
    );
}
