{pkgs, ...}: let
    M = "/nix/store/00000000000000000000000000000000-claude-setup-claude-marketplace";
    plan = pkgs.writeText "plan.json" (
        builtins.toJSON {
            settings.theme = "dark";
            plugins = ["superpowers"];
            marketplace = M;
            deny = ["mcp__x__y"];
            mcpServers.nixos = {
                type = "stdio";
                command = "/bin/mcp-nixos";
            };
            statusLine = null;
        }
    );
    noPlugins = pkgs.writeText "plan-none.json" (
        builtins.toJSON {
            settings = {};
            plugins = [];
            marketplace = null;
            deny = [];
            mcpServers = {};
            statusLine = null;
        }
    );
    status = pkgs.writeText "plan-status.json" (
        builtins.toJSON {
            settings.statusLine = {
                type = "command";
                command = "mine";
            };
            plugins = [];
            marketplace = null;
            deny = [];
            mcpServers = {};
            statusLine = {
                type = "command";
                command = "generated";
            };
        }
    );
    before = pkgs.writeText "plan-before.json" (
        builtins.toJSON {
            settings = {
                theme = "dark";
                model = "opus";
                permissions.allow = ["Bash(x)"];
                env = {
                    A = "1";
                    B = "2";
                };
            };
            plugins = [];
            marketplace = null;
            deny = ["mcp__gone"];
            mcpServers = {};
            statusLine = {
                type = "command";
                command = "generated";
            };
        }
    );
    after = pkgs.writeText "plan-after.json" (
        builtins.toJSON {
            settings.env.A = "1";
            plugins = [];
            marketplace = null;
            deny = [];
            mcpServers = {};
            statusLine = null;
        }
    );
in
    pkgs.runCommand "claude-setup-sync" {nativeBuildInputs = [pkgs.jq];} ''
              s=${pkgs.lib.getExe (import ../home/sync/_package.nix pkgs)}
              fail() { echo "FAIL: $*" >&2; exit 1; }

              d=$TMPDIR/fresh/.claude-x
              $s $d ${plan}
              jq -e '.enabledPlugins == {"superpowers@claude-setup": true}' $d/settings.json || fail fresh enabledPlugins
              jq -e '.theme == "dark" and .permissions.deny == ["mcp__x__y"]' $d/settings.json || fail fresh settings
              jq -e '.extraKnownMarketplaces["claude-setup"].source == {"source":"directory","path":"${M}"}' $d/settings.json || fail fresh extraKnown
              jq -e '.["claude-setup"] == {"source":{"source":"directory","path":"${M}"},"installLocation":"${M}","lastUpdated":"1970-01-01T00:00:00Z","autoUpdate":false}' $d/plugins/known_marketplaces.json || fail fresh known
              jq -e '. == {"mcpServers":{"nixos":{"type":"stdio","command":"/bin/mcp-nixos"}}}' $d/.claude.json || fail fresh claude.json
              [ "$(stat -c %a $d)" = 700 ] || fail fresh dir mode
        mkdir -m 755 $TMPDIR/open
        $s $TMPDIR/open ${plan}
        [ "$(stat -c %a $TMPDIR/open)" = 700 ] || fail existing dir mode

              d=$TMPDIR/keep
              mkdir -p $d/plugins
              echo '{"model":"opus","theme":"light","enabledPlugins":{"x@other":true,"old@claude-setup":true},"permissions":{"allow":["Bash(ls)"],"deny":["Read(.env)"]}}' > $d/settings.json
              echo '{"other":{"source":{"source":"github","repo":"a/b"}},"claude-setup":{"stale":true}}' > $d/plugins/known_marketplaces.json
              $s $d ${plan}
              jq -e '.model == "opus" and .theme == "dark"' $d/settings.json || fail keep keys
              jq -e '.enabledPlugins == {"x@other":true,"superpowers@claude-setup":true}' $d/settings.json || fail keep enabledPlugins
              jq -e '.permissions.allow == ["Bash(ls)"] and (.permissions.deny | sort) == ["Read(.env)","mcp__x__y"]' $d/settings.json || fail keep permissions
              jq -e '.other.source.repo == "a/b" and .["claude-setup"].installLocation == "${M}"' $d/plugins/known_marketplaces.json || fail keep known

              d=$TMPDIR/cj
              mkdir -p $d
              echo '{"projects":{"/a":{"x":1}},"oauthAccount":{"e":1},"mcpServers":{"old":{}}}' > $d/.claude.json
              $s $d ${plan}
              jq -e '.projects == {"/a":{"x":1}} and .oauthAccount == {"e":1} and (.mcpServers | keys) == ["nixos","old"]' $d/.claude.json || fail claude.json

              d=$TMPDIR/bad
              mkdir -p $d
              printf '{oops' > $d/settings.json
              echo '{"keep":1}' > $d/.claude.json
              if $s $d ${plan} 2>$TMPDIR/err; then fail bad accepted; fi
              grep -q "$d/settings.json: not valid JSON, left unchanged" $TMPDIR/err || fail bad message
              [ "$(cat $d/settings.json)" = '{oops' ] || fail bad changed
              jq -e '. == {"keep":1}' $d/.claude.json || fail bad wrote claude.json

              d=$TMPDIR/jqfail
              mkdir -p $d
              echo '{"permissions":"oops","theme":"dark"}' > $d/settings.json
              if $s $d ${plan} 2>/dev/null; then fail jqfail accepted; fi
              jq -e '. == {"permissions":"oops","theme":"dark"}' $d/settings.json || fail jqfail clobbered
              [ ! -e $d/.claude.json ] || fail jqfail wrote claude.json
              ls -a $d $d/plugins | grep -q '\.new$' && fail jqfail left temp files

              d=$TMPDIR/mine
              mkdir -p $d
              echo '{"mcpServers":{"mine":{"type":"stdio","command":"x"}}}' > $d/.claude.json
              $s $d ${plan}
              jq -e '(.mcpServers | keys) == ["mine","nixos"]' $d/.claude.json || fail mine added
              $s $d ${noPlugins}
              jq -e '(.mcpServers | keys) == ["mine"]' $d/.claude.json || fail mine owned removed

              d=$TMPDIR/status
              $s $d ${status}
              jq -e '.statusLine.command == "mine"' $d/settings.json || fail declared statusLine

              d=$TMPDIR/keep
              $s $d ${noPlugins}
              jq -e '(.extraKnownMarketplaces // {} | has("claude-setup") | not) and .enabledPlugins == {"x@other":true}' $d/settings.json || fail none settings
              jq -e 'has("claude-setup") | not' $d/plugins/known_marketplaces.json || fail none known
              jq -e '.model == "opus"' $d/settings.json || fail none keys

              d=$TMPDIR/link
              mkdir -p $d
              echo '{"theme":"light","model":"x"}' > $TMPDIR/ro.json
              chmod 444 $TMPDIR/ro.json
              ln -s $TMPDIR/ro.json $d/settings.json
              ln -s $TMPDIR/missing.json $d/.claude.json
              $s $d ${plan}
              [ -L $d/settings.json ] && fail link still a link
              jq -e '.model == "x" and .theme == "dark"' $d/settings.json || fail link content
              jq -e '.mcpServers.nixos.command == "/bin/mcp-nixos"' $d/.claude.json || fail dangling link
              [ "$(cat $TMPDIR/ro.json)" = '{"theme":"light","model":"x"}' ] || fail link target changed
        d=$TMPDIR/removed
        mkdir -p $d
        echo '{"mine":1,"permissions":{"ask":["y"],"deny":["Read(.env)"]}}' > $d/settings.json
        $s $d ${before}
        jq -e '.theme == "dark" and .permissions.deny == ["Read(.env)","mcp__gone"] and .statusLine.command == "generated"' $d/settings.json || fail removed before
        jq '.model = "sonnet"' $d/settings.json > $TMPDIR/edited && cat $TMPDIR/edited > $d/settings.json
        $s $d ${after}
        jq -e '. == {"mine":1,"model":"sonnet","permissions":{"ask":["y"],"deny":["Read(.env)"]},"env":{"A":"1"}}' $d/settings.json || fail "removed after: $(cat $d/settings.json)"

        d=$TMPDIR/upgrade
        mkdir -p $d
        echo '{"theme":"dark","permissions":{"deny":["mcp__gone"]}}' > $d/settings.json
        echo '{"mcpServers":[]}' > $d/claude-setup.json
        $s $d ${after}
        jq -e '.theme == "dark" and .permissions.deny == ["mcp__gone"]' $d/settings.json || fail upgrade removed unknown keys
        d=$TMPDIR/retyped
        $s $d ${before}
        jq '.env = "mine"' $d/settings.json > $TMPDIR/edited && cat $TMPDIR/edited > $d/settings.json
        $s $d ${noPlugins}
        jq -e '.env == "mine" and (has("theme") | not)' $d/settings.json || fail retyped



              touch $out
    ''
