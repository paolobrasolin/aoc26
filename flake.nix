{
  # Uiua solutions to Advent of Code 2026, a track on the shared machinery of github:paolobrasolin/aoc (main):
  #   nix run .#d02p2           latest version of day 2 part 2
  #   nix run .#d02p2v1         an earlier version (d02p2/v1.ua)
  #   nix run .#all             every version of every part: name | answer | what's wrong, if anything
  #                             (vK--skip.ua versions aren't run)
  #   nix run .#golf            every version, not run: name | golf score | code
  #   nix run .#watch -- d02p2  rerun d02p2's latest version whenever a file in d02p2/ changes, stopping
  #                             a run that's still going, and any run after 10s (or N, given as -- d02p2 N)
  #   nix run .#fetch -- 3      download inputs/2026/03.txt (AOC_SESSION, the site's "session" cookie, comes from .env)
  #   nix run .#repl -- 2       Uiua REPL with I bound to inputs/2026/02.txt
  #   nix run .#uiua -- doc ⊗   the pinned uiua itself
  #   nix fmt .                 format with the pinned alejandra
  # A solution reads stdin, or inputs/2026/NN.txt (from the current directory) when stdin isn't a pipe or a file, or is empty.
  # Nix only sees files git knows about, so `git add -N` a new version before running it.

  inputs.aoc.url = "github:paolobrasolin/aoc";

  outputs = {aoc, ...}:
    aoc.lib.mkTrack {
      year = 2026;
      src = ./.;
      ext = "ua";
      scores.golf = aoc.lib.scores.golf;

      # A version is a Uiua program that starts with the input on the stack as a string
      # (with trailing \r and \n removed) and leaves the answer on top of the stack.
      # The golf score counts whitespace too, so the last version is written without any.
      # `uiua eval --stdin` puts stdin on the stack as a string; whatever the program leaves on the stack goes to stderr.
      # So a final &p line, after the version's code, prints the answer to stdout. $(<…) drops the file's final newline.
      run = {pkgs, ...}:
        pkgs.writeShellApplication {
          name = "run";
          runtimeInputs = [pkgs.uiua];
          text = ''
            exec uiua eval --stdin -- "$(<"$1")"$'\n&p'
          '';
        };

      packages = {
        pkgs,
        inputDir,
      }: {
        inherit (pkgs) uiua;

        # I is exactly the string a solution gets from stdin (trailing \r and \n removed); each line starts with an empty stack.
        repl = pkgs.writeShellApplication {
          name = "repl";
          runtimeInputs = [pkgs.uiua];
          text = ''
            day=$((10#$1))
            uiua repl <(printf '%s"${inputDir}/%02d.txt"\n' 'I ← ⍜⇌(▽\↥⊸(¬∊"\r\n")) &fras ' "$day")
          '';
        };
      };
    };
}
