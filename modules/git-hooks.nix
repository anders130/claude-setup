{inputs, ...}: {
    imports = [inputs.git-hooks.flakeModule];
    perSystem = {config, ...}: {
        pre-commit = {
            check.enable = false;
            settings.hooks = {
                treefmt = {
                    enable = true;
                    package = config.treefmt.build.wrapper;
                };
                statix.enable = true;
                shellcheck = {
                    enable = true;
                    excludes = ["\\.envrc"];
                };
                ripsecrets.enable = true;
            };
        };
    };
}
