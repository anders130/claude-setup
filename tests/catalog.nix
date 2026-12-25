{pkgs, ...}:
pkgs.runCommand "claude-setup-catalog" {} ''
    test -f ${pkgs.claude-plugins.superpowers.src}/skills/brainstorming/SKILL.md
    test -f ${pkgs.claude-plugins.caveman.src}/.claude-plugin/plugin.json
    test -f ${pkgs.claude-plugins.context-mode.src}/.claude-plugin/plugin.json
    test -f ${pkgs.claude-plugins.claude-mem.src}/.claude-plugin/plugin.json
    test -f ${pkgs.claude-plugins.official.code-review.src}/.claude-plugin/plugin.json
    test -x ${pkgs.claude-mcp.nixos.command}
    touch $out
''
