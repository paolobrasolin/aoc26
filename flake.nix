{
  # Picat solutions to Advent of Code 2026, a track on the shared machinery of github:paolobrasolin/aoc (main):
  #   nix run .#d02p2           latest version of day 2 part 2
  #   nix run .#d02p2v1         an earlier version (d02p2/v1.pi)
  #   nix run .#all             every version of every part: name | answer | what's wrong, if anything
  #                             (vK--skip.pi versions aren't run)
  #   nix run .#watch -- d02p2  rerun d02p2's latest version whenever a file in d02p2/ changes, stopping
  #                             a run that's still going, and any run after 10s (or N, given as -- d02p2 N)
  #   nix run .#fetch -- 3      download inputs/2026/03.txt (AOC_SESSION, the site's "session" cookie, comes from .env)
  #   nix run .#repl -- 2       Picat toplevel where i() is the lines of inputs/2026/02.txt
  #   nix run .#picat -- x.pi   the pinned picat itself
  #   nix fmt .                 format with the pinned alejandra
  # A solution reads stdin, or inputs/2026/NN.txt (from the current directory) when stdin isn't a pipe or a file, or is empty.
  # Nix only sees files git knows about, so `git add -N` a new version before running it.

  inputs.aoc.url = "github:paolobrasolin/aoc";

  outputs = {aoc, ...}: let
    # nixpkgs' picat doesn't build on macOS: its makefile calls /usr/bin/gcc and /usr/bin/g++, which the Nix build can't use.
    picatFor = pkgs:
      if pkgs.stdenv.hostPlatform.isDarwin
      then
        pkgs.picat.overrideAttrs (old: {
          postPatch =
            (old.postPatch or "")
            + ''
              substituteInPlace emu/Makefile.mac64 --replace-fail /usr/bin/gcc cc --replace-fail /usr/bin/g++ c++
            '';
        })
      else pkgs.picat;
  in
    aoc.lib.mkTrack {
      year = 2026;
      src = ./.;
      ext = "pi";

      # A version is a Picat program whose main reads the input from stdin (e.g. with read_file_lines())
      # and prints the answer.
      run = {pkgs, ...}:
        pkgs.writeShellApplication {
          name = "run";
          runtimeInputs = [(picatFor pkgs)];
          text = ''exec picat "$1"'';
        };

      packages = {
        pkgs,
        inputDir,
      }: {
        picat = picatFor pkgs;

        # i() is the day's input as a list of lines, which is what read_file_lines() gives a solution.
        # Toplevel bindings don't outlive a query, hence a function rather than a variable.
        # cl("d02p2/v1.pi") loads a version too, so its functions can be called from the toplevel.
        # picat has no flag for "load a file, then stay interactive", so -g calls its (internal) toplevel directly.
        # Given a file, picat drops its own line editor, so rlwrap provides editing and history (~/.picat_history).
        repl = let
          prelude = pkgs.writeText "repl.pi" ''
            import os.
            i() = read_file_lines(getenv("AOC_INPUT")).
          '';
        in
          pkgs.writeShellApplication {
            name = "repl";
            runtimeInputs = [(picatFor pkgs) pkgs.rlwrap];
            text = ''
              AOC_INPUT=$(printf '${inputDir}/%02d.txt' "$((10#$1))") exec rlwrap picat -g "bp.'\$picat_top_level'([])" ${prelude}
            '';
          };
      };
    };
}
