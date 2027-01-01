#!/usr/bin/env bash
plan=$1
input=$(cat || true)
now=${CLAUDE_SETUP_NOW:-$(date +%s)}
account=${CLAUDE_SETUP_ACCOUNT:-}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# shellcheck disable=SC2016
program='
.style as $style
| def safe: tostring | gsub("[\u0000-\u001f\u007f]"; "") | .[0:60];
def num: if type == "number" then . else null end;
def paint($c): if . == "" then "" else "\u001b[\($c)m\(.)\u001b[0m" end;
def lab: paint($style.colors.label);
def pad($n): if length >= $n then . else ([range($n - length)] | map(" ") | join("")) + . end;
def level($v; $t): if $v >= $t.bad then "bad" elif $v >= $t.warn then "warn" elif $v < $t.low then "low" else "normal" end;
def judged($lvl): paint($style.colors[$lvl]);
def short:
  if . < 1000 then "\(.)"
  elif . < 1000000 then "\(. / 1000 | floor)k"
  else ((. / 100000 | if . - floor == 0.5 and (floor % 2 == 0) then floor else round end) / 10 | tostring | if test("\\.") then . else . + ".0" end) + "M" end;
def until($d; $days):
  if $d <= 0 then "0m"
  elif $days and $d >= 86400 then "\($d / 86400 | floor)d"
  elif $d < 3600 then "\($d / 60 | floor)m"
  else "\($d / 3600 | floor)h" end;
def limit($doc; $k; $label; $days; $win):
  (try ($doc.rate_limits[$k].used_percentage | num) catch null) as $used
  | if $used == null then ""
    else
      ([([$used, 0] | max), 100] | min | round) as $p
      | (try ($doc.rate_limits[$k].resets_at | num) catch null) as $at
      | (if $at == null then $p
         else ([([$win - ($at - $now), $win / 20] | max), $win] | min) as $el | $p * $win / $el end) as $proj
      | (if $p >= $style.limits.full then "bad"
         elif $at == null then level($p; {low: 0, warn: 70, bad: 90})
         else level($proj; $style.limits) end) as $lvl
      | ($label | lab) + " " + ("\($p)%" | pad(4) | judged($lvl))
        + (if $at == null then "" else " (\(until($at - $now; $days) | pad(3)))" | lab end)
    end;
def context($doc):
  ($doc.context_window // {}) as $w
  | (try ($w.used_percentage | num) catch null) as $pct
  | (try ($w.context_window_size | num) catch null) as $size
  | (try (if ($w.current_usage | type) == "object" then
        [$w.current_usage | .input_tokens, .cache_creation_input_tokens, .cache_read_input_tokens | num // 0] | add
      else null end) catch null) as $cur
  | (if $cur != null then $cur elif $pct != null and $size != null then $pct * $size / 100 else null end) as $tok
  | if $tok != null then ($tok | floor) as $t | "ctx" | lab | . + " " + ($t | short | pad(4) | judged(level($t; $style.context)))
    elif $pct != null then ([([$pct, 0] | max), 100] | min | round) as $p
      | "ctx" | lab | . + " " + ("\($p)%" | pad(4) | judged(level($p; {low: 25, warn: 45, bad: 65})))
    else "" end;
def tokens($doc):
  ((try ($doc.context_window.total_input_tokens | num) catch null) // 0 | floor)
  + ((try ($doc.context_window.total_output_tokens | num) catch null) // 0 | floor)
  | if . <= 0 then "" else "\(short | pad(5)) tok" | lab end;
def cost($doc):
  (try ($doc.cost.total_cost_usd | num) catch null) as $c
  | if $c == null then ""
    else ($c * 100 | round) as $x
      | "$\($x / 100 | floor).\($x % 100 | tostring | if length < 2 then "0" + . else . end)" | lab end;
def cwd($doc):
  (try ($doc.workspace.current_dir | strings) catch null) as $w
  | if $w != null and $w != "" then $w else (try ($doc.cwd | strings) catch null) // "" end;

($in | try fromjson catch {} | if type == "object" then . else {} end) as $doc
| .parts
| to_entries[]
| .key as $k
| .value
| if type == "object" then "C\t\($k)"
  elif . == "branch" then "B\t\(cwd($doc))"
  else "T\t" + (
    if . == "account" then $account | safe | lab
    elif . == "model" then (try ($doc.model.display_name | strings) catch null) // "" | safe | lab
    elif . == "context" then context($doc)
    elif . == "tokens" then tokens($doc)
    elif . == "cost" then cost($doc)
    elif . == "limits" then limit($doc; "five_hour"; "5h"; false; 18000) + "\n" + limit($doc; "seven_day"; "7d"; true; 604800)
    else "" end
    | split("\n") | join("\nT\t"))
  end
'
mapfile -t lines < <(jq -r --arg in "$input" --argjson now "$now" --arg account "$account" "$program" "$plan")
label=$(jq -r '.style.colors.label' "$plan")
on=$'\e['"${label}m" off=$'\e[0m'

i=0
for line in "${lines[@]}"; do
    case $line in
        C*)
            cmd=$(jq -r ".parts[${line#C?}].command" "$plan")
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
        *)
            text=$(jq -Rr 'gsub("[\u0000-\u001f\u007f]"; "") | .[0:60]' <"$tmp/$i" 2>/dev/null || true)
            [ -n "$text" ] && text=$on$text$off
            ;;
    esac
    if [ -n "$text" ]; then
        out=${out:+$out$on · $off}$text
    fi
    i=$((i + 1))
done
printf '%s\n' "$out"
