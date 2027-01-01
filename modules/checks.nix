{
    inputs,
    config,
    ...
}: {
    perSystem = {pkgs, ...}: let
        hm = import ../tests/_hm.nix {
            inherit pkgs;
            inherit (inputs) home-manager;
            module = config.flake.homeModules.default;
        };
        args = {inherit pkgs hm;};
    in {
        checks = {
            catalog = import ../tests/catalog.nix args;
            accounts = import ../tests/accounts.nix args;
            sync = import ../tests/sync.nix args;
            mcp = import ../tests/mcp.nix args;
            statusline = import ../tests/statusline.nix args;
            browser = import ../tests/browser.nix args;
            remote-paste = import ../tests/remote-paste.nix args;
        };
    };
}
