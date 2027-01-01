{pkgs, ...}: let
    statusline = pkgs.lib.getExe (import ../home/statusline/_package.nix pkgs);
    style = builtins.toJSON {
        colors = {
            label = "2";
            low = "2";
            normal = "32";
            warn = "33";
            bad = "31";
        };
        context = {
            low = 50000;
            warn = 90000;
            bad = 130000;
        };
        limits = {
            low = 70;
            warn = 100;
            bad = 130;
            full = 90;
        };
    };
in
    pkgs.runCommand "claude-setup-statusline" {nativeBuildInputs = [pkgs.git pkgs.jq];} ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        export CLAUDE_SETUP_NOW=1000000 CLAUDE_SETUP_ACCOUNT=private
        printf '%s' ${pkgs.lib.escapeShellArg style} > style.json
        r() { jq -n --argjson p "$1" --slurpfile s style.json '{parts: $p, style: $s[0]}' > plan.json; printf '%s' "$2" | ${statusline} plan.json; }
        eq() { [ "$1" = "$2" ] || fail "got '$(printf %s "$1" | cat -v)' want '$(printf %s "$2" | cat -v)'"; }
        E=$'\e' N=$'\e[0m'
        d() { printf '%s' "$E[2m$1$N"; }
        c() { printf '%s' "$E[$1m$2$N"; }
        S=$(d " · ")

        git init -q -b master repo
        full='{"model":{"display_name":"Opus 5.5"},"context_window":{"used_percentage":23.4,"context_window_size":200000,"current_usage":{"input_tokens":2000,"cache_creation_input_tokens":6000,"cache_read_input_tokens":40000,"output_tokens":900},"total_input_tokens":40000,"total_output_tokens":8500},"rate_limits":{"five_hour":{"used_percentage":31,"resets_at":1007800},"seven_day":{"used_percentage":12,"resets_at":1356400}},"workspace":{"current_dir":"'$PWD/repo'"}}'
        eq "$(r '["account","model","context","tokens","limits","branch"]' "$full")" \
          "$(d private)$S$(d "Opus 5.5")$S$(d ctx) $(d " 48k")$S$(d "  48k tok")$S$(d 5h) $(d " 31%")$(d " ( 2h)")$S$(d 7d) $(d " 12%")$(d " ( 4d)")$S$(d master)"

        ctx() { r '["context"]' '{"context_window":{"current_usage":{"input_tokens":'"$1"'}}}'; }
        eq "$(ctx 49999)" "$(d ctx) $(d " 49k")"
        eq "$(ctx 50000)" "$(d ctx) $(c 32 " 50k")"
        eq "$(ctx 90000)" "$(d ctx) $(c 33 " 90k")"
        eq "$(ctx 130000)" "$(d ctx) $(c 31 "130k")"
        eq "$(ctx 420000)" "$(d ctx) $(c 31 "420k")"
        eq "$(ctx 1250000)" "$(d ctx) $(c 31 "1.2M")"
        eq "$(ctx 900)" "$(d ctx) $(d " 900")"
        eq "$(r '["context"]' '{"context_window":{"used_percentage":46,"context_window_size":200000}}')" "$(d ctx) $(c 33 " 92k")"
        eq "$(r '["context"]' '{"context_window":{"used_percentage":46}}')" "$(d ctx) $(c 33 " 46%")"
        eq "$(r '["context"]' '{"context_window":{"used_percentage":12}}')" "$(d ctx) $(d " 12%")"
        eq "$(r '["context"]' '{"context_window":{"used_percentage":70}}')" "$(d ctx) $(c 31 " 70%")"

        five() { r '["limits"]' '{"rate_limits":{"five_hour":{"used_percentage":'"$1"',"resets_at":'"$2"'},"seven_day":{}}}'; }
        eq "$(five 55 1014400)" "$(d 5h) $(c 31 " 55%")$(d " ( 4h)")"
        eq "$(five 60 1007200)" "$(d 5h) $(c 33 " 60%")$(d " ( 2h)")"
        eq "$(five 85 1000600)" "$(d 5h) $(c 32 " 85%")$(d " (10m)")"
        eq "$(five 20 1007200)" "$(d 5h) $(d " 20%")$(d " ( 2h)")"
        eq "$(five 91 1000060)" "$(d 5h) $(c 31 " 91%")$(d " ( 1m)")"
        eq "$(five 3 1017900)" "$(d 5h) $(d "  3%")$(d " ( 4h)")"
        eq "$(five 31 999940)" "$(d 5h) $(d " 31%")$(d " ( 0m)")"
        eq "$(five 50 '"soon"')" "$(d 5h) $(c 32 " 50%")"
        eq "$(five 95 '"soon"')" "$(d 5h) $(c 31 " 95%")"
        eq "$(r '["limits"]' '{"rate_limits":{"five_hour":{},"seven_day":{"used_percentage":92,"resets_at":1086400}}}')" "$(d 7d) $(c 31 " 92%")$(d " ( 1d)")"

        eq "$(r '["account","model","context","tokens","limits"]' '{"model":{"display_name":"Opus 5.5"}}')" "$(d private)$S$(d "Opus 5.5")"
        eq "$(r '["model","context","tokens"]' '{"model":{"display_name":"Opus 5.5"},"context_window":{"used_percentage":null,"total_input_tokens":0,"total_output_tokens":0}}')" "$(d "Opus 5.5")"

        eq "$(r '["account",{"command":"echo hi"}]' 'not json')" "$(d private)$S$(d hi)"
        eq "$(r '["account",{"command":"echo hi"}]' "")" "$(d private)$S$(d hi)"

        tok() { r '["tokens"]' '{"context_window":{'"$1"'}}'; }
        eq "$(tok '"total_input_tokens":500,"total_output_tokens":450')" "$(d "  950 tok")"
        eq "$(tok '"total_input_tokens":1150000,"total_output_tokens":100000')" "$(d " 1.2M tok")"
        eq "$(tok '"total_input_tokens":2000000')" "$(d " 2.0M tok")"
        eq "$(tok '"total_input_tokens":0,"total_output_tokens":0')" ""

        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":0.4167}}')" "$(d '$0.42')"
        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":12.5}}')" "$(d '$12.50')"
        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":"x"}}')" ""

        long=$(printf 'a%.0s' $(seq 70))
        eq "$(r '["model"]' '{"model":{"display_name":"'$long'\u001b[2J"}}')" "$(d "$(printf 'a%.0s' $(seq 60))")"

        eq "$(r '[{"command":"printf \"a\\nb\""},{"command":"jq -r .model.display_name"}]' '{"model":{"display_name":"M"}}')" "$(d a)$S$(d M)"
        start=$(date +%s)
        eq "$(r '["account",{"command":"sleep 5; echo late"}]' '{}')" "$(d private)"
        [ $(( $(date +%s) - start )) -le 4 ] || fail slow custom part not cut

        jq '.colors.normal = "1;34" | .context.warn = 60000' style.json > s2 && mv s2 style.json
        eq "$(ctx 60000)" "$(d ctx) $(c 33 " 60k")"
        eq "$(five 50 1007800)" "$(d 5h) $(c '1;34' " 50%")$(d " ( 2h)")"

        git -C repo -c user.name=t -c user.email=t@t commit -q --allow-empty -m x
        git -C repo checkout -q --detach
        eq "$(r '["branch"]' '{"workspace":{"current_dir":"'$PWD/repo'"}}')" "$(d "$(git -C repo rev-parse --short=7 HEAD)")"
        eq "$(r '["branch"]' '{"workspace":{"current_dir":"/nonexistent"}}')" ""
        touch $out
    ''
