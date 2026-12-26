pkgs: plugins:
pkgs.runCommand "claude-setup-marketplace" {} (''
        mkdir -p $out/.claude-plugin $out/plugins
        cp ${(pkgs.formats.json {}).generate "marketplace.json" {
            name = "claude-setup";
            owner.name = "claude-setup";
            plugins =
                map (p: {
                    inherit (p) name;
                    source = "./plugins/${p.name}";
                })
                plugins;
        }} $out/.claude-plugin/marketplace.json
    ''
    + pkgs.lib.concatMapStrings (p: "ln -s ${pkgs.lib.escapeShellArg "${p.src}"} $out/plugins/${pkgs.lib.escapeShellArg p.name}\n") plugins)
