{
  inputs.root.url = "path:..";

  outputs = {root, ...}: {
    packages = root.lib.forAllSystems (pkgs: {
      uiua = pkgs.writeShellApplication {
        name = "d01p2-uiua";
        runtimeInputs = [pkgs.uiua];
        text = "uiua run --no-format --no-color --stdin ${./uiua.ua}";
      };
    });
  };
}
