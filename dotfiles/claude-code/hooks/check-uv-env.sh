#!/usr/bin/env bash
# PreToolUse hook on Bash. Blocks every uv command that does not start with BYPASS_UV_ENV=1.
#
# Decisions:
# - uv run outside a just recipe creates the project venv as .venv inside the project. The
#   venv must live outside the project, at the path the project's justfile exports in
#   UV_PROJECT_ENVIRONMENT. Just recipes run uv inside just, so this hook does not see them.
# - Every uv command is blocked, in any folder and with any subcommand, also when the
#   command sets UV_PROJECT_ENVIRONMENT. The only way through is the bypass prefix.
# - A uv command is the word uv (with any path, with or without .exe) anywhere in the
#   command text, not only as the first word of a command. Wrappers (timeout, nice,
#   bash -c, python -m uv) do not hide it. uvx, uv.lock and paths like .../uv/envs/... are
#   not uv commands.
# - The deny message includes the value from `just --evaluate UV_PROJECT_ENVIRONMENT` when
#   the project's justfile defines it. just only runs when the hook blocks.
# - Speed: starting a process costs 30-50 ms on Windows, so the hook exits before any
#   process when the input does not contain "uv".
# - The input JSON is read with parse_json from _helpers.sh, without starting a
#   process. deny_hook prints the answer with jq and only runs when the hook blocks.
# - Portable: no machine paths, bash 3.2 features only (macOS), jq and just.
# - Bypass: prefix the command with BYPASS_UV_ENV=1.
# - Fails open: any error exits without a decision, and Claude Code runs the command.

# Setup
set -euo pipefail
source "${BASH_SOURCE[0]%/*}/_helpers.sh"

# Read input
input=$(cat)
[[ $input == *uv* ]] || exit 0

# Parse input
parse_json "$input" cwd
directory=$REPLY
parse_json "$input" command
command=$REPLY
case "$command" in
  BYPASS_UV_ENV=1*) exit 0 ;;
esac

# Find uv command
uv_word='(^|[^A-Za-z0-9_.-])uv(\.exe)?([^A-Za-z0-9_./\\:-]|$)'
[[ $command =~ $uv_word ]] || exit 0

# Deny
cd "${directory:-.}" 2>/dev/null || true
environment=$(just --evaluate UV_PROJECT_ENVIRONMENT 2>/dev/null) || environment=""
environment=${environment//$'\r'/}
if [ -n "$environment" ]; then
  deny_hook "uv commands are blocked: run outside a just recipe, uv creates .venv inside the project. Run the matching just recipe. To run uv directly, prefix the command with 'BYPASS_UV_ENV=1 UV_PROJECT_ENVIRONMENT=$environment '."
fi
deny_hook "uv commands are blocked: run outside a just recipe, uv creates .venv inside the project. Run the matching just recipe. To run uv directly, prefix the command with 'BYPASS_UV_ENV=1 UV_PROJECT_ENVIRONMENT=<local data folder>/_dev/uv/envs/<project> ' (on Windows: \$LOCALAPPDATA/_dev/uv/envs/<project>)."
