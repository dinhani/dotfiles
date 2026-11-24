#!/usr/bin/env bash
# PreToolUse hook on Bash and PowerShell. Blocks commands that force or overwrite.
#
# Decisions:
# - In any program: --force, --overwrite and their variants (--force-with-lease,
#   --force-reinstall, --overwrite-dir), alone or with =value, --no-preserve-root,
#   --remove-destination, and -Force in any case. In PowerShell also -fo, -for and -forc,
#   the prefixes PowerShell accepts for -Force.
# - Short flags block only in the programs where they mean force or overwrite, alone or
#   combined with other letters (-rf, -sf, -fdx):
#   - -f: rm, cp, mv, ln, gzip, gunzip, bzip2, bunzip2, xz, unxz, zstd, unzstd, npm, cargo,
#     choco, scoop.
#   - -f after the git subcommands push, pull, fetch, clean, checkout, switch, branch, tag,
#     add, rm, mv, worktree and submodule; branch -D, checkout -B, switch -C; a push refspec
#     that starts with + (git push origin +main).
#   - -f after the docker and podman subcommands rm, rmi and prune.
#   - unzip -o, 7z -y and -aoa, ffmpeg -y, taskkill /F.
#   Elsewhere -f means file, follow or another option (tail -f, tar -xf, docker compose -f)
#   and passes.
# - Heredoc bodies and quoted text are removed before the check, so a commit message or a
#   search pattern that mentions --force passes. When the command starts a shell (bash, sh,
#   zsh, pwsh, powershell, cmd, wsl, ssh), quoted text is checked as its own command, so
#   `bash -c "rm -rf x"` is blocked.
# - Commands are split with parse_command from _helpers.sh.
# - Speed: the hook only uses builtins until it blocks, and exits before parsing when the
#   command has no -, / or +. deny_hook prints the answer with jq.
# - Bypass: prefix the command with BYPASS_FORCE=1 in Bash, $env:BYPASS_FORCE=1; in
#   PowerShell, where a VAR=value prefix is not valid syntax.
# - Portable: bash 3.2 features only (macOS), jq.
# - Fails open: any error exits without a decision, and Claude Code runs the command.

# Setup
set -euo pipefail
source "${BASH_SOURCE[0]%/*}/_helpers.sh"

# Read input
input=$(cat)

# Parse input
parse_json "$input" tool_name
tool=$REPLY
parse_json "$input" command
command=$REPLY
[[ $command == *[-/+]* ]] || exit 0
case "$command" in
  BYPASS_FORCE=1* | '$env:BYPASS_FORCE=1'*) exit 0 ;;
esac

# Remove heredoc bodies
heredoc="(^|[^<])<<-?[[:space:]]*[\"']?([A-Za-z_][A-Za-z0-9_]*)"
text=""
delimiter=""
while IFS= read -r line; do
  if [ -n "$delimiter" ]; then
    [ "${line#"${line%%[![:space:]]*}"}" = "$delimiter" ] && delimiter=""
    continue
  fi
  [[ $line =~ $heredoc ]] && delimiter=${BASH_REMATCH[2]}
  text+=$line$'\n'
done <<<"$command"

# Remove quoted text
shell='(^|[[:space:];&|(])(bash|sh|zsh|pwsh|powershell|cmd|wsl|ssh)(\.exe)?([[:space:]]|$)'
quoted="\"([^\"\\\\]|\\\\.)*\"|'[^']*'"
if [[ $text =~ $shell ]]; then
  text=${text//[\"\']/;}
else
  while [[ $text =~ $quoted ]]; do
    text=${text/"${BASH_REMATCH[0]}"/ }
  done
fi

# Find forced flag
long='^--(force|overwrite)([=-].*)?$|^--(no-preserve-root|remove-destination)$|^-[fF][oO][rR][cC][eE](:.*)?$'
[ "$tool" = PowerShell ] && long+='|^-[fF][oO]([rR][cC]?)?(:.*)?$'
parse_command "$text"
commands=$REPLY
flag=""
while IFS= read -r segment; do
  [ -n "$segment" ] || continue
  set -f
  words=($segment)
  set +f
  program=${words[0]##*[/\\]}
  program=${program%.exe}
  case "$program" in
    rm | cp | mv | ln | gzip | gunzip | bzip2 | bunzip2 | xz | unxz | zstd | unzstd | npm | cargo | choco | scoop) short=f ;;
    unzip) short=o ;;
    *) short="" ;;
  esac
  subcommand=""
  for ((i = 1; i < ${#words[@]}; i++)); do
    word=${words[i]}
    word=${word#[\"\']}
    word=${word%[\"\']}
    if [[ $word =~ $long ]]; then
      flag=$word
      break 2
    fi
    case "$program:$subcommand:$word" in
      git::-[cC]) i=$((i + 1)) ;;
      git::-*) ;;
      git::branch) subcommand=$word short=fD ;;
      git::checkout) subcommand=$word short=fB ;;
      git::switch) subcommand=$word short=fC ;;
      git::push | git::pull | git::fetch | git::clean | git::tag | git::add | git::rm | git::mv | git::worktree | git::submodule) subcommand=$word short=f ;;
      git::*) subcommand=$word ;;
      git:push:+*) flag=$word ;;
      docker:*:rm | docker:*:rmi | docker:*:prune | podman:*:rm | podman:*:rmi | podman:*:prune) subcommand=$word short=f ;;
      7z:*:-y | 7z:*:-aoa | 7za:*:-y | 7za:*:-aoa | ffmpeg:*:-y | taskkill:*:/[fF]) flag=$word ;;
    esac
    if [ -n "$short" ] && [[ $word =~ ^-[A-Za-z]*[$short][A-Za-z]*$ ]]; then
      flag=$word
    fi
    if [ -n "$flag" ]; then
      break 2
    fi
  done
done <<<"$commands"
[ -n "$flag" ] || exit 0

# Deny
case "$tool" in
  PowerShell) bypass="prefix the command with \$env:BYPASS_FORCE=1;" ;;
  *) bypass="prefix the command with BYPASS_FORCE=1" ;;
esac
deny_hook "$flag forces or overwrites. Run the command without $flag. If the user asked for this forced command, $bypass."
