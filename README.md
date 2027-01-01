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

Activation merges into `~/<dir>`: declared settings, plugins and status line into `settings.json`, the marketplace into `plugins/known_marketplaces.json`, declared MCP servers into `.claude.json`. Your own `/config` and `/mcp` changes stay. Removing a setting, deny rule or MCP server from Nix removes it again, unless you changed its value since. Secrets are read from their files at use, never stored.

`browser` opens the `http`/`https` links Claude opens (login, artifacts) in the given command instead of the default browser, through an `xdg-open` that only that account's `claude-<name>` sees.

## Image paste over SSH

`remotePaste.enable = true;` (or per account) puts a `wl-paste` in front of the system one, so pasting a screenshot into `claude-<name>` over SSH reads the clipboard of the machine you type on. Inside tmux it follows the most recently active client. Without SSH it reads the local Wayland clipboard. `WAYLAND_DISPLAY` defaults to `wayland-1` so Claude tries to paste at all.

Requirements: the machine running Claude can `ssh` back to your client with a key (no prompts; `BatchMode`, new host keys accepted), and the client runs sshd and has `wl-clipboard`. `remotePaste.sshAuthSock` names an agent socket (absolute, or relative to `$XDG_RUNTIME_DIR`, e.g. `keyring/ssh`) used when `SSH_AUTH_SOCK` isn't a live socket.

## Status line

Labels, times and names are dim; judged values are dim (low), green (normal), yellow (warn) or red (bad). Context is judged by tokens in it (`statuslineStyle.context`, default 50k / 90k / 130k), limits by pace: the use the window would end at if you keep going (`statuslineStyle.limits`, default 70 / 100 / 130 %, red from 90 % used). Colors are SGR codes in `statuslineStyle.colors`. Per account, `statuslineStyle` overrides single values.
