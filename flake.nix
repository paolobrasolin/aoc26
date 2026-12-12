{
  # Hand-written aarch64 Linux executables for Advent of Code 2026, a track on the shared machinery of github:paolobrasolin/aoc (main):
  #   nix run .#d01p2           latest version of day 1 part 2
  #   nix run .#d01p2v1         an earlier version (d01p2/v1.s)
  #   nix run .#all             every version of every part: name | answer | what's wrong, if anything
  #                             (vK--skip.s versions aren't run)
  #   nix run .#tiny            every version, not run: name | executable size in bytes
  #   nix run .#watch -- d01p2  reassemble and rerun d01p2's latest version whenever a file in d01p2/ changes,
  #                             stopping a run that's still going, and any run after 10s (or N, given as -- d01p2 N)
  #   nix run .#fetch -- 3      download inputs/2026/03.txt (AOC_SESSION, the site's "session" cookie, comes from .env)
  #   nix shell .#binutils      the pinned as, objcopy, objdump… on PATH (prefixed aarch64-unknown-linux-gnu- off aarch64 Linux)
  #   nix fmt .                 format with the pinned alejandra
  # A solution reads stdin, or inputs/2026/NN.txt (from the current directory) when stdin isn't a pipe or a file, or is empty.
  # Nix only sees files git knows about, so `git add -N` a new version before running it.

  inputs.aoc.url = "github:paolobrasolin/aoc";

  outputs = {aoc, ...}: let
    # GNU binutils that target aarch64 Linux from any host: on aarch64 Linux the plain native ones, elsewhere a cross build.
    binutilsFor = pkgs: pkgs.pkgsCross.aarch64-multiplatform.buildPackages.binutils-unwrapped;
  in
    aoc.lib.mkTrack {
      year = 2026;
      src = ./.;
      ext = "s";

      # A version spells out a complete static executable byte by byte: ELF header, program header and code, with
      # raw syscalls and no libc. `as` assembles it and `objcopy -O binary` dumps the bytes as they are, no linker.
      build = {pkgs, ...}: let
        binutils = binutilsFor pkgs;
      in
        pkgs.writeShellApplication {
          name = "build";
          runtimeInputs = [binutils pkgs.coreutils];
          text = ''
            tmp=$(mktemp -d)
            trap 'rm -rf "$tmp"' EXIT
            ${binutils.targetPrefix}as -o "$tmp/elf.o" "$1/$2"
            ${binutils.targetPrefix}objcopy -O binary "$tmp/elf.o" "$3"
            chmod +x "$3"
          '';
        };

      # The executable reads the input from stdin and prints the answer. On aarch64 Linux it runs directly.
      # Elsewhere it runs in a docker container (on macOS: OrbStack's real Linux kernel, not an emulator), as the
      # only file in an empty image made once.
      run = {pkgs, ...}:
        if pkgs.stdenv.hostPlatform.system == "aarch64-linux"
        then
          pkgs.writeShellApplication {
            name = "run";
            text = ''exec "$1"'';
          }
        else
          pkgs.writeShellApplication {
            name = "run";
            runtimeInputs = [pkgs.coreutils pkgs.gnutar];
            text = ''
              command -v docker >/dev/null || { echo "running an aarch64 Linux executable here needs docker (on macOS, OrbStack)" >&2; exit 1; }
              docker image inspect aoc-scratch >/dev/null 2>&1 || tar -cf - -T /dev/null | docker import - aoc-scratch >/dev/null
              exec docker run --rm -i --network none -v "$(realpath "$1"):/elf:ro" --entrypoint /elf aoc-scratch
            '';
          };

      scores.tiny = aoc.lib.scores.size;

      packages = {pkgs, ...}: {
        binutils = binutilsFor pkgs;
      };
    };
}
