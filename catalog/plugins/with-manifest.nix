final: name: src: manifest:
final.runCommand "claude-plugin-${name}" {} ''
    cp -r ${src} $out
    chmod -R u+w $out
    mkdir -p $out/.claude-plugin
    cp ${(final.formats.json {}).generate "plugin.json" manifest} $out/.claude-plugin/plugin.json
''
