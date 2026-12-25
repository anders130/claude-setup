{
    inputs,
    config,
    ...
}: let
    inherit (config.flake.overlays) default;
in {
    flake.homeModules.default = {pkgs, ...}: {
        imports = [(inputs.import-tree ../home)];
        programs.claude-setup.pkgs =
            if pkgs ? claude-plugins && pkgs ? llm-agents
            then pkgs
            else pkgs.extend default;
    };
}
