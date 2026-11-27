#!/usr/bin/env bash
# PreToolUse hook on Bash. Makes every uv command use the venv outside the project.
#
# Decisions:
# - uv creates the project venv as .venv inside the project unless UV_PROJECT_ENVIRONMENT is
#   set. The venv must live outside the project, at the path the project's justfile exports in
#   UV_PROJECT_ENVIRONMENT. Just recipes run uv inside just, so this hook does not see them.
# - The hook sets the path itself, so agents never type it: it rewrites the command (updatedInput)
#   to start with export UV_PROJECT_ENVIRONMENT='<path>'; . Agents that typed the path broke it:
#   bash removes the backslashes of an unquoted Windows path, and uv then creates the venv at a
#   relative path inside the project.
# - The path is the value of `just --evaluate UV_PROJECT_ENVIRONMENT` when the project's justfile
#   defines it, otherwise <local data folder>/_dev/uv/envs/<project>, where the project is the
#   folder of the nearest pyproject.toml, or the working folder. The project folder follows the
#   cd commands that come before the first uv command. Backslashes become forward slashes and
#   the path is single-quoted.
# - Cursor does not support updatedInput, so for Cursor the hook denies and gives the exact
#   prefix. A command that starts with that prefix passes.
# - A command that sets UV_PROJECT_ENVIRONMENT itself is denied, so a wrong path never
#   replaces the hook's path.
# - uv venv is denied: it creates .venv in the working folder. uv sync creates the venv.
# - A uv command is a command whose program is uv (with any path, with or without .exe),
#   python -m uv, or uv inside bash -c and sh -c. Commands are split with parse_command.
#   grep uv, echo uv, uvx and uv.lock are not uv commands.
# - uv tool, uv python, uv cache, uv self, uv help, uv version and uv with only options
#   (uv --version) do not use the project venv and pass unchanged.
# - Speed: starting a process costs 30-50 ms on Windows, so the hook exits before any
#   process when the input does not contain "uv".
# - The input JSON is read with parse_json from _helpers.sh, without starting a process.
# - Portable: no machine paths, bash 3.2 features only (macOS), jq and just.
# - Bypass: prefix the command with BYPASS_UV_ENV=1. The command must also set
#   UV_PROJECT_ENVIRONMENT to an absolute path bash keeps intact: /..., X:/..., $VAR..., or
#   a quoted X:\... path.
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
parse_agent "$input"
agent=$REPLY
parse_command "$command"
commands=$REPLY

# Find uv commands
uv_command='^((bash|sh)(\.exe)?[[:space:]]+-c[[:space:]]+["'\'']?)?(([^[:space:]]*[/\\])?python[0-9.]*(\.exe)?[[:space:]]+-m[[:space:]]+uv|([^[:space:]]*[/\\])?uv(\.exe)?)([[:space:]]+|$)(.*)$'
subcommand_word='^(-[^[:space:]]*[[:space:]]+)*([^-[:space:]][^[:space:]]*)'
cd "${directory:-.}" 2>/dev/null || true
found=none
while IFS= read -r segment; do
  if [ "$found" = none ] && [[ $segment =~ ^cd[[:space:]]+(.+)$ ]]; then
    target=${BASH_REMATCH[1]}
    target=${target#[\"\']}
    target=${target%[\"\']}
    cd "${target/#\~/$HOME}" 2>/dev/null || true
    continue
  fi
  [[ $segment =~ $uv_command ]] || continue
  subcommand=""
  [[ ${BASH_REMATCH[${#BASH_REMATCH[@]}-1]} =~ $subcommand_word ]] && subcommand=${BASH_REMATCH[2]}
  case "$subcommand" in
    "" | tool | python | cache | self | help | version) ;;
    venv) found=venv; break ;;
    *) found=project ;;
  esac
done <<<"$commands"
[ "$found" != none ] || exit 0

# Find environment
environment=$(just --evaluate UV_PROJECT_ENVIRONMENT 2>/dev/null) || environment=""
environment=${environment//$'\r'/}
if [ -z "$environment" ]; then
  project=$PWD
  until [ -z "$project" ] || [ -f "$project/pyproject.toml" ]; do
    project=${project%/*}
  done
  [ -n "$project" ] || project=$PWD
  case "${OSTYPE:-}" in
    msys* | cygwin*) data=$LOCALAPPDATA ;;
    darwin*) data="$HOME/Library/Application Support" ;;
    *) data=${XDG_DATA_HOME:-$HOME/.local/share} ;;
  esac
  environment=$data/_dev/uv/envs/${project##*/}
fi
environment=${environment//\\//}
prefix="export UV_PROJECT_ENVIRONMENT='$environment'; "

# Bypass
if [[ $command == BYPASS_UV_ENV=1* ]]; then
  absolute='(^|[^A-Za-z0-9_])UV_PROJECT_ENVIRONMENT=(/|[A-Za-z]:/|\$|"([A-Za-z]:[/\\]|/|\$)|'\''([A-Za-z]:[/\\]|/))'
  [[ $command =~ $absolute ]] && exit 0
  deny_hook "BYPASS_UV_ENV=1 needs UV_PROJECT_ENVIRONMENT set to an absolute path with forward slashes in the same command. Run the command without BYPASS_UV_ENV=1 and without UV_PROJECT_ENVIRONMENT instead: this hook sets UV_PROJECT_ENVIRONMENT='$environment'."
fi

# Deny
if [ "$found" = venv ]; then
  deny_hook "uv venv creates .venv in the working folder. Run uv sync instead: this hook sets UV_PROJECT_ENVIRONMENT='$environment' and uv sync creates the venv there."
fi
[[ $command == "$prefix"* ]] && exit 0
sets_environment='(^|[^A-Za-z0-9_])UV_PROJECT_ENVIRONMENT='
if [[ $command =~ $sets_environment ]]; then
  deny_hook "Remove UV_PROJECT_ENVIRONMENT from the command: this hook sets UV_PROJECT_ENVIRONMENT='$environment'."
fi
if [ "$agent" = cursor ]; then
  deny_hook "uv commands must use the venv outside the project. Start the command with: $prefix"
fi

# Rewrite
jq -c --arg command "$prefix$command" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "allow", updatedInput: (.tool_input + {command: $command})}}' <<<"$input"
