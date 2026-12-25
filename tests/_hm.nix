{
    pkgs,
    home-manager,
    module,
}: config: (home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
        module
        {
            home = {
                username = "t";
                homeDirectory = "/home/t";
                stateVersion = "25.11";
            };
        }
        config
    ];
})
