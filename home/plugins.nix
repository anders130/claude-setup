{
    config,
    lib,
    pkgs,
    ...
}: let
    top = config.programs.claude-setup;
    option = lib.mkOption {
        type = lib.types.listOf (import ./_lib/types.nix {inherit lib pkgs;}).plugin;
        default = [];
    };
    resolve = plugins: lib.attrValues (lib.listToAttrs (map (p: lib.nameValuePair p.name p) (top.plugins ++ plugins)));
    marketplace = import ./_lib/marketplace.nix pkgs;
in {
    options.programs.claude-setup = {
        plugins = option;
        accounts = import ./_lib/per-account.nix lib ({config, ...}: let
            plugins = resolve config.plugins;
        in {
            options.plugins = option;
            config = {
                command = {
                    path = lib.concatMap (p: p.packages) plugins;
                    env = lib.foldl' (env: p: env // p.env) {} plugins;
                };
                sync = {
                    plugins = map (p: p.name) plugins;
                    marketplace =
                        if plugins == []
                        then null
                        else "${marketplace plugins}";
                    deny = lib.unique (lib.concatMap (p: p.deny) plugins);
                };
            };
        });
    };
}
