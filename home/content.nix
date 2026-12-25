{
    config,
    lib,
    pkgs,
    ...
}: let
    cfg = config.programs.claude-setup;
    kinds = {
        skills = "skills";
        agents = "agents";
        commands = "commands";
        outputStyles = "output-styles";
        rules = "rules";
    };
    option = lib.mkOption {
        type = (import ./_lib/types.nix {inherit lib pkgs;}).content;
        default = {};
    };
    isPathLike = v: lib.isPath v || lib.isDerivation v || (builtins.isString v && lib.hasPrefix "${builtins.storeDir}/" v);
    file = v:
        if isPathLike v
        then {source = v;}
        else {text = v;};
    skill = dir: name: v:
        if isPathLike v && !lib.hasSuffix ".md" (toString v)
        then lib.nameValuePair "${dir}/skills/${name}" {source = v;}
        else lib.nameValuePair "${dir}/skills/${name}/SKILL.md" (file v);
    entries = account: kind: sub:
        lib.mapAttrs' (
            name: v:
                if kind == "skills"
                then skill account.dir name v
                else lib.nameValuePair "${account.dir}/${sub}/${name}.md" (file v)
        ) (cfg.${kind} // account.${kind});
in {
    options.programs.claude-setup =
        lib.mapAttrs (_: _: option) kinds
        // {
            accounts = import ./_lib/per-account.nix lib {
                options = lib.mapAttrs (_: _: option) kinds;
            };
        };

    config = lib.mkIf cfg.enable {
        home.file = lib.mkMerge (lib.concatMap (account: lib.mapAttrsToList (entries account) kinds) (lib.attrValues cfg.accounts));
    };
}
