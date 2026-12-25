pkgs:
pkgs.writeShellApplication {
    name = "claude-setup-statusline";
    runtimeInputs = with pkgs; [jq coreutils git];
    text = builtins.readFile ./statusline.sh;
}
