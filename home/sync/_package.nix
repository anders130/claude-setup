pkgs:
pkgs.writeShellApplication {
    name = "claude-setup-sync";
    runtimeInputs = with pkgs; [jq coreutils];
    text = builtins.readFile ./sync.sh;
}
