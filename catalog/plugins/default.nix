{
    final,
    sources,
}: let
    args = {
        inherit final sources;
        withManifest = import ./with-manifest.nix final;
    };
    speckit = import ./speckit.nix args;
in {
    superpowers = {
        name = "superpowers";
        src = sources.superpowers;
    };
    caveman = {
        name = "caveman";
        src = sources.caveman;
        packages = [final.nodejs];
    };
    speckit = speckit [];
    speckit-with-extensions = speckit;
    context-mode = import ./context-mode.nix args;
    claude-mem = import ./claude-mem.nix args;
    official = import ./official.nix args;
}
