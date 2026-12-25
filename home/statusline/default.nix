{
    config,
    lib,
    pkgs,
    ...
}: let
    top = config.programs.claude-setup;
    option = lib.mkOption {
        type = lib.types.nullOr (lib.types.listOf (import ../_lib/types.nix {inherit lib pkgs;}).statuslinePart);
        default = null;
    };
    script = lib.getExe (import ./_package.nix pkgs);
    parts = name: lib.findFirst (p: p != null) ["account" "model" "context" "tokens" "limits"] [top.accounts.${name}.statusline top.statusline];
in {
    options.programs.claude-setup = {
        statusline = option;
        accounts = import ../_lib/per-account.nix lib ({name, ...}: {
            options.statusline = option;
            config.sync.statusLine = {
                type = "command";
                command = "${script} ${(pkgs.formats.json {}).generate "claude-setup-statusline-${name}.json" (parts name)}";
            };
        });
    };
}
