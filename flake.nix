{
    description = "Declarative Claude Code accounts for home-manager";

    inputs = {
        nixpkgs.url = "nixpkgs/nixos-unstable";
        flake-parts = {
            url = "github:hercules-ci/flake-parts";
            inputs.nixpkgs-lib.follows = "nixpkgs";
        };
        import-tree.url = "github:vic/import-tree";
        git-hooks = {
            url = "github:cachix/git-hooks.nix";
            inputs.nixpkgs.follows = "nixpkgs";
        };
        treefmt-nix = {
            url = "github:anders130/treefmt-nix";
            inputs.nixpkgs.follows = "nixpkgs";
        };
        home-manager = {
            url = "github:nix-community/home-manager";
            inputs.nixpkgs.follows = "nixpkgs";
        };
        llm-agents = {
            url = "github:numtide/llm-agents.nix";
            inputs.nixpkgs.follows = "nixpkgs";
        };
        superpowers = {
            url = "github:obra/superpowers";
            flake = false;
        };
        caveman = {
            url = "github:JuliusBrussee/caveman";
            flake = false;
        };
        claude-plugins-official = {
            url = "github:anthropics/claude-plugins-official";
            flake = false;
        };
        claude-mem = {
            url = "github:thedotmack/claude-mem/v15.9.0";
            flake = false;
        };
    };

    outputs = inputs: inputs.flake-parts.lib.mkFlake {inherit inputs;} (inputs.import-tree ./modules);
}
