# claude-setup

Declarative Claude Code for home-manager. Each account gets a `claude-<name>` command with its own config dir and a PATH holding the programs Claude may use, without touching your shell. No sandbox.

```nix
inputs.claude-setup.url = "path:/home/jesse/Projects/Private/claude-setup";
```

```nix
{inputs, pkgs, ...}: {
    imports = [inputs.claude-setup.homeModules.default];
    nixpkgs.overlays = [inputs.claude-setup.overlays.default];

    programs.claude-setup = {
        enable = true;
        settings.theme = "dark";
        plugins = with pkgs.claude-plugins; [superpowers caveman];
        mcpServers = {
            inherit (pkgs.claude-mcp) nixos;
            github = pkgs.claude-mcp.github // {
                secrets.Authorization = {
                    file = "/run/secrets/github-pat";
                    prefix = "Bearer ";
                };
            };
        };
        packages = with pkgs; [ripgrep jq];
        statusline = ["account" "model" "context" "tokens" "limits" "branch"];
        accounts = {
            private.dir = ".claude-personal";
            work = {
                settings.model = "opus";
                browser = ["firefox" "-P" "work"];
            };
        };
    };
}
```

Every option except `enable`, `package` and `accounts` also exists per account and adds to the shared value: named entries replace, lists append, settings merge.

Activation merges into `~/<dir>`: declared settings, plugins and status line into `settings.json`, the marketplace into `plugins/known_marketplaces.json`, declared MCP servers into `.claude.json`. Your own `/config` and `/mcp` changes stay. Secrets are read from their files at use, never stored.

`browser` opens the `http`/`https` links Claude opens (login, artifacts) in the given command instead of the default browser, through an `xdg-open` that only that account's `claude-<name>` sees.
