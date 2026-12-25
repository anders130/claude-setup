{
    config,
    lib,
    pkgs,
    ...
}: let
    top = config.programs.claude-setup;
    option = lib.mkOption {
        type = (import ./_lib/types.nix {inherit lib pkgs;}).json;
        default = {};
    };
in {
    options.programs.claude-setup = {
        settings = option;
        accounts = import ./_lib/per-account.nix lib ({config, ...}: {
            options.settings = option;
            config.sync.settings = lib.recursiveUpdate top.settings config.settings;
        });
    };
}
