{
  # Each puzzle part is its own flake, dNNpN/; its packages are solutions:
  #   nix run ./d01p1 < inputs/d01.txt
  #   nix run ./d01p2#other < inputs/d01.txt
  # This flake pins nixpkgs for them (they use lib.forAllSystems via `inputs.root.url = "path:.."`)
  # and provides `nix run .#fetch -- DAY`, which downloads inputs/dNN.txt.

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    {
      lib.forAllSystems =
        f: nixpkgs.lib.genAttrs nixpkgs.lib.systems.flakeExposed (system: f nixpkgs.legacyPackages.${system});

      packages = self.lib.forAllSystems (pkgs: {
        # nix run .#fetch -- 1   (AOC_SESSION = the site's "session" cookie, from .env)
        fetch = pkgs.writeShellApplication {
          name = "fetch";
          runtimeInputs = [ pkgs.curl ];
          text = ''
            curl --fail --silent --show-error --skip-existing --create-dirs \
              --output "inputs/d$(printf %02d "$1").txt" \
              --user-agent "aoc26 input fetcher (personal nix flake)" \
              --header @- <<<"Cookie: session=$AOC_SESSION" \
              "https://adventofcode.com/2026/day/$1/input"
          '';
        };
      });
    };
}
