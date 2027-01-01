#!/usr/bin/env bash
dir=$1
plan=$2

mkdir -p "$dir"
chmod 700 "$dir"
mkdir -p "$dir/plugins"

settings=$dir/settings.json
markets=$dir/plugins/known_marketplaces.json
claude=$dir/.claude.json
record=$dir/claude-setup.json

current() {
    if [ ! -e "$1" ]; then
        echo '{}'
    elif jq -e 'type == "object"' "$1" >/dev/null 2>&1; then
        cat "$1"
    else
        echo "claude-setup: $1: not valid JSON, left unchanged" >&2
        exit 1
    fi
}

trap 'rm -f "$settings.new" "$markets.new" "$claude.new" "$record.new"' EXIT

stage() {
    (umask 077 && printf '%s\n' "$2" >"$1.new")
}

record_now=$(current "$record")
declared=$(jq -c '
    .[0] as $p
    | $p.settings + (if $p.statusLine != null and ($p.settings | has("statusLine") | not) then {statusLine: $p.statusLine} else {} end)
' --slurp "$plan")

new_settings=$(current "$settings" | jq --slurpfile p "$plan" --argjson rec "$record_now" --argjson decl "$declared" '
    def leaves: to_entries[] | .key as $k | if (.value | type) == "object" and (.value | length) > 0 then .value | leaves | [$k] + . else [$k] end;
    def prune($path): if ($path | length) > 1 and getpath($path[:-1]) == {} then delpaths([$path[:-1]]) | prune($path[:-1]) else . end;
    $p[0] as $p
    | ($rec.settings // {}) as $old
    | [$decl | leaves] as $keep
    | reduce ($old | leaves) as $path (.;
        if any($keep[]; . == $path) or (try getpath($path) catch null) != ($old | getpath($path)) then .
        else delpaths([$path]) | prune($path) end)
    | . * $decl
    | .enabledPlugins = (
        ((.enabledPlugins // {}) | with_entries(select(.key | endswith("@claude-setup") | not)))
        + ($p.plugins | map({key: "\(.)@claude-setup", value: true}) | from_entries))
    | if .enabledPlugins == {} then del(.enabledPlugins) else . end
    | if $p.marketplace != null then
        .extraKnownMarketplaces["claude-setup"] = {source: {source: "directory", path: $p.marketplace}}
      elif has("extraKnownMarketplaces") then
        .extraKnownMarketplaces |= del(.["claude-setup"])
      else . end
    | (($rec.deny // []) - $p.deny) as $dropped
    | if has("permissions") and (.permissions | has("deny")) then .permissions.deny -= $dropped else . end
    | if ($p.deny | length) > 0 then .permissions.deny = (((.permissions.deny // []) + $p.deny) | unique)
      elif .permissions.deny == [] then del(.permissions.deny) | prune(["permissions", "deny"])
      else . end
')

new_markets=$(current "$markets" | jq --slurpfile p "$plan" '
    $p[0].marketplace as $m
    | if $m != null then
        .["claude-setup"] = {source: {source: "directory", path: $m}, installLocation: $m, lastUpdated: "1970-01-01T00:00:00Z", autoUpdate: false}
      else del(.["claude-setup"]) end
')

owned=$(jq -c '.mcpServers // []' <<<"$record_now")
new_claude=$(current "$claude" | jq --slurpfile p "$plan" --argjson owned "$owned" '
    .mcpServers = (((.mcpServers // {}) | with_entries(select(.key as $k | $owned | index($k) | not))) + $p[0].mcpServers)
')
new_record=$(jq -n --slurpfile p "$plan" --argjson decl "$declared" '{mcpServers: ($p[0].mcpServers | keys), settings: $decl, deny: $p[0].deny}')

stage "$settings" "$new_settings"
stage "$markets" "$new_markets"
stage "$claude" "$new_claude"
stage "$record" "$new_record"
for f in "$settings" "$markets" "$claude" "$record"; do
    mv -f "$f.new" "$f"
done
