{
    final,
    sources,
    withManifest,
    ...
}: let
    inherit (final) lib;
    src = sources.claude-plugins-official;
    entries = (lib.importJSON "${src}/.claude-plugin/marketplace.json").plugins;
    local =
        lib.filter (
            e: builtins.isString (e.source or null) && lib.hasPrefix "./plugins/" e.source
        )
        entries;
    packages = with final; {
        hookify = [python3];
        claude-security = [python3];
        clangd-lsp = [clang-tools];
        gopls-lsp = [gopls];
        lua-lsp = [lua-language-server];
        pyright-lsp = [pyright];
        rust-analyzer-lsp = [rust-analyzer];
        typescript-lsp = [
            typescript-language-server
            typescript
        ];
        csharp-lsp = [csharp-ls];
    };
    unsupported = [
        "security-guidance"
        "jdtls-lsp"
        "kotlin-lsp"
        "php-lsp"
        "ruby-lsp"
        "swift-lsp"
    ];
    entry = e: let
        dir = "${src}/${lib.removePrefix "./" e.source}";
        hasManifest = builtins.pathExists "${dir}/.claude-plugin/plugin.json";
    in {
        inherit (e) name;
        src =
            if hasManifest
            then dir
            else
                withManifest e.name dir (
                    removeAttrs e [
                        "source"
                        "category"
                        "homepage"
                        "strict"
                        "tags"
                    ]
                );
        packages = packages.${e.name} or [];
    };
in
    lib.listToAttrs (
        map (e: lib.nameValuePair e.name (entry e)) (
            lib.filter (e: !builtins.elem e.name unsupported) local
        )
    )
