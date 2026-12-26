final: let
    mcp-nixos = final.mcp-nixos.override {
        python3Packages = final.python3Packages.overrideScope (_: prev: {
            fastmcp = prev.fastmcp.overridePythonAttrs (old: {
                disabledTests = (old.disabledTests or []) ++ ["test_storage_data_structure"];
            });
        });
    };
in {
    nixos.command = "${mcp-nixos}/bin/mcp-nixos";

    context7.url = "https://mcp.context7.com/mcp";

    github.url = "https://api.githubcopilot.com/mcp/";

    playwright = {
        command = "${final.playwright-mcp}/bin/playwright-mcp";
        args = [
            "--headless"
            "--output-dir"
            "/tmp/playwright-mcp"
        ];
    };
}
