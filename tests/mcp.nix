{
    pkgs,
    hm,
}: let
    home = hm (
        {pkgs, ...}: {
            programs.claude-setup = {
                enable = true;
                accounts.a = {};
                mcpServers = {
                    nixos =
                        pkgs.claude-mcp.nixos
                        // {
                            allow = ["search.nixos.org"];
                        };
                    gh =
                        pkgs.claude-mcp.github
                        // {
                            secrets.Authorization = {
                                file = "/run/secrets/gh";
                                prefix = "Bearer ";
                            };
                        };
                    tool = {
                        command = "${pkgs.coreutils}/bin/env";
                        args = ["-0"];
                        secrets.TOKEN.file = "/run/secrets/t";
                        secrets.TOKEN_FILE = {
                            file = "/run/secrets/t";
                            as = "file";
                        };
                    };
                };
            };
        }
    );
    checks = import ../home/mcp/_checks.nix pkgs.lib;
    normalize = s:
        s
        // {
            secrets =
                pkgs.lib.mapAttrs (_: secret:
                    {
                        "in" = "header";
                        prefix = "";
                        as = "env";
                    }
                    // secret)
                s.secrets;
        };
    failed = s:
        map (a: a.message) (
            builtins.filter (a: !a.assertion) (checks {x = normalize s;})
        );
    refused = s:
        !(
            builtins.tryEval
            (hm {
                programs.claude-setup = {
                    enable = true;
                    accounts.a.mcpServers.x = s;
                };
            }).activationPackage.drvPath
        ).success;
    nixPath = failed {
        command = "x";
        secrets.S.file = ./mcp.nix;
    };
    query = failed {
        url = "https://example.com";
        secrets.S = {
            file = "/run/s";
            "in" = "query";
        };
    };
    relative = failed {
        command = "x";
        secrets.S.file = "run/s";
    };
    act = home.activationPackage;
in
    assert refused {
        command = "x";
        secrets.S.file = ./mcp.nix;
    };
    assert nixPath
    == [
        ''programs.claude-setup: mcpServers.x.secrets.S.file: give the path as a string ("/run/..."); a Nix path would copy the secret into the store''
    ];
    assert query == ["programs.claude-setup: mcpServers.x.secrets.S: query secrets are not supported"];
    assert relative
    == [''programs.claude-setup: mcpServers.x.secrets.S.file: "run/s" is not an absolute path''];
        pkgs.runCommand "claude-setup-mcp" {nativeBuildInputs = [pkgs.jq];} ''
            fail() { echo "FAIL: $*" >&2; exit 1; }
            plan=$(grep -o 'claude-setup-sync "$HOME"/.claude-a [^ ]*' ${act}/activate | awk '{print $3}')
            jq -e '.mcpServers.nixos == {"type":"stdio","command":"${pkgs.claude-mcp.nixos.command}"}' $plan || fail nixos
            jq -e '.mcpServers.gh.type == "http" and .mcpServers.gh.url == "https://api.githubcopilot.com/mcp/"' $plan || fail gh
            jq -e '.mcpServers.tool.args == ["-0"] and .mcpServers.tool.type == "stdio"' $plan || fail tool args
            jq -e '[.. | objects | has("secrets") or has("allow")] | any | not' $plan || fail secrets left
            if grep -q /run/secrets $plan; then fail secret path in plan; fi

            printf 'abc\n' > $TMPDIR/secret
            helper=$(jq -r .mcpServers.gh.headersHelper $plan)
            sed "s|/run/secrets/gh|$TMPDIR/secret|g" $helper > h && chmod +x h
            [ "$(./h | jq -c .)" = '{"Authorization":"Bearer abc"}' ] || fail helper output
            tool=$(jq -r .mcpServers.tool.command $plan)
            sed "s|/run/secrets/t|$TMPDIR/secret|g" $tool > t && chmod +x t
            ./t -0 | tr '\0' '\n' > env.out
            grep -qx 'TOKEN=abc' env.out || fail env secret
            grep -qx "TOKEN_FILE=$TMPDIR/secret" env.out || fail file secret
            sed "s|/run/secrets/t|$TMPDIR/missing|g" $tool > m && chmod +x m
            if ./m 2>err >/dev/null; then fail started without secret; fi
            grep -q "claude-setup: tool: cannot read secret TOKEN from $TMPDIR/missing" err || fail missing message
            sed "s|/run/secrets/gh|$TMPDIR/missing|g" $helper > hm && chmod +x hm
            if ./hm 2>err >/dev/null; then fail helper without secret; fi
            grep -q "claude-setup: gh: cannot read secret Authorization from $TMPDIR/missing" err || fail helper missing message
            touch $out
        ''
