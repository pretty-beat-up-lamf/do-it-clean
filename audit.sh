#!/usr/bin/env bash
# Starts Claude Code under the do-it-clean lockdown. This is the only place the
# lockdown flags are written; README and test/run-test.sh both use it.
#   ./audit.sh <path-to-repo>       audit a repo
#   ./audit.sh self                 audit do-it-clean itself
# Anything after the target is passed on to claude (the test adds -p, --model, ...).
set -euo pipefail
TARGET=${1:?usage: ./audit.sh <path-to-repo> | self}
shift
if [ "$TARGET" != self ]; then
  # Full real path, worked out before the cd below so a relative path still means
  # what you typed. On Windows (Git Bash), cygpath turns /c/... into C:/..., so the
  # --add-dir folder and the path given to /do-it-clean are the same string.
  TARGET=$(cd "$TARGET" && pwd -P)
  if command -v cygpath >/dev/null 2>&1; then TARGET=$(cygpath -m "$TARGET"); fi
fi
cd "$(dirname "$0")"

# Stop early if the claude command can't sign in. Without this the session opens,
# says "Not logged in" and does nothing, which looks like the audit failed.
# Bedrock, Vertex and other providers sign in their own way, so only the
# Anthropic sign-in is checked.
command -v claude >/dev/null 2>&1 || { echo "do-it-clean: the claude command wasn't found. Install Claude Code first: https://code.claude.com" >&2; exit 1; }
if AUTH=$(claude auth status 2>&1); then :; else
  if printf '%s' "$AUTH" | grep -q '"apiProvider": *"firstParty"'; then
    echo "do-it-clean: Claude Code isn't signed in on this computer's command line." >&2
    echo "Run 'claude auth login', sign in, then run this again." >&2
    echo "(Signing in to the Claude desktop app doesn't sign in the command line.)" >&2
    exit 1
  fi
fi

# The model matters: the test records show stronger models catch more. Say which one runs.
case " $* " in
  *" --model "*) ;;
  *) echo "do-it-clean: using your default Claude Code model. To choose one, add --model <name> after the target." >&2 ;;
esac

ADD=()
[ "$TARGET" = self ] || ADD=(--add-dir "$TARGET")

# CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD=1 in your shell would load the target's
# CLAUDE.md files as instructions, not data. A settings file can't turn it off, so it's set here.
# MSYS2_ARG_CONV_EXCL stops Git Bash on Windows from rewriting "/do-it-clean ..." into a
# Windows path, which left the session idle (issue #2). Other systems ignore it.
exec env MSYS2_ARG_CONV_EXCL=/do-it-clean CLAUDE_CODE_ADDITIONAL_DIRECTORIES_CLAUDE_MD=0 claude \
  --settings .claude/audit-settings.json --strict-mcp-config \
  --disallowedTools "mcp__*" \
  --tools "Read,Glob,Grep,Edit,Write,WebFetch,Skill" \
  ${ADD[@]+"${ADD[@]}"} "$@" "/do-it-clean $TARGET"
