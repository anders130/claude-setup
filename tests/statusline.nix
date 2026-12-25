{pkgs, ...}: let
    statusline = pkgs.lib.getExe (import ../home/statusline/_package.nix pkgs);
in
    pkgs.runCommand "claude-setup-statusline" {nativeBuildInputs = [pkgs.git];} ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        export CLAUDE_SETUP_NOW=1000000 CLAUDE_SETUP_ACCOUNT=private
        r() { printf '%s' "$1" > parts.json; printf '%s' "$2" | ${statusline} parts.json; }
        eq() { [ "$1" = "$2" ] || fail "got '$1' want '$2'"; }
        Y=$'\e[33m' R=$'\e[31m' N=$'\e[0m'

        git init -q -b master repo
        full='{"model":{"display_name":"Opus 5.5"},"context_window":{"used_percentage":23.4,"total_input_tokens":40000,"total_output_tokens":8500},"rate_limits":{"five_hour":{"used_percentage":31,"resets_at":1007800},"seven_day":{"used_percentage":12,"resets_at":1356400}},"workspace":{"current_dir":"'$PWD/repo'"}}'
        eq "$(r '["account","model","context","tokens","limits","branch"]' "$full")" \
          "private · Opus 5.5 · ctx 23% · 48k tok · 5h 31% (2h) · 7d 12% (4d) · master"

        eq "$(r '["context"]' '{"context_window":{"used_percentage":72}}')" "ctx ''${Y}72%''${N}"
        eq "$(r '["context"]' '{"context_window":{"used_percentage":95}}')" "ctx ''${R}95%''${N}"
        eq "$(r '["limits"]' '{"rate_limits":{"five_hour":{"used_percentage":90,"resets_at":1007200},"seven_day":{}}}')" "5h ''${R}90%''${N} (2h)"

        eq "$(r '["account","model","context","tokens","limits"]' '{"model":{"display_name":"Opus 5.5"}}')" "private · Opus 5.5"
        eq "$(r '["model","context","tokens"]' '{"model":{"display_name":"Opus 5.5"},"context_window":{"used_percentage":null,"total_input_tokens":0,"total_output_tokens":0}}')" "Opus 5.5"

        eq "$(r '["account",{"command":"echo hi"}]' 'not json')" "private · hi"
        eq "$(r '["account",{"command":"echo hi"}]' "")" "private · hi"

        five() { r '["limits"]' '{"rate_limits":{"five_hour":{"used_percentage":31,"resets_at":'"$1"'},"seven_day":{}}}'; }
        eq "$(five 999940)" "5h 31% (0m)"
        eq "$(five 1002700)" "5h 31% (45m)"
        eq "$(five '"soon"')" "5h 31%"
        eq "$(r '["limits"]' '{"rate_limits":{"five_hour":{},"seven_day":{"used_percentage":12,"resets_at":1018000}}}')" "7d 12% (5h)"

        tok() { r '["tokens"]' '{"context_window":{'"$1"'}}'; }
        eq "$(tok '"total_input_tokens":500,"total_output_tokens":450')" "950 tok"
        eq "$(tok '"total_input_tokens":1150000,"total_output_tokens":100000')" "1.2M tok"
        eq "$(tok '"total_input_tokens":2000000')" "2.0M tok"
        eq "$(tok '"total_input_tokens":5')" "5 tok"
        eq "$(tok '"total_input_tokens":0,"total_output_tokens":0')" ""

        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":0.4167}}')" '$0.42'
        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":0}}')" '$0.00'
        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":12.5}}')" '$12.50'
        eq "$(r '["cost"]' '{"cost":{"total_cost_usd":"x"}}')" ""

        long=$(printf 'a%.0s' $(seq 70))
        eq "$(r '["model"]' '{"model":{"display_name":"'$long'\u001b[2J"}}')" "$(printf 'a%.0s' $(seq 60))"

        eq "$(r '[{"command":"printf \"a\\nb\""},{"command":"jq -r .model.display_name"}]' '{"model":{"display_name":"M"}}')" "a · M"
        start=$(date +%s)
        eq "$(r '["account",{"command":"sleep 5; echo late"}]' '{}')" "private"
        [ $(( $(date +%s) - start )) -le 4 ] || fail slow custom part not cut

        git -C repo -c user.name=t -c user.email=t@t commit -q --allow-empty -m x
        git -C repo checkout -q --detach
        eq "$(r '["branch"]' '{"workspace":{"current_dir":"'$PWD/repo'"}}')" "$(git -C repo rev-parse --short=7 HEAD)"
        eq "$(r '["branch"]' '{"workspace":{"current_dir":"/nonexistent"}}')" ""
        touch $out
    ''
