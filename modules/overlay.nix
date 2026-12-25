{inputs, ...}: {
    flake.overlays.default = import ../catalog {
        inherit (inputs.nixpkgs) lib;
        inherit (inputs) llm-agents;
        sources = {inherit (inputs) superpowers caveman claude-plugins-official claude-mem;};
    };
}
