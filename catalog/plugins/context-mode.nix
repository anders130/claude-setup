{
    final,
    withManifest,
    ...
}: let
    inherit (final) lib;
in {
    name = "context-mode";
    src = let
        cm = final.context-mode;
        dir = "${cm}/lib/context-mode";
        manifest = lib.importJSON "${dir}/.claude-plugin/plugin.json";
        plugin = withManifest "context-mode" dir (
            removeAttrs manifest ["skills"]
            // {
                mcpServers.context-mode = {
                    command = "${cm}/bin/context-mode";
                    args = [];
                };
            }
        );
    in
        final.runCommand "claude-plugin-context-mode-bun" {} ''
            cp -r ${plugin} $out
            chmod -R u+w $out
            substituteInPlace $out/hooks/hooks.json \
              --replace-fail '"node \"' '"${final.bun}/bin/bun \"'
            if grep -q '"node ' $out/hooks/hooks.json; then
              echo "context-mode: a hook still runs under node" >&2
              exit 1
            fi
        '';
    packages = with final; [nodejs bun];
    deny = [
        "mcp__plugin_context-mode_context-mode__ctx_upgrade"
        "mcp__plugin_context-mode_context-mode__ctx_insight"
    ];
}
