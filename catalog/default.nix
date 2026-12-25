{
    lib,
    llm-agents,
    sources,
}:
lib.composeManyExtensions [
    llm-agents.overlays.shared-nixpkgs
    (final: _: {
        claude-plugins = import ./plugins {inherit final sources;};
        claude-mcp = import ./mcp.nix final;
    })
]
