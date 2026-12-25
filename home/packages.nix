{
    config,
    lib,
    ...
}: let
    top = config.programs.claude-setup;
    option = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [];
    };
in {
    options.programs.claude-setup = {
        packages = option;
        accounts = import ./_lib/per-account.nix lib ({config, ...}: {
            options.packages = option;
            config.command.path = lib.unique (top.packages ++ config.packages);
        });
    };
}
