# Agent skills: one directory per skill under ~/.agents/skills, the shared user
# root agent CLIs scan for skills. Each entry is copied there on activation
# rather than symlinked: Autolith does not support symlinked skills, since it
# only accepts skill directories resolving inside the roots it scans. The copies
# are read-only and carry frontmatter metadata naming the dotfiles as their
# source, merged into the metadata mapping the skill already declares. That mapping is
# written as string-to-string entries, nested keys joined with dots and lists joined
# with commas, because skill readers require string values. Edits belong in this
# repository. That block goes only into copies this module makes;
# skills written directly in the shared root keep their own frontmatter. A host
# records its copies in ~/.local/state/agent-skills/copied and prunes a removed
# entry only while its marker is intact, leaving other hosts' copies and user
# replacements alone. A host without home-manager keeps its own copy inside the
# synced skill folder.
{
  flake.modules.homeManager.base =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.agentSkills;

      provenance = pkgs.writeText "agent-skill-provenance.awk" ''
        # Frontmatter provenance for the copies this module makes: writes metadata as a
        # string-to-string mapping, flattening a nested mapping the source declares (keys
        # joined with dots, lists joined with commas) and adding metadata.managed-by and
        # metadata.note.
        function scalar(value,   items, count, i, out) {
          if (value ~ /^\[.*\]$/) {
            value = substr(value, 2, length(value) - 2)
            count = split(value, items, ",")
            out = ""
            for (i = 1; i <= count; i++) {
              gsub(/^[ \t]+|[ \t]+$/, "", items[i])
              gsub(/^"|"$/, "", items[i])
              out = out (i > 1 ? ", " : "") items[i]
            }
            value = out
          }
          gsub(/"/, "'", value)
          return "\"" value "\""
        }

        { line[NR] = $0 }

        END {
          close_at = 0
          if (NR >= 2 && line[1] == "---") {
            for (i = 2; i <= NR; i++) {
              if (line[i] == "---") { close_at = i; break }
            }
          }

          meta = 0
          managed = 0
          child_indent = 0
          if (close_at) {
            for (i = 2; i < close_at; i++) {
              if (meta == 0 && line[i] ~ /^metadata:/) { meta = i }
              if (line[i] ~ /^[ \t]+managed-by[ \t]*:/) { managed = 1 }
            }
          }

          if (!close_at || managed) {
            for (i = 1; i <= NR; i++) print line[i]
            exit
          }

          entries = 0
          meta_end = close_at
          if (meta != 0) {
            depth = 0
            for (i = meta + 1; i < close_at; i++) {
              if (line[i] ~ /^[ \t]*$/) continue
              match(line[i], /^[ \t]*/)
              indent = RLENGTH
              if (indent == 0) { meta_end = i; break }
              if (child_indent == 0) child_indent = indent
              body = substr(line[i], indent + 1)
              while (depth > 0 && indent <= path_indent[depth]) depth--
              colon = index(body, ":")
              key = substr(body, 1, colon - 1)
              value = substr(body, colon + 1)
              sub(/^[ \t]+/, "", value)
              sub(/[ \t]+$/, "", value)
              path = (depth > 0 ? path_key[depth] "." : "") key
              if (value == "") {
                depth++
                path_key[depth] = path
                path_indent[depth] = indent
                continue
              }
              entries++
              entry[entries] = path ": " scalar(value)
            }
          }

          pad = ""
          for (i = 1; i <= child_indent; i++) pad = pad " "
          if (pad == "") pad = "  "

          for (i = 1; i <= NR; i++) {
            if (meta != 0 && i > meta && i < meta_end) continue
            if (meta == 0 && i == close_at) {
              print "metadata:"
              print pad "managed-by: \"~/.dotfiles\""
              print pad "note: \"Copied from the dotfiles on activation. Edit the source there; changes made here are overwritten.\""
            }
            print line[i]
            if (meta != 0 && i == meta) {
              for (j = 1; j <= entries; j++) print pad entry[j]
              print pad "managed-by: \"~/.dotfiles\""
              print pad "note: \"Copied from the dotfiles on activation. Edit the source there; changes made here are overwritten.\""
            }
          }
        }
      '';

      managedSkill = pkgs.writeText "agent-skill-managed.awk" ''
        NR == 1 {
          if ($0 != "---") exit
          next
        }
        $0 == "---" { closed = 1; exit }
        /^metadata:[ \t]*(#.*)?$/ {
          in_metadata = 1
          child_indent = -1
          next
        }
        in_metadata {
          match($0, /^[ \t]*/)
          indent = RLENGTH
          content = substr($0, indent + 1)
          if (content == "" || content ~ /^#/) next
          if (indent == 0) {
            in_metadata = 0
            next
          }
          if (child_indent < 0) child_indent = indent
          if (indent == child_indent && content ~ /^managed-by:[ \t]*("~\/\.dotfiles"|~\/\.dotfiles)[ \t]*(#.*)?$/) {
            managed = 1
          }
        }
        END { exit(closed && managed ? 0 : 1) }
      '';

      currentSkills = lib.concatStringsSep "\n" (
        map (name: "  ${lib.escapeShellArg name}") (lib.attrNames cfg)
      );

      copySkill = name: source: ''
        SKILL_TARGET="$HOME/.agents/skills/${name}"
        # An earlier activation symlinked this skill; a copy replaces the link.
        if [ -L "$SKILL_TARGET" ]; then
          rm "$SKILL_TARGET"
        fi
        mkdir -p "$SKILL_TARGET"
        cp -rT --remove-destination --no-preserve=mode,ownership ${lib.escapeShellArg (toString source)} "$SKILL_TARGET"
        if [ -f "$SKILL_TARGET/SKILL.md" ]; then
          ${pkgs.gawk}/bin/awk -f ${provenance} "$SKILL_TARGET/SKILL.md" > "$SKILL_TARGET/SKILL.md.tmp"
          mv "$SKILL_TARGET/SKILL.md.tmp" "$SKILL_TARGET/SKILL.md"
        fi
        ${pkgs.findutils}/bin/find "$SKILL_TARGET" -type f -exec ${pkgs.coreutils}/bin/chmod a-w {} +
      '';
    in
    {
      options.my.agentSkills = lib.mkOption {
        type = lib.types.attrsOf lib.types.path;
        default = { };
        description = "Skill directories copied read-only into ~/.agents/skills on activation, keyed by the directory name each skill takes";
      };

      config.home.activation.agentSkills = lib.hm.dag.entryAfter [ "writeBoundary" ] (
        ''
          SKILL_ROOT="$HOME/.agents/skills"
          AGENT_SKILLS_MANIFEST="$HOME/.local/state/agent-skills/copied"
          CURRENT_SKILLS=(
          ${currentSkills}
          )
          PREVIOUS_SKILLS=()
          if [ -f "$AGENT_SKILLS_MANIFEST" ]; then
          while IFS= read -r -d $'\0' SKILL_NAME; do
              PREVIOUS_SKILLS+=("$SKILL_NAME")
            done < "$AGENT_SKILLS_MANIFEST"
          fi

          mkdir -p "$SKILL_ROOT"
          for STALE_NAME in "''${PREVIOUS_SKILLS[@]}"; do
            case "$STALE_NAME" in
              "" | "." | ".." | */*) continue ;;
            esac
            KEEP=0
            for CURRENT_NAME in "''${CURRENT_SKILLS[@]}"; do
              if [ "$STALE_NAME" = "$CURRENT_NAME" ]; then
                KEEP=1
                break
              fi
            done
            if [ "$KEEP" -eq 1 ]; then
              continue
            fi
            SKILL_DIR="$SKILL_ROOT/$STALE_NAME"
            if [ ! -d "$SKILL_DIR" ] || [ -L "$SKILL_DIR" ]; then
              continue
            fi
            if [ ! -f "$SKILL_DIR/SKILL.md" ] || [ -L "$SKILL_DIR/SKILL.md" ]; then
              continue
            fi
            if ! ${pkgs.gawk}/bin/awk -f ${managedSkill} "$SKILL_DIR/SKILL.md"; then
              continue
            fi
            ${pkgs.coreutils}/bin/chmod -R u+w -- "$SKILL_DIR"
            ${pkgs.coreutils}/bin/rm -rf -- "$SKILL_DIR"
          done
        ''
        + lib.concatStringsSep "\n" (lib.mapAttrsToList copySkill cfg)
        + ''
          mkdir -p "''${AGENT_SKILLS_MANIFEST%/*}"
          if [ "''${#CURRENT_SKILLS[@]}" -gt 0 ]; then
            printf '%s\0' "''${CURRENT_SKILLS[@]}" > "$AGENT_SKILLS_MANIFEST.tmp"
          else
            : > "$AGENT_SKILLS_MANIFEST.tmp"
          fi
          mv "$AGENT_SKILLS_MANIFEST.tmp" "$AGENT_SKILLS_MANIFEST"
        ''
      );
    };
}
