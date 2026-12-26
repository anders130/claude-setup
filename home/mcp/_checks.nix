lib: servers:
lib.concatLists (lib.mapAttrsToList (server: s:
        lib.concatLists (lib.mapAttrsToList (name: secret: let
                at = "programs.claude-setup: mcpServers.${server}.secrets.${name}";
            in [
                {
                    assertion = !lib.isPath secret.file;
                    message = ''${at}.file: give the path as a string ("/run/..."); a Nix path would copy the secret into the store'';
                }
                {
                    assertion = lib.isPath secret.file || lib.hasPrefix "/" secret.file;
                    message = ''${at}.file: "${toString secret.file}" is not an absolute path'';
                }
                {
                    assertion = secret."in" != "query";
                    message = "${at}: query secrets are not supported";
                }
                {
                    assertion = !(s ? command) || import ../_lib/identifier.nix name;
                    message = "${at}: not a valid variable name for a stdio server";
                }
            ])
            s.secrets))
    servers)
