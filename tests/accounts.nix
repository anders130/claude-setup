{
    pkgs,
    hm,
}: let
    home = hm (
        {pkgs, ...}: {
            programs.claude-setup = {
                enable = true;
                packages = [pkgs.ripgrep];
                plugins = with pkgs.claude-plugins; [
                    superpowers
                    caveman
                ];
                skills.hello = "---\nname: hello\ndescription: x\n---\nhi";
                rules.style = "Be brief.";
                statuslineStyle.context.warn = 80000;
                accounts.private.settings.statusLine = {
                    type = "command";
                    command = "x";
                };
                accounts.work = {
                    dir = ".claude-w";
                    packages = [pkgs.jq];
                    statuslineStyle.colors.normal = "34";
                };
            };
        }
    );
    act = home.activationPackage;
in
    pkgs.runCommand "claude-setup-module" {} ''
        bin=${act}/home-path/bin
        test -x $bin/claude-private
        test -x $bin/claude-work
        test ! -e $bin/claude
        test ! -e $bin/rg
        test ! -e $bin/jq
        work=$(readlink -f $bin/claude-work)
        private=$(readlink -f $bin/claude-private)
        grep -q 'CLAUDE_CONFIG_DIR="$HOME"/.claude-w' $work
        grep -q 'CLAUDE_SETUP_ACCOUNT=work' $work
        grep -q '${pkgs.ripgrep}/bin' $work
        grep -q '${pkgs.jq}/bin' $work
        grep -q '${pkgs.nodejs}/bin' $work
        grep -q '${pkgs.ripgrep}/bin' $private
        if grep -q '${pkgs.jq}/bin' $private; then echo "private has jq" >&2; exit 1; fi
        grep -q 'CLAUDE_CONFIG_DIR="$HOME"/.claude-private' $private
        files=${act}/home-files
        grep -q '^hi$' $files/.claude-private/skills/hello/SKILL.md
        grep -q 'Be brief.' $files/.claude-w/rules/style.md
        planOf() { grep -o "claude-setup-sync \"\$HOME\"/$1 [^ ]*" ${act}/activate | awk "{print \$3}"; }
        plan=$(planOf .claude-w)
        [ -n "$plan" ]
        [ $(grep -n claude-setup-sync ${act}/activate | head -1 | cut -d: -f1) -gt $(grep -n "Activating %s\" \"linkGeneration" ${act}/activate | cut -d: -f1) ]
        ${pkgs.jq}/bin/jq -e '.plugins == ["caveman","superpowers"] and (.marketplace | test("-claude-setup-marketplace$"))' $plan
        mp=$(${pkgs.jq}/bin/jq -r .marketplace $plan)
        ${pkgs.jq}/bin/jq -e '.name == "claude-setup" and (.plugins | map(.name) | sort) == ["caveman","superpowers"]' $mp/.claude-plugin/marketplace.json
        test -f $mp/plugins/superpowers/skills/brainstorming/SKILL.md
        ${pkgs.jq}/bin/jq -e '.statusLine.type == "command" and (.statusLine.command | test("/bin/claude-setup-statusline /nix/store/.*-claude-setup-statusline-work.json$"))' $plan
        parts=$(${pkgs.jq}/bin/jq -r '.statusLine.command | split(" ")[1]' $plan)
        ${pkgs.jq}/bin/jq -e '.parts == ["account","model","context","tokens","limits"] and .style.colors.normal == "34" and .style.colors.warn == "33" and .style.context.warn == 80000 and .style.limits.full == 90' $parts
        ${pkgs.jq}/bin/jq -e '.settings.statusLine.command == "x"' $(planOf .claude-private)
        touch $out
    ''
