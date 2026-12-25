{
    inputs,
    config,
    ...
}: {
    perSystem = {system, ...}: {
        _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            overlays = [config.flake.overlays.default];
            config.allowUnfreePredicate = p: builtins.elem (inputs.nixpkgs.lib.getName p) ["claude-code" "context-mode"];
        };
    };
}
