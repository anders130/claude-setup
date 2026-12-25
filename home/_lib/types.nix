{
    lib,
    pkgs,
}: let
    inherit (lib) mkOption types;
    json = (pkgs.formats.json {}).type;
    src = types.either types.path types.package;
    manifestName = src: let
        manifest = "${src}/.claude-plugin/plugin.json";
    in
        if builtins.pathExists manifest
        then (lib.importJSON manifest).name
        else throw "claude-setup: plugin ${toString src} has no .claude-plugin/plugin.json; set name";
    secret = types.submodule {
        options = {
            file = mkOption {type = types.either types.str types.path;};
            "in" = mkOption {
                type = types.enum ["header" "query"];
                default = "header";
            };
            prefix = mkOption {
                type = types.str;
                default = "";
            };
            as = mkOption {
                type = types.enum ["env" "file"];
                default = "env";
            };
        };
    };
in {
    inherit json;

    content = types.attrsOf (types.either types.path types.str);

    plugin = types.coercedTo src (src: {inherit src;}) (types.submodule ({config, ...}: {
        options = {
            src = mkOption {type = src;};
            name = mkOption {
                type = types.str;
                default = manifestName config.src;
            };
            packages = mkOption {
                type = types.listOf types.package;
                default = [];
            };
            env = mkOption {
                type = types.attrsOf types.str;
                default = {};
            };
            deny = mkOption {
                type = types.listOf types.str;
                default = [];
            };
            allow = mkOption {
                type = types.listOf types.str;
                default = [];
                visible = false;
            };
        };
    }));

    mcpServer = types.submodule {
        freeformType = types.attrsOf json;
        options = {
            secrets = mkOption {
                type = types.attrsOf secret;
                default = {};
            };
            allow = mkOption {
                type = types.listOf types.str;
                default = [];
                visible = false;
            };
        };
    };

    statuslinePart = types.either (types.enum ["account" "model" "context" "tokens" "limits" "branch" "cost"]) (types.submodule {
        options.command = mkOption {type = types.str;};
    });
}
