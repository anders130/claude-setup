{
    pkgs,
    wl-clipboard,
    openssh,
    sshAuthSock,
}:
pkgs.writeShellApplication {
    name = "wl-paste";
    derivationArgs.name = "claude-setup-wl-paste";
    runtimeInputs = with pkgs; [coreutils findutils gnused];
    runtimeEnv =
        {
            CLAUDE_SETUP_WL_PASTE = "${wl-clipboard}/bin/wl-paste";
            CLAUDE_SETUP_SSH = "${openssh}/bin/ssh";
        }
        // pkgs.lib.optionalAttrs (sshAuthSock != null) {CLAUDE_SETUP_SSH_AUTH_SOCK = sshAuthSock;};
    text = builtins.readFile ./wl-paste.sh;
}
