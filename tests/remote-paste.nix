{
    pkgs,
    hm,
}: let
    fakeClaude = pkgs.writeShellScriptBin "claude" ''
        echo "$(command -v wl-paste) ''${WAYLAND_DISPLAY-unset}"
    '';
    home = hm {
        programs.claude-setup = {
            enable = true;
            package = fakeClaude;
            remotePaste.enable = true;
            accounts = {
                private = {};
                work.remotePaste.enable = false;
            };
        };
    };
    plain = hm {
        programs.claude-setup = {
            enable = true;
            package = fakeClaude;
            accounts.private = {};
        };
    };
    bin = act: "${act.activationPackage}/home-path/bin";
    fakeWlClipboard = pkgs.writeShellScriptBin "wl-paste" ''
        echo "local ''${WAYLAND_DISPLAY-unset} $*"
    '';
    fakeSsh = pkgs.writeShellScriptBin "ssh" ''
        echo "ssh ''${SSH_AUTH_SOCK-nosock} ''${*:1:$#-1}" >&2
        PATH=$REMOTE_PATH XDG_RUNTIME_DIR=$REMOTE_RUNTIME exec ${pkgs.bash}/bin/bash -c "''${!#}"
    '';
    paste = sock:
        import ../home/remote-paste/_package.nix {
            inherit pkgs;
            wl-clipboard = fakeWlClipboard;
            openssh = fakeSsh;
            sshAuthSock = sock;
        };
    script = "${paste "keyring/ssh"}/bin/wl-paste";
    noSock = "${paste null}/bin/wl-paste";
in
    pkgs.runCommand "claude-setup-remote-paste" {nativeBuildInputs = [pkgs.python3];} ''
        fail() { echo "FAIL: $*" >&2; exit 1; }
        eq() { [ "$1" = "$2" ] || fail "got '$1', want '$2'"; }
        sock() { python3 -c 'import socket,sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$1"; }
        base=${pkgs.coreutils}/bin:${pkgs.gnugrep}/bin

        mkdir real
        printf '#!/bin/sh\necho system\n' > real/wl-paste
        chmod +x real/wl-paste
        on=$(readlink -f ${bin home}/claude-private)
        off=$(readlink -f ${bin home}/claude-work)
        shim() { case $1 in /nix/store/*-claude-setup-wl-paste/bin/wl-paste" $2") ;; *) fail "got '$1'";; esac; }
        shim "$(env -u WAYLAND_DISPLAY PATH=$PWD/real:$base $on)" wayland-1
        shim "$(WAYLAND_DISPLAY=wayland-7 PATH=$PWD/real:$base $on)" wayland-7
        eq "$(env -u WAYLAND_DISPLAY PATH=$PWD/real:$base $off)" "$PWD/real/wl-paste unset"
        if grep -q -e wl-paste -e WAYLAND_DISPLAY "$(readlink -f ${bin plain}/claude-private)"; then fail "off wrapper changed"; fi
        test ! -e ${bin home}/wl-paste

        mkdir -p run remote/bin remote/run
        sock run/wayland-0
        sock run/wayland-5
        sock remote/run/wayland-3
        mkdir run/keyring
        sock run/keyring/ssh
        printf '#!/bin/sh\necho "remote $WAYLAND_DISPLAY $*"\n' > remote/bin/wl-paste
        chmod +x remote/bin/wl-paste
        ln -s ${pkgs.dash}/bin/dash remote/bin/sh
        printf '#!/bin/sh\nprintf "%%s\\n" "$FAKE_CLIENTS"\n' > remote/bin/tmux
        chmod +x remote/bin/tmux
        export XDG_RUNTIME_DIR=$PWD/run REMOTE_RUNTIME=$PWD/remote/run REMOTE_PATH=$PWD/remote/bin:$base
        export PATH=$PWD/remote/bin:$base
        unset SSH_CONNECTION TMUX SSH_AUTH_SOCK WAYLAND_DISPLAY

        eq "$(WAYLAND_DISPLAY=wayland-1 ${script} --list-types)" "local wayland-0 --list-types"
        eq "$(WAYLAND_DISPLAY=wayland-5 ${script})" "local wayland-5 "

        got=$(SSH_CONNECTION="10.0.0.9 5 6 7" ${script} --type image/png 2>err)
        eq "$got" "remote wayland-3 --type image/png"
        grep -q -- "-o BatchMode=yes" err || fail "no BatchMode"
        grep -q -- "-o StrictHostKeyChecking=accept-new" err || fail "no accept-new"
        grep -q -- "-o ConnectTimeout=" err || fail "no ConnectTimeout"
        grep -q -- " 10.0.0.9\$" err || fail "wrong host: $(cat err)"
        grep -q "^ssh $PWD/run/keyring/ssh " err || fail "configured agent not used: $(cat err)"

        SSH_AUTH_SOCK=$PWD/run/keyring/ssh SSH_CONNECTION="10.0.0.9 5 6 7" ${noSock} 2>err >/dev/null
        grep -q "^ssh $PWD/run/keyring/ssh " err || fail "own agent not kept"
        SSH_CONNECTION="10.0.0.9 5 6 7" ${noSock} 2>err >/dev/null
        grep -q "^ssh nosock " err || fail "agent set without option"

        env -i SSH_CONNECTION="10.0.0.5 1 2 3" ${pkgs.coreutils}/bin/sleep 60 &
        laptop=$!
        env -i ${pkgs.coreutils}/bin/sleep 60 &
        desk=$!
        trap 'kill $laptop $desk' EXIT
        sleep 0.2

        got=$(TMUX=x FAKE_CLIENTS="100 $desk
        200 $laptop" SSH_CONNECTION="10.0.0.9 5 6 7" ${script} 2>err)
        eq "$got" "remote wayland-3 "
        grep -q -- " 10.0.0.5\$" err || fail "tmux client not used: $(cat err)"

        eq "$(TMUX=x FAKE_CLIENTS="300 $desk
        200 $laptop" SSH_CONNECTION="10.0.0.9 5 6 7" ${script})" "local wayland-0 "

        if SSH_CONNECTION="10.0.0.9 5 6 7" ${script} "it's" 2>/dev/null; then fail "quote accepted"; fi
        touch $out
    ''
