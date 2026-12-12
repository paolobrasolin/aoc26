# Advent of Code

My [Advent of Code](https://adventofcode.com) solutions. Each `<year>/<lang>` branch holds one year in one language as a Nix flake; `main` holds the machinery they share.

## Running solutions

Solutions read the puzzle input from `inputs/<year>/<day>.txt` under the current directory. Inputs aren't committed, since Advent of Code asks people not to publish them, so download yours with the `session` cookie of adventofcode.com:

```sh
export AOC_SESSION=…
nix run github:paolobrasolin/aoc#fetch -- 2026 1    # writes inputs/2026/01.txt
```

Then, from the same directory, run any branch's solutions:

```sh
nix run github:paolobrasolin/aoc/2026/uiua#d01p2      # day 1 part 2
nix run github:paolobrasolin/aoc/2026/uiua#d01p2v1    # an earlier version of it
nix run github:paolobrasolin/aoc/2026/uiua#all        # every version, flagging any that fails or disagrees
```

Piped input takes precedence over the file: `nix run … < example.txt`. Every branch also has `.#watch` and `.#fetch`, and some add a REPL or scores like `.#golf`; each branch's `flake.nix` lists its commands at the top.

## Layout of a branch

- `dNNpN/vK.<ext>` is version K of day NN, part N, and the highest K is the part's solution. A version made of several files is a directory `dNNpN/vK/`.
- `vK--skip.<ext>` is a version too slow to run every time: `.#all` lists it without running it.
- `flake.nix` calls `lib.mkTrack` from `main` and adds only what's specific to the language.

## Adding a branch

Start an orphan branch `<year>/<lang>` with a `flake.nix` like this one, then run `nix flake lock`:

```nix
{
  inputs.aoc.url = "github:paolobrasolin/aoc";

  outputs = {aoc, ...}:
    aoc.lib.mkTrack {
      year = 2026;
      src = ./.;
      ext = "py";
      run = {pkgs, ...}:
        pkgs.writeShellApplication {
          name = "run";
          runtimeInputs = [pkgs.python3];
          text = ''exec python3 "$1"'';
        };
    };
}
```

The comments above `mkTrack` in `main`'s `flake.nix` describe the rest: a `build` step for compiled languages, files shared between versions, scores, and extra packages such as a REPL.
