{
    config,
    lib,
    pkgs,
    ...
}: let
    inherit (lib) mkOption types;
    cfg = config.programs.claude-setup;
    inherit (import ../_lib/types.nix {inherit lib pkgs;}) json;
    sync = lib.getExe (import ./_package.nix pkgs);
    owned = ["settings.json" ".claude.json" "plugins/known_marketplaces.json"];
    linked = lib.mapAttrsToList (_: f: f.target) config.home.file;
in {
    options.programs.claude-setup.accounts = import ../_lib/per-account.nix lib {
        options.sync = {
            settings = mkOption {
                type = json;
                default = {};
                internal = true;
            };
            plugins = mkOption {
                type = types.listOf types.str;
                default = [];
                internal = true;
            };
            marketplace = mkOption {
                type = types.nullOr types.str;
                default = null;
                internal = true;
            };
            deny = mkOption {
                type = types.listOf types.str;
                default = [];
                internal = true;
            };
            mcpServers = mkOption {
                type = json;
                default = {};
                internal = true;
            };
            statusLine = mkOption {
                type = types.nullOr json;
                default = null;
                internal = true;
            };
        };
    };

    config = lib.mkIf cfg.enable {
        assertions =
            [
                {
                    assertion = !config.programs.claude-code.enable;
                    message = "programs.claude-setup: turn off programs.claude-code; both write Claude's config";
                }
            ]
            ++ lib.concatMap (account:
                map (f: {
                    assertion = !lib.elem "${account.dir}/${f}" linked;
                    message = "programs.claude-setup: home.file links ${account.dir}/${f}, which claude-setup writes";
                })
                owned) (lib.attrValues cfg.accounts);

        home.activation =
            lib.mapAttrs' (name: account:
                lib.nameValuePair "claudeSetup-${name}" (lib.hm.dag.entryAfter ["linkGeneration"] ''
                    run ${sync} "$HOME"/${lib.escapeShellArg account.dir} ${(pkgs.formats.json {}).generate "claude-setup-${name}.json" account.sync} \
                        || warnEcho "claude-setup: account ${name} was not synced"
                ''))
            cfg.accounts;
    };
}
