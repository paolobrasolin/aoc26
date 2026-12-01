{
  inputs.root.url = "path:..";

  outputs = {root, ...}: {
    packages = root.lib.forAllSystems (pkgs: {
      default = pkgs.writeShellApplication {
        name = "d01p1";
        runtimeInputs = [pkgs.gawk];
        text = "awk 'END { print NR }'"; # TODO: replace the placeholder
      };
    });
  };
}
