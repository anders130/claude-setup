{final, ...}: extensions: let
    specify = final.llm-agents.spec-kit.overrideAttrs {dontCheckPythonMetadata = true;};
in {
    name = "speckit";
    packages = with final; [bash git jq specify];
    src =
        final.runCommand "claude-plugin-speckit"
        {
            nativeBuildInputs = [
                specify
                final.git
            ];
            inherit extensions;
        }
        ''
            export HOME=$TMPDIR/home
            mkdir -p $HOME/p && cd $HOME/p
            git init -q
            specify init --here --integration claude --ignore-agent-tools --force >/dev/null
            chmod -R u+w .
            n=0
            for ext in $extensions; do
              n=$((n + 1))
              cp -r "$ext" $TMPDIR/ext-$n
              chmod -R u+w $TMPDIR/ext-$n
              specify extension add $TMPDIR/ext-$n --dev --force >/dev/null
            done
            if [ "$n" -gt 0 ]; then
              specify integration upgrade claude --force >/dev/null
              chmod -R u+w .
            fi

            mkdir -p $out/.claude-plugin $out/skills
            cp -r .specify/scripts $out/scripts
            cp -r .specify/templates $out/templates
            exts=
            if [ "$n" -gt 0 ]; then
              cp -r .specify/extensions $out/extensions
              cp .specify/extensions.yml $out/extensions.yml
              for d in $out/extensions/*/; do
                id=''${d%/}; id=''${id##*/}
                exts="$exts''${exts:+\|}$id"
              done
            fi
            substituteInPlace $out/scripts/bash/common.sh \
              --replace-fail 'local core="$base/''${template_name}.md"' \
                'local core="$base/''${template_name}.md"; [ -f "$core" ] || core="'"$out"'/templates/''${template_name}.md"'

            steps=
            for d in .claude/skills/speckit-*; do
              step=''${d##*/speckit-}
              steps="$steps''${steps:+\|}$step"
            done
            extSed=()
            if [ -n "$exts" ]; then
              extSed=(
                -e 's#\.specify/extensions/\('"$exts"'\)/#'"$out"'/extensions/\1/#g'
                -e 's#/speckit\.\('"$exts"'\)\.\([a-z0-9-]*\)#/speckit:\1-\2#g'
                -e 's#`\.specify/extensions\.yml` exists in the project root\.#`.specify/extensions.yml` exists in the project root; if it does not, use `'"$out"'/extensions.yml` (the hooks of the extensions built into this plugin) in its place.#'
              )
            fi
            for d in .claude/skills/speckit-*; do
              step=''${d##*/speckit-}
              mkdir $out/skills/$step
              sed -e 's#^name: \("\?\)speckit-'"$step"'\("\?\)$#name: \1'"$step"'\2#' \
                  -e 's#\.specify/scripts/bash/#'"$out"'/scripts/bash/#g' \
                  -e 's#\.specify/templates/#'"$out"'/templates/#g' \
                  "''${extSed[@]}" \
                  -e 's#/speckit-\('"$steps"'\)\b#/speckit:\1#g' \
                  -e 's#/speckit\.\('"$steps"'\)\b#/speckit:\1#g' \
                  -e 's#replace dots (`\.`) with hyphens (`-`)\. For example, `speckit\.git\.commit` → `/speckit-git-commit`\.#drop the `speckit.` prefix, replace the remaining dots (`.`) with hyphens (`-`) and invoke it as `/speckit:<that>`. For example, `speckit.git.commit` → `/speckit:git-commit`.#g' \
                  $d/SKILL.md > $out/skills/$step/SKILL.md
            done
            test -n "$steps"
            if grep -rq 'replace dots (`.`) with hyphens (`-`). For example, `speckit.git.commit` → `/speckit-git-commit`' $out/skills ||
              ! grep -rqF '`speckit.git.commit` → `/speckit:git-commit`' $out/skills; then
              echo "speckit: the hook invocation rule was not rewritten" >&2
              exit 1
            fi
            if [ -n "$exts" ]; then
              if grep -rq '\.specify/extensions/' $out/skills; then
                echo "speckit: an extension path was not rewritten" >&2
                exit 1
              fi
              grep -rqF "$out/extensions.yml" $out/skills || {
                echo "speckit: no skill reads the plugin's extensions.yml" >&2
                exit 1
              }
            fi
            if grep -rqE '^name: "?speckit-' $out/skills; then
              echo "speckit: a skill kept its speckit- name" >&2
              exit 1
            fi
            if grep -rqE "/speckit-($(echo "$steps" | sed 's/\\|/|/g'))\b" $out/skills; then
              echo "speckit: a /speckit-<step> reference was not rewritten" >&2
              exit 1
            fi
            cat > $out/.claude-plugin/plugin.json <<EOF
            {"name": "speckit", "version": "${specify.version}", "description": "Spec Kit: spec-driven development (/speckit:specify, /speckit:plan, /speckit:tasks, /speckit:implement)"}
            EOF
        '';
}
