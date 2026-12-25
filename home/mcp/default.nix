{
    config,
    lib,
    pkgs,
    ...
}: let
    cfg = config.programs.claude-setup;
    option = lib.mkOption {
        type = lib.types.attrsOf (import ../_lib/types.nix {inherit lib pkgs;}).mcpServer;
        default = {};
    };
    toClaude = import ./_claude.nix {inherit lib pkgs;};
in {
    options.programs.claude-setup = {
        mcpServers = option;
        accounts = import ../_lib/per-account.nix lib ({config, ...}: {
            options.mcpServers = option;
            config.sync.mcpServers = lib.mapAttrs toClaude (cfg.mcpServers // config.mcpServers);
        });
    };

    config = lib.mkIf cfg.enable {
        assertions = lib.concatMap (account: import ./_checks.nix lib (cfg.mcpServers // account.mcpServers)) (lib.attrValues cfg.accounts);
    };
}
