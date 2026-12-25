#!/usr/bin/env bash
parts=$1
input=$(cat || true)
now=${CLAUDE_SETUP_NOW:-$(date +%s)}
account=${CLAUDE_SETUP_ACCOUNT:-}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# shellcheck disable=SC2016
program='
def safe: tostring | gsub("[\u0000-\u001f\u007f]"; "") | .[0:60];
def num: if type == "number" then . else null end;
def pct:
  ([([., 0] | max), 100] | min | round) as $r
  | "\($r)%" as $s
  | if $r >= 90 then "\u001b[31m\($s)\u001b[0m"
    elif $r >= 70 then "\u001b[33m\($s)\u001b[0m"
    else $s end;
def until($d; $days):
  if $d <= 0 then "0m"
  elif $days and $d >= 86400 then "\($d / 86400 | floor)d"
  elif $d < 3600 then "\($d / 60 | floor)m"
  else "\($d / 3600 | floor)h" end;
def limit($doc; $k; $label; $days):
  (try ($doc.rate_limits[$k].used_percentage | num) catch null) as $p
  | if $p == null then ""
    else "\($label) \($p | pct)"
      + ((try ($doc.rate_limits[$k].resets_at | num) catch null) as $at
         | if $at == null then "" else " (\(until($at - $now; $days)))" end)
    end;
def tokens($doc):
  ((try ($doc.context_window.total_input_tokens | num) catch null) // 0 | floor)
  + ((try ($doc.context_window.total_output_tokens | num) catch null) // 0 | floor)
  | if . <= 0 then ""
    elif . < 1000 then "\(.) tok"
    elif . < 1000000 then "\(. / 1000 | floor)k tok"
    else ((. / 100000 | if . - floor == 0.5 and (floor % 2 == 0) then floor else round end) / 10 | tostring | if test("\\.") then . else . + ".0" end) + "M tok" end;
def cost($doc):
  (try ($doc.cost.total_cost_usd | num) catch null) as $c
  | if $c == null then ""
    else ($c * 100 | round) as $x
      | "$\($x / 100 | floor).\($x % 100 | tostring | if length < 2 then "0" + . else . end)" end;
def cwd($doc):
  (try ($doc.workspace.current_dir | strings) catch null) as $w
  | if $w != null and $w != "" then $w else (try ($doc.cwd | strings) catch null) // "" end;

($in | try fromjson catch {} | if type == "object" then . else {} end) as $doc
| to_entries[]
| .key as $k
| .value
| if type == "object" then "C\t\($k)"
  elif . == "branch" then "B\t\(cwd($doc))"
  else "T\t" + (
    if . == "account" then ($account | safe)
    elif . == "model" then (try ($doc.model.display_name | strings) catch null) // "" | safe
    elif . == "context" then
      ((try ($doc.context_window.used_percentage | num) catch null) as $p
       | if $p == null then "" else "ctx \($p | pct)" end)
    elif . == "tokens" then tokens($doc)
    elif . == "cost" then cost($doc)
    elif . == "limits" then limit($doc; "five_hour"; "5h"; false) + "\n" + limit($doc; "seven_day"; "7d"; true)
    else "" end
    | split("\n") | join("\nT\t"))
  end
'
mapfile -t lines < <(jq -r --arg in "$input" --argjson now "$now" --arg account "$account" "$program" "$parts")

i=0
for line in "${lines[@]}"; do
  case $line in
    C*)
      cmd=$(jq -r ".[${line#C?}].command" "$parts")
      (timeout 2 bash -c "$cmd" <<<"$input" 2>/dev/null | head -n 1 >"$tmp/$i" || true) &
      ;;
    B*)
      cwd=${line#B?}
      (
        b=$(timeout 1 git -C "${cwd:-.}" --no-optional-locks symbolic-ref --short -q HEAD 2>/dev/null) ||
          b=$(timeout 1 git -C "${cwd:-.}" --no-optional-locks rev-parse --short=7 HEAD 2>/dev/null) || b=
        printf '%s\n' "$b" >"$tmp/$i"
      ) &
      ;;
  esac
  i=$((i + 1))
done
wait

out=
i=0
for line in "${lines[@]}"; do
  case $line in
    T*) text=${line#T?} ;;
    *) text=$(jq -Rr 'gsub("[\u0000-\u001f\u007f]"; "") | .[0:60]' <"$tmp/$i" 2>/dev/null || true) ;;
  esac
  if [ -n "$text" ]; then
    out=${out:+$out · }$text
  fi
  i=$((i + 1))
done
printf '%s\n' "$out"
