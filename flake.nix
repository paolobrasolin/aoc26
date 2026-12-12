{
  # Shared machinery for my Advent of Code solutions. Each <year>/<language> branch is a track,
  # whose flake calls lib.mkTrack (below) and adds only what's specific to its language:
  #   nix run github:paolobrasolin/aoc#fetch -- 2026 3      download inputs/2026/03.txt
  #   nix run github:paolobrasolin/aoc/2026/uiua#d01p2v1    run a solution on stdin, or on inputs/2026/01.txt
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

    # Ready-made scores for mkTrack's `scores`.
    scores = {
      # golf: the source's Unicode characters, whitespace included, then the source itself. Dropping UTF-8
      # continuation bytes leaves one byte per character; $(<…) drops the file's final newline, which isn't code.
      golf = {pkgs, ...}:
        pkgs.writeShellApplication {
          name = "golf";
          runtimeInputs = [pkgs.coreutils];
          text = ''
            code=$(<"$1")
            printf '%s\t%s\n' "$(printf %s "$code" | LC_ALL=C tr -d '\200-\277' | wc -c)" "$code"
          '';
        };

      # size: the artifact's size in bytes.
      size = {pkgs, ...}:
        pkgs.writeShellApplication {
          name = "size";
          runtimeInputs = [pkgs.coreutils];
          text = ''wc -c <"$2"'';
        };
    };

    # A track's flake is
    #   outputs = {aoc, ...}: aoc.lib.mkTrack { year = 2026; src = ./.; ext = "pi"; run = …; };
    #
    # Its versions live in src as dNNpN/vK.<ext>, or as directories dNNpN/vK/ for versions made of several files.
    # The highest K is the part's solution. A version too slow to run every time is named vK--skip.<ext> (or
    # vK--skip/): it keeps its package, but .#all doesn't run it. A version sees its part's directory and the paths
    # listed in `shared` (e.g. ["lib" "Cargo.lock"]), at their places under src; editing a part rebuilds only its
    # versions, editing a shared path rebuilds them all.
    #
    # Each hook is a function of {pkgs, inputDir} that returns a program; inputDir is where the year's inputs are
    # ("inputs/2026", under the current directory).
    #   run       run ARTIFACT: runs a version on the input on its stdin, and prints the answer on its stdout.
    #   build     build SRC VERSION OUT (optional): turns the version at SRC/VERSION (e.g. ./d01p2/v1.rs) into
    #             the artifact OUT, a file or a directory. It runs in the Nix sandbox (offline, no HOME, SRC in the
    #             store), and for .#watch in the working tree (SRC is .), so it must write only to OUT and to temporary
    #             files. Without it, a version's artifact is the version itself.
    #   scores    { NAME = hook; } (optional): each makes .#NAME, a table of every version; its program, given SOURCE
    #             ARTIFACT RUN INPUT, prints the version's tab-separated columns. lib.scores has ready-made ones.
    #   packages  (optional) returns extra packages, like the interpreter and a REPL.
    #
    # The track gets the packages
    #   dNNpN, dNNpNvK  a part's last version, and each version. They read the input from stdin, or from the day's
    #                   input file when stdin isn't a pipe or a file, or is empty (a terminal, </dev/null, a script).
    #   all             all -- [SECONDS]: runs every version for at most 10s (or SECONDS): name | answer | what's
    #                   wrong, if it failed, timed out, or disagrees with most of its part. Exits 1 if any did.
    #   watch           watch -- dNNpN[vK] [SECONDS]: builds and runs a part's latest version (or the given one)
    #                   whenever a file in dNNpN/ or a shared path changes, stopping a run that's still going, and any
    #                   run after 10s (or SECONDS)
    #   fetch           fetch -- DAY downloads the day's input
    #   NAME            for each score
    # plus the extra packages, and alejandra as the formatter.
    mkTrack = {
      year,
      src,
      ext,
      run,
      build ? null,
      shared ? [],
      scores ? {},
      packages ? _: {},
    }: let
      inputDir = "inputs/${toString year}";

      # d02p2 -> inputs/2026/02.txt
      inputOf = part: "${inputDir}/${builtins.substring 1 2 part}.txt";

      # d02p2/{v1.pi,v2--skip.pi,v5/} -> { d02p2 = [{n = 1; skip = false; path = "d02p2/v1.pi";} …]; }
      # A file needs the extension, a directory mustn't have it.
      versionsOf = part:
        lib.sort (a: b: a.n < b.n) (lib.concatLists (lib.mapAttrsToList (
          name: type: let
            m = builtins.match "v([1-9][0-9]*)(--skip)?(\\.${lib.escapeRegex ext})?" name;
          in
            lib.optional (m != null && (type == "directory") == (lib.elemAt m 2 == null)) {
              n = lib.toInt (lib.elemAt m 0);
              skip = lib.elemAt m 1 != null;
              path = "${part}/${name}";
            }
        ) (builtins.readDir (src + "/${part}"))));
      solutions = lib.filterAttrs (_: versions: versions != []) (
        lib.mapAttrs (part: _: versionsOf part) (
          lib.filterAttrs (name: type: type == "directory" && builtins.match "d[0-9]{2}p[12]" name != null) (builtins.readDir src)
        )
      );

      # d02p2 -> the store copy of src with only d02p2/ and the shared paths
      sourceOf = part:
        builtins.path {
          name = "${part}-source";
          path = src;
          filter = path: type: let
            rel = lib.removePrefix "${toString src}/" (toString path);
          in
            lib.any (keep: rel == keep || lib.hasPrefix "${keep}/" rel || lib.hasPrefix "${rel}/" keep) ([part] ++ shared);
        };
    in {
      packages = forAllSystems (
        pkgs: let
          hookArgs = {inherit pkgs inputDir;};
          runner = lib.getExe (run hookArgs);
          builder = lib.getExe (build hookArgs);

          sourceFile = part: v: "${sourceOf part}/${v.path}";
          artifactOf = part: v:
            if build == null
            then sourceFile part v
            else pkgs.runCommandLocal "${part}v${toString v.n}" {} ''${builder} ${sourceOf part} ${v.path} "$out"'';

          # The input: stdin when it's a pipe or a file with something in it (no puzzle input is empty); otherwise
          # (a terminal, /dev/null, an empty pipe, a socket a caller holds open, no stdin) the day's input file.
          mkSolution = part: v:
            pkgs.writeShellApplication {
              name = part;
              runtimeInputs = [pkgs.coreutils];
              text = ''
                input=${inputOf part}
                if [ -p /dev/stdin ] || [ -f /dev/stdin ]; then
                  piped=$(mktemp)
                  cat >"$piped"
                  if [ -s "$piped" ]; then input=$piped; fi
                fi
                if [ ! -f "$input" ]; then
                  echo "no input on stdin, and no $input here: the track's .#fetch -- ${toString (lib.toIntBase10 (builtins.substring 1 2 part))} downloads it" >&2
                  exit 1
                fi
                exec <"$input"
                if [ -n "''${piped:-}" ]; then rm -f "$piped"; fi
                exec ${runner} ${artifactOf part v}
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

          # Runs every version into a list of name, part, outcome (ok, skipped, timeout, error), answer; then shows
          # each version's answer, noting what's wrong: an error (its stderr follows the table), a timeout, or an
          # answer that differs from the one most of its part's versions agree on (on a tie, the one reached first).
          all = pkgs.writeShellApplication {
            name = "all";
            runtimeInputs = [pkgs.coreutils pkgs.gawk pkgs.util-linux];
            excludeShellChecks = ["SC2329"]; # row or skipped is unused when a track has no such versions
            text = ''
              limit=''${1:-10}
              tmp=$(mktemp -d)
              trap 'rm -rf "$tmp"' EXIT
              touch "$tmp/results" "$tmp/errors"
              row() {
                local status=0 answer
                answer=$(timeout "$limit" "$3" 2>"$tmp/stderr" <"$4") || status=$?
                answer=''${answer//[$'\t\n']/ }
                case $status in
                  0) printf '%s\t%s\tok\t%s\n' "$1" "$2" "$answer" ;;
                  124) printf '%s\t%s\ttimeout\tover %ss\n' "$1" "$2" "$limit" ;;
                  *)
                    printf '%s\t%s\terror\texit %s\n' "$1" "$2" "$status"
                    { echo "$1:"; sed 's/^/  /' "$tmp/stderr"; } >>"$tmp/errors"
                    ;;
                esac >>"$tmp/results"
              }
              skipped() { printf '%s\t%s\tskipped\t\n' "$1" "$2" >>"$tmp/results"; }
              ${table (name: part: v:
                if v.skip
                then "skipped ${name} ${part}"
                else "row ${name} ${part} ${lib.getExe (mkSolution part v)} ${inputOf part}")}
              status=0
              awk -F '\t' -v OFS='\t' '
                NR == FNR && $3 == "ok" {
                  if (!(($2, $4) in first)) first[$2, $4] = $1
                  if (++count[$2, $4] > most[$2]) { most[$2] = count[$2, $4]; agreed[$2] = $4 }
                }
                NR == FNR { next }
                $3 == "ok" && $4 != agreed[$2] { print $1, $4, "differs from " first[$2, agreed[$2]]; wrong = 1; next }
                $3 == "ok" || $3 == "skipped" { print $1, ($3 == "ok" ? $4 : "skipped"); next }
                { print $1, $3, $4; wrong = 1 }
                END { exit wrong }
              ' "$tmp/results" "$tmp/results" | column -t -s $'\t' -o ' | ' -R 2 | sed 's/ | *$//' || status=$?
              if [ -s "$tmp/errors" ]; then echo; cat "$tmp/errors"; fi
              exit "$status"
            '';
          };

          # .#NAME for each score: name | the score's columns
          scoreTables = lib.mapAttrs (name: hook:
            pkgs.writeShellApplication {
              inherit name;
              runtimeInputs = [pkgs.util-linux];
              excludeShellChecks = ["SC2329"]; # row is unused when a track has no versions yet
              text = ''
                row() { printf '%s\t%s\n' "$1" "$(${lib.getExe (hook hookArgs)} "$2" "$3" "$4" "$5")"; }
                {
                  :
                ${table (name: part: v: "row ${name} ${sourceFile part v} ${artifactOf part v} ${runner} ${inputOf part}")}
                } | column -t -s $'\t' -o ' | ' -R 2
              '';
            })
          scores;

          # Each run uses the working tree directly: nix run would re-evaluate the flake after every edit (~2s).
          # So run-once picks the version itself (no `git add -N` needed), prints which one it ran, and builds it
          # (if the track builds) into the same temporary directory each time.
          # entr -r (stop a run on change) gives the rerun /dev/null as stdin, so run-once passes the input explicitly,
          # and exec makes the run the process that entr -r and timeout stop.
          # entr -d exits with status 2 when a file is added to a watched directory, so a new version gets watched too.
          watch = let
            run-once = pkgs.writeShellApplication {
              name = "run-once";
              runtimeInputs = [pkgs.coreutils pkgs.gnugrep];
              text = ''
                part=$1
                versions=$(printf '%s\n' "''${part:0:5}"/v* | grep -E '/v[1-9][0-9]*(--skip)?(\.${ext})?$' | sort -V) || true
                if [ "''${#part}" -gt 5 ]; then
                  version=$(grep -E "/''${part:5}(--skip)?(\.${ext})?$" <<<"$versions" | head -n 1) || true
                else
                  version=$(tail -n 1 <<<"$versions")
                fi
                if [ -z "$version" ]; then echo "no version $part" >&2; exit 1; fi
                echo "$version"
                ${
                  if build == null
                  then "artifact=$version"
                  else ''
                    out=''${TMPDIR:-/tmp}/aoc-watch/$part
                    rm -rf "$out"
                    mkdir -p "$out"
                    ${builder} . "$version" "$out/artifact"
                    artifact=$out/artifact
                  ''
                }
                exec timeout --foreground --verbose "$2" ${runner} "$artifact" <"${inputDir}/''${part:1:2}.txt"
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
                  find "''${part:0:5}" ${lib.escapeShellArgs shared} -type f | entr -cdr ${lib.getExe run-once} "$part" "''${2:-10}" || status=$?
                done
              '';
            };
        in
          solutionPackages
          // {
            inherit all watch;
            fetch = mkFetch pkgs year;
          }
          // scoreTables
          // packages hookArgs
      );

      formatter = forAllSystems (pkgs: pkgs.alejandra);
    };
  in {
    lib = {inherit mkTrack scores;};

    packages = forAllSystems (pkgs: {fetch = mkFetch pkgs null;});

    formatter = forAllSystems (pkgs: pkgs.alejandra);
  };
}
