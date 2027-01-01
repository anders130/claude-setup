{
    pkgs,
    hm,
}: let
    home = hm {
        programs.claude-setup = {
            enable = true;
            browser = ["echo" "shared"];
            accounts = {
                private = {};
                work.browser = ["echo" "-P" "work"];
            };
        };
    };
    plain = hm {
        programs.claude-setup = {
            enable = true;
            accounts.private = {};
        };
    };
    bin = act: "${act.activationPackage}/home-path/bin";
in
    pkgs.runCommand "claude-setup-browser" {} ''
        shim() { grep -o '/nix/store/[^:'"'"']*-claude-setup-xdg-open-[^/]*/bin' "$(readlink -f "$1")"; }
        mkdir real
        printf '#!/bin/sh\necho real "$@"\n' > real/xdg-open
        chmod +x real/xdg-open
        open() { PATH="$(shim "$1"):$PWD/real:${pkgs.coreutils}/bin:${pkgs.gnused}/bin" xdg-open "$2"; }

        [ "$(open ${bin home}/claude-work https://example.com/a)" = "-P work https://example.com/a" ]
        [ "$(open ${bin home}/claude-private http://example.com)" = "shared http://example.com" ]
        [ "$(open ${bin home}/claude-work notes.txt)" = "real notes.txt" ]
        grep -q '^export PATH=/nix/store/.*-claude-setup-xdg-open-work/bin' "$(readlink -f ${bin home}/claude-work)"
        if grep -q xdg-open "$(readlink -f ${bin plain}/claude-private)"; then echo "shim without browser" >&2; exit 1; fi
        test ! -e ${bin home}/xdg-open
        touch $out
    ''
