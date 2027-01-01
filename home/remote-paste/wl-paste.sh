#!/usr/bin/env bash
runtime=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}

from=${SSH_CONNECTION:-}
if [ -n "${TMUX:-}" ]; then
    pid=$(tmux list-clients -F '#{client_activity} #{client_pid}' 2>/dev/null | sort -n | tail -n 1 | cut -d ' ' -f 2) || pid=
    if [ -n "$pid" ] && [ -r "/proc/$pid/environ" ]; then
        from=$(tr '\0' '\n' <"/proc/$pid/environ" | sed -n 's/^SSH_CONNECTION=//p')
    fi
fi

if [ -z "$from" ]; then
    case ${WAYLAND_DISPLAY:-} in
        /*) current=$WAYLAND_DISPLAY ;;
        *) current=$runtime/${WAYLAND_DISPLAY:-} ;;
    esac
    if [ -z "${WAYLAND_DISPLAY:-}" ] || [ ! -S "$current" ]; then
        WAYLAND_DISPLAY=$(find "$runtime" -maxdepth 1 -type s -name 'wayland-*' -printf '%f\n' 2>/dev/null | sort | head -n 1) || true
        export WAYLAND_DISPLAY
    fi
    exec "$CLAUDE_SETUP_WL_PASTE" "$@"
fi

quoted=
for arg in "$@"; do
    case $arg in
        *\'* | *\\*)
            echo "wl-paste: argument not supported over SSH: $arg" >&2
            exit 2
            ;;
    esac
    quoted+=" '$arg'"
done

agent=${CLAUDE_SETUP_SSH_AUTH_SOCK:-}
case $agent in
    "" | /*) ;;
    *) agent=$runtime/$agent ;;
esac
if [ ! -S "${SSH_AUTH_SOCK:-}" ] && [ -S "$agent" ]; then
    export SSH_AUTH_SOCK=$agent
fi

remote=$(
    cat <<'SH'
d=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}; for s in "$d"/wayland-*; do if [ -S "$s" ]; then WAYLAND_DISPLAY=${s##*/}; export WAYLAND_DISPLAY; break; fi; done; exec wl-paste "$@"
SH
)
exec "$CLAUDE_SETUP_SSH" -o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=accept-new -- "${from%% *}" "sh -c '$remote' sh$quoted"
