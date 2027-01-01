{
    config,
    lib,
    pkgs,
    ...
}: let
    inherit (lib) mkOption types;
    top = config.programs.claude-setup;
    wlPaste = import ./_package.nix {
        inherit pkgs;
        inherit (pkgs) wl-clipboard openssh;
        inherit (top.remotePaste) sshAuthSock;
    };
in {
    options.programs.claude-setup = {
        remotePaste = {
            enable = lib.mkEnableOption "pasting images from the machine you SSH in from";
            sshAuthSock = mkOption {
                type = types.nullOr types.str;
                default = null;
                example = "keyring/ssh";
            };
        };
        accounts = import ../_lib/per-account.nix lib ({config, ...}: {
            options.remotePaste.enable = mkOption {
                type = types.nullOr types.bool;
                default = null;
            };
            config.command =
                lib.mkIf (
                    if config.remotePaste.enable != null
                    then config.remotePaste.enable
                    else top.remotePaste.enable
                ) {
                    first = [wlPaste];
                    defaults.WAYLAND_DISPLAY = "wayland-1";
                };
        });
    };
}
