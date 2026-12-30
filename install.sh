#!/usr/bin/env bash
# Installs the code-review-and-tests skill into a project (macOS / Linux).
#
# Usage: install.sh [project-path] [cursor|claude|both] [--force]
#   project-path  project root to install into (default: current directory)
#   tool          cursor (default, also Grok Build) -> .cursor/, claude -> .claude/, both -> both
#   --force       overwrite agent files that already exist with the same name
#
# Safe to run again. The installer does not edit .gitignore.
set -euo pipefail

SKILL_NAME="code-review-and-tests"
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() { sed -n '2,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

PROJECT=""
TOOL=""
FORCE=0
for arg in "$@"; do
  case "$arg" in
    -h|--help) usage; exit 0 ;;
    -f|--force) FORCE=1 ;;
    cursor|claude|both) TOOL="$arg" ;;
    -*) echo "Unknown option: $arg" >&2; usage; exit 2 ;;
    *)
      if [ -z "$PROJECT" ]; then PROJECT="$arg"
      elif [ -z "$TOOL" ]; then echo "Unknown tool: $arg (use cursor, claude or both)" >&2; exit 2
      else echo "Too many arguments: $arg" >&2; exit 2
      fi ;;
  esac
done
PROJECT="${PROJECT:-$PWD}"
TOOL="${TOOL:-cursor}"

# ---------- checks ----------
if ! command -v node >/dev/null 2>&1; then
  echo "Node.js was not found. Install Node 18 or newer, then run this again." >&2; exit 1
fi
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]')"
if [ "$NODE_MAJOR" -lt 18 ]; then
  echo "Node $(node -v) is too old. This skill needs Node 18 or newer." >&2; exit 1
fi
if [ ! -d "$PROJECT" ]; then
  echo "Project folder not found: $PROJECT" >&2; exit 1
fi
PROJECT="$(cd "$PROJECT" && pwd)"
for f in SKILL.md scripts/check-findings.mjs; do
  if [ ! -e "$SRC/$f" ]; then echo "Missing $f next to this script. Run the installer from the full $SKILL_NAME folder." >&2; exit 1; fi
done

INSTALLED=()
SKIPPED=()

copy_file() { # src dst  (agent files are protected unless --force)
  local src="$1" dst="$2" kind="${3:-normal}"
  mkdir -p "$(dirname "$dst")"
  if [ "$kind" = agent ] && [ -e "$dst" ] && [ "$FORCE" -ne 1 ]; then
    if cmp -s "$src" "$dst"; then SKIPPED+=("${dst#$PROJECT/} (already up to date)")
    else SKIPPED+=("${dst#$PROJECT/} (exists and differs; use --force to overwrite)"); fi
    return
  fi
  cp "$src" "$dst"
  INSTALLED+=("${dst#$PROJECT/}")
}

copy_dir() { # src dst
  local src="$1" dst="$2" f
  mkdir -p "$dst"
  while IFS= read -r -d '' f; do
    mkdir -p "$dst/$(dirname "${f#$src/}")"
    cp "$f" "$dst/${f#$src/}"
  done < <(find "$src" -type f -print0)
  INSTALLED+=("${dst#$PROJECT/}/")
}

install_into() { # tool-dir-name  (.cursor or .claude)
  local d="$PROJECT/$1"
  mkdir -p "$d/skills/$SKILL_NAME"
  cp "$SRC/SKILL.md" "$d/skills/$SKILL_NAME/SKILL.md"; INSTALLED+=("$1/skills/$SKILL_NAME/SKILL.md")
  copy_dir "$SRC/templates" "$d/skills/$SKILL_NAME/templates"
  copy_dir "$SRC/scripts" "$d/skills/$SKILL_NAME/scripts"
  local a
  for a in "$SRC"/agents/*.md; do copy_file "$a" "$d/agents/$(basename "$a")" agent; done
}

echo "Installing $SKILL_NAME into $PROJECT (tool: $TOOL)"
case "$TOOL" in
  cursor) install_into .cursor ;;
  claude) install_into .claude ;;
  both) install_into .cursor; install_into .claude ;;
esac

echo
echo "Installed / updated:"
for x in "${INSTALLED[@]}"; do echo "  + $x"; done
if [ "${#SKIPPED[@]}" -gt 0 ]; then echo "Skipped:"; for x in "${SKIPPED[@]}"; do echo "  - $x"; done; fi
cat <<EOF

Done. Next steps:
  1. Restart Cursor / Grok Build / Claude Code so it loads the new files.
  2. Ask: "Review this code and add tests"
  3. Answer what the feature should do when asked (or say you have no spec).
EOF
