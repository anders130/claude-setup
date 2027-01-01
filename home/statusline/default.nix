{
    config,
    lib,
    pkgs,
    ...
}: let
    inherit (lib) mkOption types;
    top = config.programs.claude-setup;
    option = mkOption {
        type = types.nullOr (types.listOf (import ../_lib/types.nix {inherit lib pkgs;}).statuslinePart);
        default = null;
    };
    color = default:
        mkOption {
            type = types.strMatching "[0-9;]+";
            inherit default;
        };
    number = default:
        mkOption {
            type = types.ints.unsigned;
            inherit default;
        };
    style = {
        colors = {
            label = color "2";
            low = color "2";
            normal = color "32";
            warn = color "33";
            bad = color "31";
        };
        context = {
            low = number 50000;
            warn = number 90000;
            bad = number 130000;
        };
        limits = {
            low = number 70;
            warn = number 100;
            bad = number 130;
            full = number 90;
        };
    };
    script = lib.getExe (import ./_package.nix pkgs);
    parts = name: lib.findFirst (p: p != null) ["account" "model" "context" "tokens" "limits"] [top.accounts.${name}.statusline top.statusline];
    plan = name: {
        parts = parts name;
        style = lib.recursiveUpdate top.statuslineStyle top.accounts.${name}.statuslineStyle;
    };
in {
    options.programs.claude-setup = {
        statusline = option;
        statuslineStyle = style;
        accounts = import ../_lib/per-account.nix lib ({name, ...}: {
            options = {
                statusline = option;
                statuslineStyle = mkOption {
                    type = types.attrsOf (types.attrsOf (types.either types.str types.ints.unsigned));
                    default = {};
                };
            };
            config.sync.statusLine = {
                type = "command";
                command = "${script} ${(pkgs.formats.json {}).generate "claude-setup-statusline-${name}.json" (plan name)}";
            };
        });
    };
}
