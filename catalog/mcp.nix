final: {
    nixos.command = "${final.mcp-nixos}/bin/mcp-nixos";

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
