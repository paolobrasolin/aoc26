{
  # Uiua solutions to Advent of Code 2026, all in this flake:
  #   nix run .#d02p2           latest version of day 2 part 2
  #   nix run .#d02p2v1         an earlier version (v1 is the oldest)
  #   nix run .#all             every version of every part: name | answer | golf score | code
  #   nix run .#pretty          each part's last version, not run: name | golf score | code
  #   nix run .#fetch -- 3      download inputs/d03.txt (AOC_SESSION, the site's "session" cookie, comes from .env)
  #   nix run .#repl -- 2       Uiua REPL with I bound to inputs/d02.txt
  #   nix run .#uiua -- doc ⊗   the pinned uiua itself
  #   nix fmt .                 format with the pinned alejandra
  # A solution reads piped stdin, or inputs/dNN.txt (from the current directory) when nothing is piped.

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    inherit (nixpkgs) lib;
    forAllSystems = f: lib.genAttrs lib.systems.flakeExposed (system: f nixpkgs.legacyPackages.${system});

    # Each part lists its versions, oldest first; the last one is the part's solution.
    # The golf score counts whitespace too, so the last version is written without any.
    # A version is a Uiua program that starts with the input on the stack as a string
    # (with trailing \r and \n removed) and leaves the answer on top of the stack.
    solutions = {
      d01p1 = [
        ''reduce multiply take 3 fall unwhere partition parse by ne @\n''
        ''/× ↙ 3 ⍖ °⊚ ⊜⋕ ⊸≠ @\n''
        ''/× ↙₃ ⍖ °⊚ ⊜⋕ ⊸≥ @0''
        ''/×↙₃⍖°⊚⊜⋕⊸≥@0''
      ];
      d01p2 = [
        ''reduce multiply take 3 rise add multiply MaxInt by eq 0 unwhere partition parse by ne @\n''
        ''/× ↙ 3 ⍏ + × MaxInt ⊸= 0 °⊚ ⊜⋕ ⊸≠ @\n''
        ''/× ↙ 3 ⍏ + × MaxInt ⊸= 0 °⊚ ⊜⋕ ⊸≥ @0''
        ''/× ↙ 3 ⍏ ◿∞ -₁ °⊚ ⊜⋕ ⊸≥ @0''
        ''/×↙₃⍏◿∞-₁°⊚⊜⋕⊸≥@0''
        ''/×↙₃⍏√-₁°⊚⊜⋕⊸≥@0''
        ''/×↙₃⊏⍏°▽⍆⊜⋕⊸≥@0''
      ];
      d02p1 = [
        ''reduce add under subtract__1 modulo__6 reduce subtract couple by (drop ¯1 join 0) indexin "roygbv"''
        ''/+ ⍜-₁ ◿₆ /- ⊟ ⊸(↘ ¯1 ⊂ 0) ⊗ "roygbv"''
        ''/+⍜-₁◿₆/-⊟⊸(↘¯1⊂0)⊗"roygbv"''
        ''/+⍜-₁◿₆⧈-⊂0⊗"roygbv"''
        ''+×₆/+⧈≤⊂0⟜⊣⊗"roygbv"''
        ''+×₆/+⧈≤⊂0⟜⊣⊗"roygb"''
        ''/+˜-6◿₆⧈-⊂0⊗"rvbgy"''
        ''/+-⤚◿6°\+⊗"rvbgy"''
      ];
      d02p2 = [
        ''reduce add under subtract__1 modulo__6 reduce subtract couple by (drop ¯1 join 0) modulo 6 add 1 reverse sort modulo 6 sort subtract 1 indexin "roygbv"''
        ''/+ ⍜-₁ ◿₆ /- ⊟ ⊸(↘ ¯1 ⊂ 0) ◿6+1⇌⍆◿6⍆-1 ⊗ "roygbv"''
        ''/+ ⍜-₁ ◿₆ /- ⊟ ⊸(↘ ¯1 ⊂ 0) ⇌ ⍆ ⍜-₁ ◿₆  ⊗ "roygbv"''
        ''/+ ⍜-₁ ◿₆ ˜-   ⊸(↘ ¯1 ⊂ 0)   ⍆         ⊗ "rvbgyo"''
        ''/+ ⍜-₁ ◿₆ ⧈˜-         ⊂ 0     ⍆         ⊗ "rvbgyo"''
        ''-⊃/↥(×₆⧻) ⊗ "rvbgyo"''
        ''-⊃/↥(×₆⧻)⊗"rvbgyo"''
        ''¯/↥-×₆⊸⧻⊗"rvbgyo"''
        ''¯/↥-×₆⊸⧻⊗"rvbgy"''
        ''-⊃/↥⧻▽6⊗"rvbgy"''
      ];
      d03p1 = [
        # ''/+♭=₄≡₂(/+♭)⊡(▽⊸≡(/=-⊃⊢⊣♭₋₁))♭₋₁˙⊞(⊞⊟)⧅<2⇡141⊜(=@#)⊸≠@\n'' # sluggish
        ''/+≡(/+=4≡(/+♭)⊡≡/⊞⊟⍉⊟⊸+⊙(♭₋₁⇡↯2)(⟜-))⊙⊙¤⊸(↘1⇡)⊸⧻⊜(=@#)⊸≠@\n''
        ''/+♭≡(/×≡⬚0↻⊙¤)⊙¤×¤⋯⇡4↘1⊸(⇡⧻)⊜(=@#)⊸≠@\n''
        ''/+♭≡(/×≡⬚0↻⊙¤×⋯⇡4)⊙¤⇡₁⊸⧻=@#⊜∘⊸≥@!''
      ];
      d03p2 = [
        ''/+≡(/+♭≡(/×≡⬚0↻⊙¤)⊙¤+⊙¤×¤(≡(⊟⊃(˜-1+)˜-°⊟)⋯⇡4)⇡⟜(×⋯⇡4))⊙¤⊸(⇡₁⧻)⊜(=@#)⊸≠@\n''
        ''/+≡(/+♭≡(/×≡⬚0↻⊙¤)⊙¤+⊙¤×¤(≡(⊟⊃(˜-1+)˜-°⊟)⋯⇡4)⇡⟜(×⋯⇡4))⊙¤⇡₁⊸⧻=@#⊜∘⊸≥@!''
        ''/+≡(/+≡(/+♭◌⍥⟜(⇌⍉×⊸⬚0↻)2)⊙¤⍉⊟⟜-⊸⇡)⊙¤⇡₁⊸⧻=@#⊜∘⊸≥@!''
      ];
      d04p1 = [
        ''/+⊜(+1˜⊗1≡(/×≡(≤1⧻◴▽⊸≠@?)⍉⬚@?↯⊂∞)⊙¤⊸(⇡₁⧻))⊸≥@!''
        ''/+⊜(⊙◌⍢+₁(/↥≡(>2⧻◴⊂@?)⍉⬚@?↯⊂∞)1)⊸≥@!''
        ''/+⊜(⊙◌⍢+₁(˜∊0◿)1/-⍉⊚⊞>⊸⌵-@a)⊸≥@!''
      ];
      d04p2 = [
        # ''(+1˜⊗1≡(/×≡(≤1⧻◴▽⊸≠@?)⍉⬚@?↯⊂∞)⊙¤⊸(⇡₁⧻))▽⊸≥@!'' # sluggish
        ''⊙◌⍢+₁(/↥≡(>2⧻◴⊂@?)⍉⬚@?↯⊂∞)1▽⊸≥@!''
        # ''⊙◌⍢+₁(˜∊0◿)1/-⍉⊚⊞>⊸⌵-@a▽⊸≥@!'' # sluggish
        ''⊙◌⍢+₁(˜∊0◿)1◴/-⍉⊚⊞>⊸⌵-@a▽⊸≥@!''
      ];
    };

    # d02p2 -> inputs/d02.txt
    inputOf = part: "inputs/d${builtins.substring 1 2 part}.txt";

    # `uiua eval --stdin` puts stdin on the stack as a string; whatever the program leaves on the stack goes to stderr.
    # So a final &p line, after the version's code, prints the answer to stdout.
    mkSolution = pkgs: part: code:
      pkgs.writeShellApplication {
        name = part;
        runtimeInputs = [pkgs.uiua];
        text = ''
          if [ -t 0 ]; then exec <${inputOf part}; fi
          exec uiua eval --stdin -- ${lib.escapeShellArg "${code}\n&p"}
        '';
      };

    # Shell function for all and pretty: golf CODE counts CODE's Unicode characters, whitespace included
    # (dropping UTF-8 continuation bytes leaves one byte per character).
    scoring = ''
      golf() { printf %s "$1" | LC_ALL=C tr -d '\200-\277' | wc -c; }
    '';
  in {
    packages = forAllSystems (
      pkgs: let
        # d02p2 = [ <v1> … <v5> ], one package per version
        built = lib.mapAttrs (part: map (mkSolution pkgs part)) solutions;
      in
        # d02p2v1 … d02p2v5, plus d02p2 = d02p2v5
        lib.concatMapAttrs (
          part: versions:
            lib.listToAttrs (lib.imap1 (i: lib.nameValuePair "${part}v${toString i}") versions)
            // {${part} = lib.last versions;}
        )
        built
        // {
          inherit (pkgs) uiua;

          # One row per version: name | answer | golf score | code
          all = pkgs.writeShellApplication {
            name = "all";
            runtimeInputs = [pkgs.coreutils pkgs.util-linux];
            text = ''
              ${scoring}
              row() { printf '%s\t%s\t%s\t%s\n' "$1" "$("$2" <"$3")" "$(golf "$4")" "$4"; }
              {
              ${lib.concatLines (lib.concatLists (lib.mapAttrsToList (part:
                lib.imap1 (i: code: "row ${part}v${toString i} ${lib.getExe (mkSolution pkgs part code)} ${inputOf part} ${lib.escapeShellArg code}"))
              solutions))}
              } | column -t -s $'\t' -o ' | ' -R 2,3
            '';
          };

          # One row per part, for its last version: name | golf score | code
          pretty = pkgs.writeShellApplication {
            name = "pretty";
            runtimeInputs = [pkgs.coreutils pkgs.util-linux];
            text = ''
              ${scoring}
              row() { printf '%s\t%s\t%s\n' "$1" "$(golf "$2")" "$2"; }
              {
              ${lib.concatLines (lib.mapAttrsToList (part: versions: "row ${part} ${lib.escapeShellArg (lib.last versions)}") solutions)}
              } | column -t -s $'\t' -o ' | ' -R 2
            '';
          };

          fetch = pkgs.writeShellApplication {
            name = "fetch";
            runtimeInputs = [pkgs.curl];
            text = ''
              day=$((10#$1))
              curl --fail --silent --show-error --skip-existing --create-dirs \
                --output "inputs/d$(printf %02d "$day").txt" \
                --user-agent "aoc26 input fetcher (personal nix flake)" \
                --header @- <<<"Cookie: session=$AOC_SESSION" \
                "https://adventofcode.com/2026/day/$day/input"
            '';
          };

          # I is exactly the string a solution gets from stdin (trailing \r and \n removed); -p keeps the stack between lines.
          repl = pkgs.writeShellApplication {
            name = "repl";
            runtimeInputs = [pkgs.uiua];
            text = ''
              day=$((10#$1))
              uiua repl -p <(printf '%s"inputs/d%02d.txt"\n' 'I ← ⍜⇌(▽\↥⊸(¬∊"\r\n")) &fras ' "$day")
            '';
          };
        }
    );

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
