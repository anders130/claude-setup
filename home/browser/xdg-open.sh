#!/usr/bin/env bash
case "${1-}" in
    http://* | https://*) exec @browser@ "$1" ;;
esac
self=$(@dirname@ "${BASH_SOURCE[0]}")
PATH=$(printf '%s' ":$PATH:" | @sed@ "s#:$self:#:#g; s#^:##; s#:\$##")
exec xdg-open "$@"
