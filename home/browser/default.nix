{
    config,
    lib,
    pkgs,
    ...
}: let
    top = config.programs.claude-setup;
    option = lib.mkOption {
        type = lib.types.nullOr (lib.types.nonEmptyListOf lib.types.str);
        default = null;
    };
    opener = name: browser:
        pkgs.writeTextFile {
            name = "claude-setup-xdg-open-${name}";
            destination = "/bin/xdg-open";
            executable = true;
            text =
                builtins.replaceStrings
                ["#!/usr/bin/env bash" "@browser@" "@dirname@" "@sed@"]
                ["#!${pkgs.runtimeShell}" (lib.escapeShellArgs browser) (lib.getExe' pkgs.coreutils "dirname") (lib.getExe pkgs.gnused)]
                (builtins.readFile ./xdg-open.sh);
        };
in {
    options.programs.claude-setup = {
        browser = option;
        accounts = import ../_lib/per-account.nix lib ({
            name,
            config,
            ...
        }: let
            browser =
                if config.browser != null
                then config.browser
                else top.browser;
        in {
            options.browser = option;
            config.command.first = lib.optional (browser != null) (opener name browser);
        });
    };
}
