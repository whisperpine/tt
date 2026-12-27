{
  description = "A Nix-flake-based Rust development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
    }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forEachSupportedSystem =
        f:
        nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            pkgs = import nixpkgs {
              inherit system;
              overlays = [
                rust-overlay.overlays.default
                self.overlays.default
              ];
            };
          }
        );
    in
    {
      overlays.default = final: prev: {
        # Rust stable toolchain used by ci jobs.
        rustToolchain-stable = prev.rust-bin.stable.latest.default.override {
          extensions = [ ];
          targets = [ ];
        };
        # Rust nightly toolchain used during development.
        rustToolchain-nightly = prev.rust-bin.nightly."2026-11-15".default.override {
          extensions = [ "rust-src" ];
          targets = [ ];
        };
      };

      devShells = forEachSupportedSystem (
        { pkgs }:
        {
          # the default dev environment
          default = pkgs.mkShellNoCC {
            # The Nix packages installed in the dev environment.
            packages = with pkgs; [
              # --- others --- #
              rumdl # markdown linter
              tombi # toml formatter and linter
              just # just a command runner
              typos # check typo issues
              git-cliff # generate changelog
              cocogitto # conventional commit toolkit
              zizmor # lint github actions
              prek # better pre-commit

              # --- rust --- #
              rustToolchain-nightly
              cargo-edit # managing cargo dependencies
              cargo-deny # linting dependencies
              bacon # background code checker

              # --- openapi --- #
              openapi-generator-cli # generate code based on OAS
              redocly # lint openapi and generate docs

              # --- postgres --- #
              postgresql_18 # for `psql` command
              sqlfluff # sql linter and formatter
              pgcli # an alternative to psql
            ];

            # The shell script executed when the environment is activated.
            shellHook = /* sh */ ''
              # Print the last modified date of "flake.lock".
              git log -1 --format="%cd" --date=format:"%Y-%m-%d" -- flake.lock |
                awk '{printf "\"flake.lock\" last modified on: %s", $1}' &&
                echo " ($((($(date +%s) - $(git log -1 --format="%ct" -- flake.lock)) / 86400)) days ago)"
              # Install git hooks managed by prek.
              prek install --quiet
            '';
          };

          # This dev environment is used in CI.
          # "nix develop .#gen"
          gen = pkgs.mkShellNoCC {
            # The Nix packages installed in the dev environment.
            packages = with pkgs; [
              rustToolchain-nightly
              openapi-generator-cli # generate code based on OAS
              redocly # lint openapi and generate docs
            ];
          };

          # This dev environment is used in CI ("nix develop .#cargo").
          cargo = pkgs.mkShellNoCC {
            packages = with pkgs; [
              rustToolchain-stable
            ];
          };
        }
      );
    };
}
