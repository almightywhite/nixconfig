{
  description = "Reproducible NixOS desktop configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, rust-overlay, ... }:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs {
        inherit system;
        overlays = [ rust-overlay.overlays.default ];
      };

      stingerRust = pkgs.rust-bin.stable."1.99.0".default.override {
        extensions = [ "rustfmt" ];
        targets = [ "wasm32-unknown-unknown" ];
      };

      cinnabarSource = pkgs.fetchgit {
        url = "https://github.com/cinnabar-mc/cinnabar.git";
        tag = "v0.4.1";
        leaveDotGit = true;
        # Keep the selected tag visible to git describe without fetching all upstream tags.
        postFetch = ''
          git -C "$out" update-ref refs/tags/v0.4.1 HEAD
          git -C "$out" describe --tags --exact-match HEAD
        '';
        hash = "sha256-eepMgY+cGnfN3yrYt/kJP2EjA7V/Kft0Uwj+AawPaew=";
      };
    in
    {
      devShells.${system}.stinger = pkgs.mkShell {
        packages = [
          stingerRust
          pkgs.git
          pkgs.bash
          pkgs.coreutils
          pkgs.stdenv.cc
        ];

        CINNABAR_SOURCE = "${cinnabarSource}";
        shellHook = ''
          stinger_cinnabar_source="''${XDG_CACHE_HOME:-$HOME/.cache}/stinger/cinnabar-v0.4.1"
          if [ ! -e "$stinger_cinnabar_source" ]; then
            mkdir -p "$(dirname "$stinger_cinnabar_source")"
            cp -a "${cinnabarSource}" "$stinger_cinnabar_source"
          fi

          cinnabar_tag="$(git -C "$stinger_cinnabar_source" describe --tags --exact-match HEAD 2>/dev/null || true)"
          if [ ! -d "$stinger_cinnabar_source/.git" ] || [ "$cinnabar_tag" != "v0.4.1" ]; then
            echo "CINNABAR_SOURCE cache is not a v0.4.1 checkout: $stinger_cinnabar_source" >&2
            exit 1
          fi

          chmod -R u+w "$stinger_cinnabar_source"
          export CINNABAR_SOURCE="$stinger_cinnabar_source"
        '';
      };

      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./hosts/nixos/configuration.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-backup";
            home-manager.users.alex = import ./home/alex.nix;
          }
        ];
      };
    };
}
