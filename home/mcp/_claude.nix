{
    lib,
    pkgs,
}: let
    fail = server: name: file: ''
        echo ${lib.escapeShellArg "claude-setup: ${server}: cannot read secret ${name} from ${toString file}"} >&2
        exit 1
    '';
    read = server: name: secret: var: ''
        ${var}=$(cat -- ${lib.escapeShellArg secret.file} 2>/dev/null) || { ${fail server name secret.file} }
    '';
    export = server: name: secret:
        if secret.as == "file"
        then ''
            [ -r ${lib.escapeShellArg secret.file} ] || { ${fail server name secret.file} }
            export ${name}=${lib.escapeShellArg secret.file}
        ''
        else read server name secret "v" + "export ${name}=\"$v\"\n";
    stdio = server: s:
        pkgs.writeShellScript "claude-setup-mcp-${server}" ''
            ${lib.concatStrings (lib.mapAttrsToList (export server) s.secrets)}
            exec ${lib.escapeShellArg s.command} "$@"
        '';
    headers = server: s: let
        secrets = lib.imap0 (i: name: {
            inherit name;
            var = "v${toString i}";
            secret = s.secrets.${name};
        }) (lib.attrNames s.secrets);
    in
        pkgs.writeShellScript "claude-setup-mcp-${server}-headers" ''
            ${lib.concatMapStrings (e: read server e.name e.secret e.var) secrets}
            exec ${lib.getExe pkgs.jq} -n \
                ${lib.concatMapStringsSep " " (e: "--arg ${e.var} ${lib.escapeShellArg e.secret.prefix}\"\$${e.var}\"") secrets} \
                ${lib.escapeShellArg "{${lib.concatMapStringsSep ", " (e: "${builtins.toJSON e.name}: \$${e.var}") secrets}}"}
        '';
in
    name: s: let
        base = removeAttrs s ["allow" "secrets"];
        secret = s.secrets != {};
    in
        if s ? command
        then base // {type = s.type or "stdio";} // lib.optionalAttrs secret {command = "${stdio name s}";}
        else base // {type = s.type or "http";} // lib.optionalAttrs secret {headersHelper = "${headers name s}";}
