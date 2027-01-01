{
    config,
    lib,
    pkgs,
    ...
}: let
    inherit (lib) mkOption types;
    cfg = config.programs.claude-setup;
    validDir = dir: !lib.hasPrefix "/" dir && builtins.match "[A-Za-z0-9._/-]+" dir != null;
    command = name: account:
        pkgs.writeShellScriptBin "claude-${name}" ''
            export CLAUDE_CONFIG_DIR="$HOME"/${lib.escapeShellArg account.dir}
            export CLAUDE_SETUP_ACCOUNT=${lib.escapeShellArg name}
            ${lib.optionalString (account.command.first != []) "export PATH=${lib.escapeShellArg (lib.makeBinPath account.command.first)}\${PATH:+:\$PATH}"}
            ${lib.optionalString (account.command.path != []) ''export PATH=''${PATH:+$PATH:}${lib.escapeShellArg (lib.makeBinPath account.command.path)}''}
            ${lib.concatStrings (lib.mapAttrsToList (k: v: "export ${k}=${lib.escapeShellArg v}\n") account.command.env ++ lib.mapAttrsToList (k: v: "export ${k}=\${${k}:-${lib.escapeShellArg v}}\n") account.command.defaults)}
            exec ${lib.getExe' cfg.package "claude"} "$@"
        '';
in {
    options.programs.claude-setup = {
        enable = lib.mkEnableOption "declarative Claude Code accounts";
        pkgs = mkOption {
            type = types.raw;
            internal = true;
        };
        package = mkOption {
            type = types.package;
            default = cfg.pkgs.llm-agents.claude-code;
            defaultText = lib.literalExpression "pkgs.llm-agents.claude-code";
        };
        accounts = mkOption {
            default = {};
            type = types.attrsOf (types.submodule ({name, ...}: {
                options = {
                    dir = mkOption {
                        type = types.str;
                        default = ".claude-${name}";
                    };
                    command = {
                        first = mkOption {
                            type = types.listOf types.package;
                            default = [];
                            internal = true;
                        };
                        path = mkOption {
                            type = types.listOf types.package;
                            default = [];
                            internal = true;
                        };
                        env = mkOption {
                            type = types.attrsOf types.str;
                            default = {};
                            internal = true;
                        };
                        defaults = mkOption {
                            type = types.attrsOf types.str;
                            default = {};
                            internal = true;
                        };
                    };
                };
            }));
        };
    };

    config = lib.mkIf cfg.enable {
        assertions =
            [
                {
                    assertion = cfg.accounts != {};
                    message = "programs.claude-setup: declare at least one account";
                }
            ]
            ++ lib.mapAttrsToList (name: account: {
                assertion = validDir account.dir;
                message = ''programs.claude-setup.accounts.${name}.dir: "${account.dir}" must be relative, of letters, digits, ".", "_", "-" and "/"'';
            })
            cfg.accounts
            ++ lib.concatLists (lib.mapAttrsToList (name: account:
                    lib.mapAttrsToList (var: _: {
                        assertion = import ./_lib/identifier.nix var;
                        message = ''programs.claude-setup.accounts.${name}: "${var}" is not a valid variable name'';
                    })
                    account.command.env)
                cfg.accounts);
        home.packages = lib.mapAttrsToList command cfg.accounts;
    };
}
