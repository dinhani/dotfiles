#!/usr/bin/env bash
# PreToolUse hook on Bash, PowerShell, Read, Write, Edit, NotebookEdit, Glob and Grep. Blocks
# any access to the NAS recycle bin.
#
# Decisions:
# - The Synology NAS keeps deleted files in a #recycle folder at the root of each shared
#   folder. Any checked field that contains #recycle, in any case, is blocked: reading,
#   listing, searching, restoring and deleting.
# - Checked fields: command, file_path, notebook_path, path, glob, cwd, and pattern for Glob.
#   Write and Edit content and the Grep pattern are not checked, so a file or a search can
#   mention #recycle.
# - Speed: exits before parsing when the input does not contain #recycle. The hook only uses
#   builtins until it blocks; deny_hook prints the answer with jq.
# - Bypass: prefix the command with BYPASS_RECYCLE=1 in Bash, $env:BYPASS_RECYCLE=1; in
#   PowerShell, where a VAR=value prefix is not valid syntax. The other tools have no command
#   to prefix, so their message tells Claude to do it with Bash.
# - Portable: bash 3.2 features only (macOS), jq.
# - Fails open: any error exits without a decision, and Claude Code runs the tool.

# Setup
set -euo pipefail
source "${BASH_SOURCE[0]%/*}/_helpers.sh"

# Read input
input=$(cat)
[[ $input == *[#][rR][eE][cC][yY][cC][lL][eE]* ]] || exit 0

# Parse input
parse_json "$input" tool_name
tool=$REPLY
parse_json "$input" command
case "$REPLY" in
  BYPASS_RECYCLE=1* | '$env:BYPASS_RECYCLE=1'*) exit 0 ;;
esac

# Find recycle path
keys="command file_path notebook_path path glob cwd"
[ "$tool" = Glob ] && keys+=" pattern"
found=false
for key in $keys; do
  parse_json "$input" "$key"
  if [[ $REPLY == *[#][rR][eE][cC][yY][cC][lL][eE]* ]]; then
    found=true
    break
  fi
done
[ "$found" = true ] || exit 0

# Deny
case "$tool" in
  Bash) bypass="prefix the command with BYPASS_RECYCLE=1" ;;
  PowerShell) bypass="prefix the command with \$env:BYPASS_RECYCLE=1;" ;;
  *) bypass="do it with Bash and prefix the command with BYPASS_RECYCLE=1" ;;
esac
deny_hook "#recycle is the NAS recycle bin. Do not read, list, search, restore or delete anything in it. If the user asked for this, $bypass."
