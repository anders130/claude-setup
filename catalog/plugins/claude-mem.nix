{
    final,
    sources,
    ...
}: let
    inherit (final) lib;
    claudeMem = let
        dir = "${sources.claude-mem}/plugin";
        manifest = lib.importJSON "${dir}/.claude-plugin/plugin.json";
        plugin = final.runCommand "claude-plugin-claude-mem" {nativeBuildInputs = [final.jq];} ''
            cp -r ${dir} $out
            chmod -R u+w $out
            cat > $out/.mcp.json <<EOF
            {"mcpServers": {"mcp-search": {"type": "stdio", "command": "${final.nodejs}/bin/node", "args": ["$out/scripts/mcp-server.cjs"]}}}
            EOF
            jq '
              del(.hooks.Setup)
              | .hooks.SessionStart |= map(select(any(.hooks[]; (.args // []) | any(test("ensure-launcher"))) | not))
            ' ${dir}/hooks/hooks.json > $out/hooks/hooks.json
            if grep -q 'ensure-launcher\|version-check' $out/hooks/hooks.json; then
              echo "claude-mem: an installing hook is left" >&2
              exit 1
            fi
        '';
        launcher = final.writeShellScriptBin "claude-mem" ''
            export CLAUDE_PLUGIN_ROOT=''${CLAUDE_PLUGIN_ROOT:-${plugin}}
            exec ${final.bun}/bin/bun ${plugin}/scripts/claude-mem-launcher.cjs "$@"
        '';
    in {
        inherit plugin launcher;
        inherit (manifest) version;
    };
in {
    name = "claude-mem";
    src = claudeMem.plugin;
    packages = with final; [claudeMem.launcher nodejs bun];
    env = {
        BUN = "${final.bun}/bin/bun";
        CLAUDE_MEM_CHROMA_ENABLED = "false";
    };
}
