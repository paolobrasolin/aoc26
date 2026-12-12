{
  # Shared machinery for my Advent of Code solutions. Each <year>/<language> branch is a track,
  # whose flake calls lib.mkTrack (below) and adds only what's specific to its language:
  #   nix run github:paolobrasolin/aoc#fetch -- 2026 3      download inputs/2026/03.txt
  #   nix run github:paolobrasolin/aoc/2026/uiua#d01p2v1    run a solution on inputs/2026/01.txt, or on piped stdin
  #   nix fmt .                                            format with the pinned alejandra
  # Inputs live in inputs/<year>/<day>.txt under the current directory, wherever solutions are run from.
  # Fetching needs AOC_SESSION, the site's "session" cookie (here direnv loads it from .env).

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    inherit (nixpkgs) lib;
    forAllSystems = f: lib.genAttrs lib.systems.flakeExposed (system: f nixpkgs.legacyPackages.${system});

    # fetch YEAR DAY downloads inputs/YEAR/DD.txt; with the year given here, it's fetch DAY.
    mkFetch = pkgs: year:
      pkgs.writeShellApplication {
        name = "fetch";
        runtimeInputs = [pkgs.curl];
        text = ''
          ${
            if year == null
            then "year=\${1:?usage: fetch YEAR DAY}; shift"
            else "year=${toString year}"
          }
          day=$((10#''${1:?usage: fetch ${lib.optionalString (year == null) "YEAR "}DAY}))
          curl --fail --silent --show-error --skip-existing --create-dirs \
            --output "inputs/$year/$(printf %02d "$day").txt" \
            --user-agent "aoc input fetcher (personal nix flake)" \
            --header @- <<<"Cookie: session=''${AOC_SESSION:?set AOC_SESSION to the session cookie of adventofcode.com}" \
            "https://adventofcode.com/$year/day/$day/input"
        '';
      };

    # A track's flake is
    #   outputs = {aoc, ...}: aoc.lib.mkTrack { year = 2026; src = ./.; ext = "pi"; run = …; };
    # where
    #   year      is the puzzles' year
    #   src       is the track's root: a directory dNNpN/ per part, holding its versions vK.<ext>
    #   ext       is the versions' file extension
    #   run       {pkgs, inputDir}: a program that runs the version file given as its argument on the input
    #             on its stdin, and prints the answer
    #   golf      adds .#golf (default false)
    #   packages  {pkgs, inputDir}: extra packages, like the interpreter and a REPL
    # and inputDir is where the year's inputs are ("inputs/2026", under the current directory).
    # The highest K is the part's solution. A version too slow to run every time is named vK--skip.<ext>:
    # it keeps its package, but .#all doesn't run it. The track gets the packages
    #   dNNpN, dNNpNvK  a part's last version, and each version; they read piped stdin, or the day's input
    #                   when nothing is piped
    #   all             every version of every part: name | answer
    #   watch           watch -- dNNpN[vK] [SECONDS]: rerun a part's latest version (or the given one) whenever
    #                   a file in dNNpN/ changes, stopping a run that's still going, and any run after 10s
    #   fetch           fetch -- DAY, downloads the day's input
    #   golf            every version, not run: name | golf score | code
    # plus the extra packages, and alejandra as the formatter.
    mkTrack = {
      year,
      src,
      ext,
      run,
      golf ? false,
      packages ? _: {},
    }: let
      inputDir = "inputs/${toString year}";

      # d02p2 -> inputs/2026/02.txt
      inputOf = part: "${inputDir}/${builtins.substring 1 2 part}.txt";

      # d02p2/{v1,v2--skip,v5}.pi -> { d02p2 = [{n = 1; skip = false; file = "v1.pi";} …]; }
      versionsOf = part:
        lib.sort (a: b: a.n < b.n) (lib.concatMap (
          file: let
            m = builtins.match "v([1-9][0-9]*)(--skip)?\\.${lib.escapeRegex ext}" file;
          in
            lib.optional (m != null) {
              n = lib.toInt (lib.elemAt m 0);
              skip = lib.elemAt m 1 != null;
              inherit file;
            }
        ) (lib.attrNames (builtins.readDir (src + "/${part}"))));
      solutions = lib.filterAttrs (_: versions: versions != []) (
        lib.mapAttrs (part: _: versionsOf part) (
          lib.filterAttrs (name: type: type == "directory" && builtins.match "d[0-9]{2}p[12]" name != null) (builtins.readDir src)
        )
      );

      # d02p2, v1.pi -> /nix/store/…-d02p2/v1.pi (the whole part goes to the store, so a version can use its neighbours)
      fileOf = part: version: "${src + "/${part}"}/${version.file}";
    in {
      packages = forAllSystems (
        pkgs: let
          runner = lib.getExe (run {inherit pkgs inputDir;});

          mkSolution = part: version:
            pkgs.writeShellApplication {
              name = part;
              text = ''
                if [ -t 0 ]; then exec <${inputOf part}; fi
                exec ${runner} ${fileOf part version}
              '';
            };

          # d02p2 with versions 1, 2, 5 -> d02p2v1, d02p2v2, d02p2v5, plus d02p2 = d02p2v5
          solutionPackages =
            lib.concatMapAttrs (
              part: versions:
                lib.listToAttrs (map (v: lib.nameValuePair "${part}v${toString v.n}" (mkSolution part v)) versions)
                // {${part} = mkSolution part (lib.last versions);}
            )
            solutions;

          # One line per version, the shell command ROW name part version gives
          table = row: lib.concatLines (lib.concatLists (lib.mapAttrsToList (part: map (v: row "${part}v${toString v.n}" part v)) solutions));

          # One row per version: name | answer (the answer of a --skip version is "skipped")
          all = pkgs.writeShellApplication {
            name = "all";
            runtimeInputs = [pkgs.util-linux];
            text = ''
              row() { printf '%s\t%s\n' "$1" "$("$2" <"$3")"; }
              skipped() { printf '%s\tskipped\n' "$1"; }
              {
                :
              ${table (name: part: v:
                if v.skip
                then "skipped ${name}"
                else "row ${name} ${lib.getExe (mkSolution part v)} ${inputOf part}")}
              } | column -t -s $'\t' -o ' | ' -R 2
            '';
          };

          # One row per version, not run: name | golf score | code. The score counts the code's Unicode characters,
          # whitespace included (dropping UTF-8 continuation bytes leaves one byte per character); $(<…) drops the
          # file's final newline, which isn't code.
          golfTable = pkgs.writeShellApplication {
            name = "golf";
            runtimeInputs = [pkgs.coreutils pkgs.util-linux];
            text = ''
              row() { code=$(<"$2"); printf '%s\t%s\t%s\n' "$1" "$(printf %s "$code" | LC_ALL=C tr -d '\200-\277' | wc -c)" "$code"; }
              {
                :
              ${table (name: part: v: "row ${name} ${fileOf part v}")}
              } | column -t -s $'\t' -o ' | ' -R 2
            '';
          };

          # Each run calls the runner on the working-tree file directly: nix run would re-evaluate the flake after every edit (~2s).
          # So run-once picks the latest version itself (no `git add -N` needed) and prints which file it ran.
          # entr -r (stop a run on change) gives the rerun /dev/null as stdin, so run-once passes the input explicitly.
          # entr -d exits with status 2 when a file is added to the directory, so a new version gets watched too.
          watch = let
            run-once = pkgs.writeShellApplication {
              name = "run-once";
              runtimeInputs = [pkgs.coreutils pkgs.gnugrep];
              text = ''
                part=$1
                if [ "''${#part}" -gt 5 ]; then
                  file=''${part:0:5}/''${part:5}.${ext}
                  if [ ! -e "$file" ]; then file=''${part:0:5}/''${part:5}--skip.${ext}; fi
                else
                  file=$(printf '%s\n' "$part"/v*.${ext} | grep -E '/v[1-9][0-9]*(--skip)?\.${ext}$' | sort -V | tail -n 1)
                fi
                echo "$file"
                exec timeout --foreground --verbose "$2" ${runner} "$file" <"${inputDir}/''${part:1:2}.txt"
              '';
            };
          in
            pkgs.writeShellApplication {
              name = "watch";
              runtimeInputs = [pkgs.entr];
              text = ''
                part=''${1:?usage: watch dNNpN[vK] [SECONDS]}
                status=2
                while [ "$status" -eq 2 ]; do
                  status=0
                  find "''${part:0:5}" -type f | entr -cdr ${lib.getExe run-once} "$part" "''${2:-10}" || status=$?
                done
              '';
            };
        in
          solutionPackages
          // {
            inherit all watch;
            fetch = mkFetch pkgs year;
          }
          // lib.optionalAttrs golf {golf = golfTable;}
          // packages {inherit pkgs inputDir;}
      );

      formatter = forAllSystems (pkgs: pkgs.alejandra);
    };
  in {
    lib = {inherit mkTrack;};

    packages = forAllSystems (pkgs: {fetch = mkFetch pkgs null;});

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
