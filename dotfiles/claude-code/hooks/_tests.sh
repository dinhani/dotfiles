#!/usr/bin/env bash
# Test cases for the check-*.sh hooks and _helpers.sh in this folder. Run: bash _tests.sh
# Prints one line per case and exits 1 if any case fails.
#
# Layout: case functions, fixtures, syntax check, _helpers.sh, one section per hook in the
# order settings.json registers them, summary. Within a hook section: blocked cases, allowed
# cases, bypass.
#
# Decisions:
# - Not a hook: settings.json does not register it.
# - Each case feeds the hook the same stdin JSON Claude Code sends (tool_input, cwd) and
#   compares the decision: deny/block, or pass when the hook prints nothing.
# - Fixtures (justfiles, pyproject.toml, uv.lock) are created in a temporary folder, one
#   folder per scenario, so the cases do not depend on any project or machine path and no
#   fixture changes between cases.
# - The Windows-style paths in the check-memory cases are input data: they test that the
#   hooks handle \ separators.
# - check-jq and check-crlf only act on Windows, so their blocked cases expect deny on Windows and pass on
#   Linux and macOS.
# - Multi-line commands are printed with \n so cases stay distinguishable on one line.
set -uo pipefail

hooks=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
failures=0
total=0

case "${OSTYPE:-}" in
  msys* | cygwin*) deny_on_windows=deny ;;
  *) deny_on_windows=pass ;;
esac

# ------------------------------------------------------------------------------
# Case functions
# ------------------------------------------------------------------------------
record_case() {
  local expected=$1 actual=$2 label=$3 status=ok
  total=$((total + 1))
  if [ "$actual" != "$expected" ]; then
    status=FAIL
    failures=$((failures + 1))
  fi
  label=${label//$'\n'/\\n}
  printf '  %-4s %s -> %s\n' "$status" "${label:0:100}" "${actual//$'\n'/\\n}"
}
run_case() {
  local expected=$1 hook=$2 json=$3 label=$4 actual
  actual=$(bash "$hooks/$hook" <<<"$json" | jq -r '.hookSpecificOutput.permissionDecision // .decision // (.additional_context | values | "context") // empty' 2>/dev/null)
  actual=${actual//$'\r'/}
  record_case "$expected" "${actual:-pass}" "$label"
}
command_case() {
  local expected=$1 hook=$2 directory=$3 command=$4
  run_case "$expected" "$hook" "$(jq -nc --arg c "$command" --arg d "$directory" '{tool_input:{command:$c},cwd:$d}')" "$command"
}
file_case() {
  local expected=$1 hook=$2 file=$3 content=${4:-}
  run_case "$expected" "$hook" "$(jq -nc --arg f "$file" --arg c "$content" '{tool_input:{file_path:$f,content:$c}}')" "$file"
}
bash_case() {
  local expected=$1 command=$2
  run_case "$expected" check-crlf.sh "$(jq -nc --arg c "$command" '{tool_name:"Bash",tool_input:{command:$c}}')" "$command"
}
powershell_case() {
  local expected=$1 command=$2
  run_case "$expected" check-crlf.sh "$(jq -nc --arg c "$command" '{tool_name:"PowerShell",tool_input:{command:$c}}')" "powershell: $command"
}
python_file_case() {
  local expected=$1 file=$2 content=$3
  run_case "$expected" check-crlf.sh "$(jq -nc --arg f "$file" --arg c "$content" '{tool_name:"Write",tool_input:{file_path:$f,content:$c}}')" "$file: $content"
}
search_tool_case() {
  local expected=$1 tool=$2 directory=$3 tool_input=$4
  run_case "$expected" check-nas-search.sh "$(jq -nc --arg t "$tool" --arg d "$directory" --argjson i "$tool_input" '{tool_name:$t,tool_input:$i,cwd:$d}')" "$tool @ $directory: $tool_input"
}
tool_case() {
  local expected=$1 hook=$2 tool=$3 tool_input=$4
  run_case "$expected" "$hook" "$(jq -nc --arg t "$tool" --argjson i "$tool_input" '{tool_name:$t,tool_input:$i,cwd:"/src"}')" "$tool: $tool_input"
}
rewrite_case() {
  local expected=$1 directory=$2 command=$3 actual
  actual=$(bash "$hooks/check-uv-env.sh" <<<"$(jq -nc --arg c "$command" --arg d "$directory" '{tool_input:{command:$c,description:"x"},cwd:$d}')" | jq -r '.hookSpecificOutput.updatedInput | "\(.command) [\(.description)]"' 2>/dev/null)
  record_case "$expected" "${actual//$'\r'/}" "rewrite: $command"
}
parse_json_case() {
  local expected=$1 key=$2 json=$3
  parse_json "$json" "$key"
  record_case "$expected" "$REPLY" "$json"
}
parse_agent_case() {
  local expected=$1 json=$2
  parse_agent "$json"
  record_case "$expected" "$REPLY" "$json"
}
parse_command_case() {
  local expected=$1 command=$2
  parse_command "$command"
  record_case "$expected" "$REPLY" "$command"
}

# ------------------------------------------------------------------------------
# Fixtures
# ------------------------------------------------------------------------------
fixtures=$(mktemp -d)
trap 'rm -rf "$fixtures"' EXIT

project=$fixtures/project
mkdir -p "$project/sub"
cat > "$project/justfile" <<'EOF'
[doc("List recipes")]
[group("project")]
default:
    @just --list --unsorted

[doc("Format Python code")]
[group("project")]
lint:
    yapf -i dotfiles.py dotfiles_tui.py

[doc("Install dependencies")]
[group("project")]
sync:
    @uv sync --all-extras

[doc("Backup or restore dotfiles")]
[group("run")]
dotfiles:
    python dotfiles.py

[doc("Setup Linux or macOS")]
[group("run")]
setup email="someone@example.com":
    EMAIL={{email}} ./setup-unix.sh

[doc("Start frontend")]
[group("run")]
frontend:
    cd web
    -npm run dev

[doc("Run tests")]
[group("test")]
test *args:
    uv run pytest {{args}}

[doc("Rename files")]
[group("data")]
[script]
rename:
    $folders = if ($args) { $args } else { '.' }
    Get-ChildItem $folders | ForEach-Object {
        Write-Output $_.Name
    }

[doc("Extract subtitles")]
[group("run")]
[script]
[positional-arguments]
extract *paths:
    uv run extract.py @args
    exit $LASTEXITCODE

[doc("Translate subtitles")]
[group("run")]
[positional-arguments]
translate *paths:
    ./translate.sh "$@"

[doc("Check files")]
[group("data")]
check:
    #!/usr/bin/env bash
    if [ -f x ]; then
        cat x
    fi
EOF

uv_tool=$fixtures/uv-tool
mkdir -p "$uv_tool/src"
printf '[project]\nname = "x"\n\n[tool.uv]\ndev = 1\n' > "$uv_tool/pyproject.toml"

uv_lock=$fixtures/uv-lock
mkdir -p "$uv_lock"
touch "$uv_lock/uv.lock"

uv_env=$fixtures/uv-env
mkdir -p "$uv_env/sub"
touch "$uv_env/uv.lock"
printf 'export UV_PROJECT_ENVIRONMENT := "/envs/uv-env"\n\ndefault:\n    @just --list\n' > "$uv_env/justfile"

uv_windows=$fixtures/uv-windows
mkdir -p "$uv_windows"
printf 'export UV_PROJECT_ENVIRONMENT := '\''C:\\data'\'' / "_dev" / "uv-windows"\n\ndefault:\n    @just --list\n' > "$uv_windows/justfile"

case "${OSTYPE:-}" in
  msys* | cygwin*) uv_data=${LOCALAPPDATA//\\//} ;;
  darwin*) uv_data="$HOME/Library/Application Support" ;;
  *) uv_data=${XDG_DATA_HOME:-$HOME/.local/share} ;;
esac

pip_project=$fixtures/pip-project
mkdir -p "$pip_project"
printf '[project]\nname = "x"\n' > "$pip_project/pyproject.toml"

memory_windows='C:\Users\someone\.claude\projects\x\memory'
memory_unix=/home/someone/.claude/projects/x/memory
memory_feedback=$'---\nname: x\nmetadata:\n  type: feedback\n---\nbody'
memory_user=$'---\nname: x\nmetadata:\n  type: user\n---\nbody'

justfiles=$fixtures/justfiles
mkdir -p "$justfiles/valid" "$justfiles/missing-attributes" "$justfiles/no-default" "$justfiles/syntax-error"
cat > "$justfiles/valid/justfile" <<'EOF'
[doc("List recipes")]
[group("misc")]
default:
    @just --list

[doc("Run tests")]
[group("anything")]
test:
    uv run pytest
alias t := test

_helper:
    echo
EOF
cat > "$justfiles/missing-attributes/justfile" <<'EOF'
# Run tests
test:
    uv run pytest

default:
    @echo hi
EOF
printf 'build:\n    make\n' > "$justfiles/no-default/justfile"
printf '[group("run")]\nfoo:\n    echo {{\n' > "$justfiles/syntax-error/justfile"

# ------------------------------------------------------------------------------
# Syntax
# ------------------------------------------------------------------------------
echo "== syntax"
for script in "$hooks"/_helpers.sh "$hooks"/check-*.sh; do
  syntax=valid
  bash -n "$script" || syntax=invalid
  record_case valid "$syntax" "${script##*/}"
done

# ------------------------------------------------------------------------------
# _helpers.sh
# ------------------------------------------------------------------------------
echo "== _helpers.sh"
source "$hooks/_helpers.sh"
parse_json_case 'git status' command '{"tool_input":{"command":"git status"}}'
parse_json_case 'echo "a"' command '{"tool_input":{"command":"echo \"a\""}}'
parse_json_case 'C:\Users\x' file_path '{"tool_input":{"file_path":"C:\\Users\\x"}}'
parse_json_case 'a\nb' command '{"command":"a\\nb"}'
parse_json_case $'a\nb\tc' command '{"command":"a\nb\tc"}'
parse_json_case $'a\nb' command '{"command":"a\r\nb"}'
parse_json_case 'a/b' command '{"command":"a\/b"}'
parse_json_case 'x' command '{"command" : "x"}'
parse_json_case '' command '{"cwd":"/x"}'
parse_json_case '' command '{"command":1}'
parse_json_case '/x' cwd '{"tool_input":{"content":"\"cwd\": \"/y\""},"cwd":"/x"}'

parse_agent_case cursor '{"tool_input":{"file_path":"x"},"cursor_version":"1.7"}'
parse_agent_case claude '{"tool_input":{"file_path":"x"}}'
parse_agent_case claude '{"tool_input":{"content":"\"cursor_version\": \"1\""}}'

parse_command_case $'git status\n' 'git status'
parse_command_case $'cd x\nuv sync\n' 'cd x && uv sync'
parse_command_case $'a\nb\nc\nd\n' 'a || b; c | d'
parse_command_case $'uv run pytest\n' 'A=1 B=2 sudo time uv run pytest'
parse_command_case $'a\nb\n' $'  a  \n\n  b  ;'
parse_command_case '' ' ; '
parse_command_case $'echo "\nuv sync\n"\n' 'echo "$(uv sync)"'
parse_command_case $'cd x\npip list\n' '(cd x && pip list)'
parse_command_case $'echo\ngit status\n' 'echo `git status`'
parse_command_case $'jq .\n' 'env A=1 nohup xargs -n1 -0 jq .'
parse_command_case $'-v jq\n' 'command -v jq'

# ------------------------------------------------------------------------------
# check-just
# ------------------------------------------------------------------------------
echo "== check-just"
command_case deny check-just.sh "$project" "python dotfiles.py"
command_case deny check-just.sh "$project" "yapf -i dotfiles.py dotfiles_tui.py"
command_case deny check-just.sh "$project" "./setup-unix.sh"
command_case deny check-just.sh "$project" "uv sync --all-extras"
command_case deny check-just.sh "$project" "npm run dev"
command_case deny check-just.sh "$project/sub" "uv run pytest -k foo"
command_case deny check-just.sh "$project" "cd x && UV_X=1 uv run pytest"
command_case deny check-just.sh "$project" $'echo "start"\npython dotfiles.py'
command_case deny check-just.sh "$project" "printf 'a\\nb' | python dotfiles.py"
command_case deny check-just.sh "$project" 'output=$(uv run pytest -x)'
command_case deny check-just.sh "$project" '(cd web && npm run dev)'
command_case deny check-just.sh "$project" "uv run extract.py"
command_case deny check-just.sh "$project" "uv run extract.py Z:/x 'a b'"
command_case deny check-just.sh "$project" "./translate.sh x"
command_case pass check-just.sh "$project" "git status"
command_case pass check-just.sh "$project" "python -c 'x'"
command_case pass check-just.sh "$project" "python -c \"print('dotfiles.py')\""
command_case pass check-just.sh "$project" "echo \"python dotfiles.py\""
command_case pass check-just.sh "$project" "uv sync"
command_case pass check-just.sh "$project" "uv add httpx"
command_case pass check-just.sh "$project" "cd web"
command_case pass check-just.sh "$project" '{ git status; }'
command_case pass check-just.sh "$project" 'if true; then git status; fi'
command_case pass check-just.sh "$project" 'for f in *; do git status; done'
command_case pass check-just.sh "$project" 'uv run extract_all.py'
command_case pass check-just.sh "$project" 'exit $LASTEXITCODE'
command_case pass check-just.sh "$project" "just sync"
command_case pass check-just.sh "$project" "just extract Z:/x 'a b'"
command_case pass check-just.sh "$project" "cd web && just frontend"
command_case pass check-just.sh "$project" "just --list --unsorted"
command_case pass check-just.sh "$fixtures" "python dotfiles.py"
command_case pass check-just.sh "$project" "BYPASS_JUST=1 python dotfiles.py"

# ------------------------------------------------------------------------------
# check-pip
# ------------------------------------------------------------------------------
echo "== check-pip"
command_case deny check-pip.sh "$uv_tool/src" "pip install httpx"
command_case deny check-pip.sh "$uv_lock" "python -m pip install x"
command_case deny check-pip.sh "$uv_tool" "cd x && /usr/bin/pip3.exe list"
command_case deny check-pip.sh "$uv_tool" 'echo "$(pip freeze)"'
command_case deny check-pip.sh "$uv_tool" 'cat reqs.txt | xargs -n1 pip install'
command_case pass check-pip.sh "$uv_tool" "uv pip install x"
command_case pass check-pip.sh "$uv_tool" "git status"
command_case pass check-pip.sh "$pip_project" "pip install httpx"
command_case pass check-pip.sh "$uv_tool" "BYPASS_PIP=1 pip install x"

# ------------------------------------------------------------------------------
# check-uv-env
# ------------------------------------------------------------------------------
echo "== check-uv-env"
rewrite_case "export UV_PROJECT_ENVIRONMENT='/envs/uv-env'; uv sync [x]" "$uv_env/sub" "uv sync"
rewrite_case "export UV_PROJECT_ENVIRONMENT='C:/data/_dev/uv-windows'; uv sync [x]" "$uv_windows" "uv sync"
rewrite_case "export UV_PROJECT_ENVIRONMENT='$uv_data/_dev/uv/envs/uv-tool'; uv run python scratch.py [x]" "$uv_tool/src" "uv run python scratch.py"
rewrite_case "export UV_PROJECT_ENVIRONMENT='$uv_data/_dev/uv/envs/uv-tool'; cd uv-tool && uv add httpx [x]" "$fixtures" "cd uv-tool && uv add httpx"
rewrite_case "export UV_PROJECT_ENVIRONMENT='/envs/uv-env'; cd \"$uv_env\" && uv sync [x]" "$uv_tool" "cd \"$uv_env\" && uv sync"
command_case allow check-uv-env.sh "$uv_tool" "/c/Users/x/.local/bin/uv.exe pip list"
command_case allow check-uv-env.sh "$uv_tool" 'output=$(uv run pytest)'
command_case allow check-uv-env.sh "$uv_tool" 'bash -c "uv sync"'
command_case allow check-uv-env.sh "$uv_tool" "python -m uv sync"
command_case allow check-uv-env.sh "$uv_tool" "uv --directory x sync"
command_case allow check-uv-env.sh "$uv_tool" "MY_UV_PROJECT_ENVIRONMENT=x uv sync"
command_case deny check-uv-env.sh "$uv_tool" "uv venv"
command_case deny check-uv-env.sh "$uv_tool" "uv venv --python 3.12"
command_case deny check-uv-env.sh "$uv_tool" "UV_PROJECT_ENVIRONMENT= uv sync"
command_case deny check-uv-env.sh "$uv_tool" 'UV_PROJECT_ENVIRONMENT="" uv sync'
command_case deny check-uv-env.sh "$uv_tool" "UV_PROJECT_ENVIRONMENT=/envs/x uv run python scratch.py"
command_case deny check-uv-env.sh "$uv_tool" "UV_PROJECT_ENVIRONMENT=C:\\envs\\x uv sync"
command_case deny check-uv-env.sh "$uv_tool" "export UV_PROJECT_ENVIRONMENT='C:\\envs\\x' && uv sync"
command_case deny check-uv-env.sh "$uv_tool" 'env UV_PROJECT_ENVIRONMENT="$HOME/envs/x" uv run pytest'
run_case deny check-uv-env.sh "$(jq -nc --arg d "$uv_env" '{tool_input:{command:"uv sync"},cwd:$d,cursor_version:"1"}')" "cursor: uv sync"
command_case pass check-uv-env.sh "$uv_env" "export UV_PROJECT_ENVIRONMENT='/envs/uv-env'; uv sync"
command_case pass check-uv-env.sh "$fixtures" "uv --version"
command_case pass check-uv-env.sh "$uv_tool" "uv tool install ruff"
command_case pass check-uv-env.sh "$uv_tool" "uv python list"
command_case pass check-uv-env.sh "$uv_tool" 'bash -c "uv --version"'
command_case pass check-uv-env.sh "$uv_tool" "just sync"
command_case pass check-uv-env.sh "$uv_tool" "uvx ruff check"
command_case pass check-uv-env.sh "$uv_tool" "grep uv README.md"
command_case pass check-uv-env.sh "$uv_tool" 'grep -n -i "uv" _tests.sh'
command_case pass check-uv-env.sh "$uv_tool" 'echo "uv sync"'
command_case pass check-uv-env.sh "$uv_tool" "cat uv.lock"
command_case pass check-uv-env.sh "$uv_tool" "git status"
command_case deny check-uv-env.sh "$uv_tool" "BYPASS_UV_ENV=1 uv sync"
command_case deny check-uv-env.sh "$uv_tool" "BYPASS_UV_ENV=1 UV_PROJECT_ENVIRONMENT=C:\\envs\\x uv sync"
command_case pass check-uv-env.sh "$uv_tool" "BYPASS_UV_ENV=1 UV_PROJECT_ENVIRONMENT=C:/envs/x uv sync"
command_case pass check-uv-env.sh "$uv_tool" "BYPASS_UV_ENV=1 UV_PROJECT_ENVIRONMENT='C:\\envs\\x' uv sync"
command_case pass check-uv-env.sh "$uv_tool" 'BYPASS_UV_ENV=1 UV_PROJECT_ENVIRONMENT=$LOCALAPPDATA/_dev/uv/envs/x uv sync'

# ------------------------------------------------------------------------------
# check-commit
# ------------------------------------------------------------------------------
echo "== check-commit"
command_case deny check-commit.sh "$project" 'git add . && git commit -m "added stuff"'
command_case deny check-commit.sh "$project" "git commit --message=wip"
command_case deny check-commit.sh "$project" $'git commit -m "$(cat <<\'EOF\'\nUpdated things\nEOF\n)"'
command_case pass check-commit.sh "$project" 'git commit -m "feat(hooks): add check"'
command_case pass check-commit.sh "$project" "git commit -am 'fix: typo'"
command_case pass check-commit.sh "$project" $'git commit -m "$(cat <<\'EOF\'\nfeat: heredoc\n\nbody\nEOF\n)"'
command_case pass check-commit.sh "$project" $'cat > notes <<\'EOF\'\nnot a commit\nEOF\ngit commit -m "docs: add notes"'
command_case pass check-commit.sh "$project" "git commit --amend --no-edit"
command_case pass check-commit.sh "$project" 'git commit -m "Merge branch main"'
command_case pass check-commit.sh "$project" 'git commit -m "$MESSAGE"'
command_case pass check-commit.sh "$project" 'git log --oneline'
command_case pass check-commit.sh "$project" 'BYPASS_COMMIT=1 git commit -m "wip"'

# ------------------------------------------------------------------------------
# check-jq
# ------------------------------------------------------------------------------
echo "== check-jq"
command_case "$deny_on_windows" check-jq.sh "$project" "jq '.a' settings.json > settings.new"
command_case "$deny_on_windows" check-jq.sh "$project" "cat x.json | jq -r .name"
command_case "$deny_on_windows" check-jq.sh "$project" 'name=$(jq -r .name x.json)'
command_case "$deny_on_windows" check-jq.sh "$project" "find . -name '*.json' | xargs -n1 jq -c ."
command_case "$deny_on_windows" check-jq.sh "$project" "/c/tools/jq.exe . x.json"
command_case "$deny_on_windows" check-jq.sh "$project" "jq -rb .a x.json && jq .b x.json"
command_case "$deny_on_windows" check-jq.sh "$project" "env LC_ALL=C jq .a x.json"
command_case pass check-jq.sh "$project" "jq -b '.a' settings.json > settings.new"
command_case pass check-jq.sh "$project" "cat x.json | jq -rb .name"
command_case pass check-jq.sh "$project" "jq --binary -n '1'"
command_case pass check-jq.sh "$project" "jq -n --arg x 1 -b '\$x'"
command_case pass check-jq.sh "$project" "grep jq README.md"
command_case pass check-jq.sh "$project" "command -v jq"
command_case pass check-jq.sh "$project" "echo 'use jq here'"
command_case pass check-jq.sh "$project" "git status"
command_case pass check-jq.sh "$project" "BYPASS_JQ=1 jq . x.json"

# ------------------------------------------------------------------------------
# check-nas-search
# ------------------------------------------------------------------------------
echo "== check-nas-search"
command_case deny check-nas-search.sh "$project" "rg -j 8 -l foo Z:/codigos"
command_case deny check-nas-search.sh "$project" "rg -j 8 -l \"hass.lan\" Z:/codigos --glob '!_archive'"
command_case deny check-nas-search.sh "$project" "fd -j 8 bar Z:/"
command_case deny check-nas-search.sh "$project" "fd -j 8 bar Z:"
command_case deny check-nas-search.sh "$project" 'grep -rn foo Z:\codigos\'
command_case deny check-nas-search.sh "$project" "find /z/apps -name x"
command_case deny check-nas-search.sh "$project" "ls -lR //192.168.100.3/dinhani/jogos/"
command_case deny check-nas-search.sh "$project" 'rg foo \\192.168.100.3\Dinhani\codigos'
command_case deny check-nas-search.sh "$project" "tree z:/codigos/*"
command_case deny check-nas-search.sh "$project" "fd --search-path=Z:/codigos x"
command_case deny check-nas-search.sh "$project" "cd Z:/codigos && fd x"
command_case deny check-nas-search.sh "$project" 'out=$(rg -l foo Z:/codigos)'
command_case deny check-nas-search.sh 'Z:\codigos\automacao-nas' "rg foo .."
command_case deny check-nas-search.sh 'Z:\codigos' "rg foo"
command_case deny check-nas-search.sh 'Z:\codigos' "grep -r foo ."
DIR_NAS_GAMES='Z:\jogos\' command_case deny check-nas-search.sh "$project" 'fd -j 8 x "$DIR_NAS_GAMES"'
search_tool_case deny Grep "$project" '{"pattern":"x","path":"Z:\\codigos"}'
search_tool_case deny Grep 'Z:\codigos' '{"pattern":"x"}'
search_tool_case deny Glob "$project" '{"pattern":"Z:/codigos/**/*.py"}'
search_tool_case deny Glob 'Z:\codigos\automacao-nas' '{"pattern":"**/*.py","path":".."}'
search_tool_case deny PowerShell "$project" '{"command":"Get-ChildItem Z:\\codigos -Recurse -Filter *.ps1"}'
search_tool_case deny PowerShell "$project" '{"command":"gci -r -Path \"Z:\\jogos\\\" | Select-String foo"}'
search_tool_case deny PowerShell "$project" '{"command":"ls -Depth 2 -LiteralPath:Z:\\apps"}'
search_tool_case deny PowerShell "$project" '{"command":"dir Z:\\ -REC"}'
search_tool_case deny PowerShell "$project" '{"command":"Set-Location Z:\\codigos; gci -Recurse"}'
search_tool_case deny PowerShell "$project" '{"command":"rg -j 8 foo Z:\\codigos"}'
DIR_NAS_MEDIA='Z:\midias\' search_tool_case deny PowerShell "$project" '{"command":"Get-ChildItem $env:DIR_NAS_MEDIA -Recurse"}'
command_case pass check-nas-search.sh "$project" "rg -j 8 foo Z:/codigos/automacao-nas"
command_case pass check-nas-search.sh "$project" "fd -j 8 x Z:/codigos/_lib/"
command_case pass check-nas-search.sh 'Z:\codigos' "fd . Z:/codigos/automacao-nas"
command_case pass check-nas-search.sh 'Z:\codigos\automacao-nas' "rg foo ."
command_case pass check-nas-search.sh 'Z:\codigos\automacao-nas' "rg -j 8 foo"
command_case pass check-nas-search.sh "$project" "ls Z:/codigos"
command_case pass check-nas-search.sh "$project" "ls -r Z:/codigos"
command_case pass check-nas-search.sh "$project" "grep foo Z:/codigos/notes.txt"
command_case pass check-nas-search.sh "$project" "rg foo C:/Users"
command_case pass check-nas-search.sh 'Z:\codigos' "git status"
search_tool_case pass Grep 'Z:\codigos\automacao-nas' '{"pattern":"x"}'
search_tool_case pass Glob "$project" '{"pattern":"Z:/codigos/automacao-nas/**/*.py"}'
search_tool_case pass Glob "$project" '{"pattern":"automacao-nas/**/*.py","path":"Z:/codigos"}'
search_tool_case pass PowerShell "$project" '{"command":"Get-ChildItem Z:\\codigos"}'
search_tool_case pass PowerShell "$project" '{"command":"ls -Directory Z:\\codigos"}'
search_tool_case pass PowerShell "$project" '{"command":"Get-ChildItem Z:\\codigos\\automacao-nas -Recurse"}'
search_tool_case pass PowerShell "$project" '{"command":"$env:BYPASS_NAS_SEARCH=1; gci Z:\\codigos -Recurse"}'

# ------------------------------------------------------------------------------
# check-force
# ------------------------------------------------------------------------------
echo "== check-force"
command_case deny check-force.sh "$project" "rm -rf build"
command_case deny check-force.sh "$project" "rm -f a.txt"
command_case deny check-force.sh "$project" "cp -f a b"
command_case deny check-force.sh "$project" "ln -sf a b"
command_case deny check-force.sh "$project" "cd build && rm -rf dist"
command_case deny check-force.sh "$project" "find . -name x | xargs rm -f"
command_case deny check-force.sh "$project" "git push --force"
command_case deny check-force.sh "$project" "git push -f origin main"
command_case deny check-force.sh "$project" "git push --force-with-lease"
command_case deny check-force.sh "$project" "git push origin +main"
command_case deny check-force.sh "$project" "git -C repo push -f"
command_case deny check-force.sh "$project" "git clean -fdx"
command_case deny check-force.sh "$project" "git checkout -f main"
command_case deny check-force.sh "$project" "git branch -D feature"
command_case deny check-force.sh "$project" "git checkout -B main"
command_case deny check-force.sh "$project" "git switch -C main"
command_case deny check-force.sh "$project" 'out=$(git push -f)'
command_case deny check-force.sh "$project" "docker rm -f web"
command_case deny check-force.sh "$project" "docker system prune -f"
command_case deny check-force.sh "$project" "docker compose -f dev.yml rm -f"
command_case deny check-force.sh "$project" "npm install --force"
command_case deny check-force.sh "$project" "uv tool install --force ruff"
command_case deny check-force.sh "$project" "uv pip install --force-reinstall x"
command_case deny check-force.sh "$project" "tar --overwrite -xf a.tar"
command_case deny check-force.sh "$project" "cp --remove-destination a b"
command_case deny check-force.sh "$project" "chown -R --no-preserve-root x /"
command_case deny check-force.sh "$project" "unzip -o a.zip"
command_case deny check-force.sh "$project" "unzip -qo a.zip"
command_case deny check-force.sh "$project" "7z x a.7z -aoa"
command_case deny check-force.sh "$project" "7z x a.7z -y"
command_case deny check-force.sh "$project" "ffmpeg -i a.mp4 -y b.mp4"
command_case deny check-force.sh "$project" "taskkill /F /IM x.exe"
command_case deny check-force.sh "$project" 'bash -c "rm -rf x"'
command_case deny check-force.sh "$project" 'pwsh -NoProfile -Command "Remove-Item x -Recurse -Force"'
tool_case deny check-force.sh PowerShell '{"command":"Remove-Item x -Recurse -Force"}'
tool_case deny check-force.sh PowerShell '{"command":"rm x -r -fo"}'
tool_case deny check-force.sh PowerShell '{"command":"Copy-Item a b -force"}'
tool_case deny check-force.sh PowerShell '{"command":"Remove-Item x -Force:$true"}'
tool_case deny check-force.sh PowerShell '{"command":"git push -f"}'
command_case pass check-force.sh "$project" "tail -f log.txt"
command_case pass check-force.sh "$project" "tar -xzf a.tar.gz"
command_case pass check-force.sh "$project" "docker compose -f dev.yml up"
command_case pass check-force.sh "$project" "docker logs -f web"
command_case pass check-force.sh "$project" "docker build -f Dockerfile ."
command_case pass check-force.sh "$project" "grep -f patterns.txt x"
command_case pass check-force.sh "$project" "git config -f .gitmodules x y"
command_case pass check-force.sh "$project" "git branch -d feature"
command_case pass check-force.sh "$project" "git push origin main"
command_case pass check-force.sh "$project" "rm -r build"
command_case pass check-force.sh "$project" "cut -f1 a.csv"
command_case pass check-force.sh "$project" "pkill -f server"
command_case pass check-force.sh "$project" "curl -fsSL https://example.com"
command_case pass check-force.sh "$project" "ffmpeg -i a.mp4 -copyts b.mp4"
command_case pass check-force.sh "$project" 'git commit -m "feat: block --force"'
command_case pass check-force.sh "$project" "rg -- '--force' src"
command_case pass check-force.sh "$project" $'git commit -F - <<\'EOF\'\nfeat: block --force and rm -rf\nEOF'
command_case pass check-force.sh "$project" $'git commit -m "$(cat <<\'EOF\'\nfeat: block -f\n  --overwrite too\nEOF\n)"'
tool_case pass check-force.sh PowerShell '{"command":"Get-ChildItem -Filter *.ps1"}'
tool_case pass check-force.sh PowerShell '{"command":"Get-Content x -Tail 10"}'
command_case pass check-force.sh "$project" "BYPASS_FORCE=1 rm -rf build"
tool_case pass check-force.sh PowerShell '{"command":"$env:BYPASS_FORCE=1; Remove-Item x -Recurse -Force"}'

# ------------------------------------------------------------------------------
# check-recycle
# ------------------------------------------------------------------------------
echo "== check-recycle"
tool_case deny check-recycle.sh Bash '{"command":"ls \"Z:/#recycle\""}'
tool_case deny check-recycle.sh Bash '{"command":"rg foo Z:/#Recycle/codigos"}'
tool_case deny check-recycle.sh PowerShell '{"command":"Get-ChildItem Z:\\#recycle"}'
tool_case deny check-recycle.sh Read '{"file_path":"Z:/#recycle/a.txt"}'
tool_case deny check-recycle.sh Write '{"file_path":"Z:\\#recycle\\a.txt","content":"x"}'
tool_case deny check-recycle.sh Edit '{"file_path":"//192.168.100.3/dinhani/#recycle/a.txt","old_string":"x","new_string":"y"}'
tool_case deny check-recycle.sh Glob '{"pattern":"Z:/#recycle/**"}'
tool_case deny check-recycle.sh Grep '{"pattern":"x","path":"Z:/#recycle"}'
tool_case deny check-recycle.sh Grep '{"pattern":"x","path":"Z:/","glob":"#recycle/**"}'
run_case deny check-recycle.sh '{"tool_name":"Bash","tool_input":{"command":"ls"},"cwd":"Z:\\#recycle"}' "cwd: Z:\\#recycle"
tool_case pass check-recycle.sh Write '{"file_path":"/src/notes.md","content":"skip #recycle"}'
tool_case pass check-recycle.sh Grep '{"pattern":"#recycle","path":"/src"}'
tool_case pass check-recycle.sh Read '{"file_path":"Z:/codigos/a.txt"}'
tool_case pass check-recycle.sh Bash '{"command":"ls Z:/codigos"}'
tool_case pass check-recycle.sh Bash '{"command":"BYPASS_RECYCLE=1 ls Z:/#recycle"}'
tool_case pass check-recycle.sh PowerShell '{"command":"$env:BYPASS_RECYCLE=1; Get-ChildItem Z:\\#recycle"}'
command_case pass check-nas-search.sh "$project" "BYPASS_NAS_SEARCH=1 rg foo Z:/codigos"

# ------------------------------------------------------------------------------
# check-memory
# ------------------------------------------------------------------------------
echo "== check-memory"
file_case deny check-memory.sh "$memory_windows\\rule.md" "$memory_feedback"
file_case deny check-memory.sh "$memory_unix/rule.md" "$memory_feedback"
run_case deny check-memory.sh "$(jq -nc --arg f "$memory_unix/rule.md" --arg c "$memory_feedback" '{tool_input:{file_path:$f,old_string:"x",new_string:$c}}')" "edit: $memory_unix/rule.md"
file_case deny check-memory.sh "$memory_windows\\user.md" "$memory_user"
file_case deny check-memory.sh "$memory_unix/MEMORY.md" "- [x](x.md) — x"
file_case pass check-memory.sh 'C:\src\notes.md' "$memory_feedback"
BYPASS_MEMORY=1 file_case pass check-memory.sh "$memory_windows\\rule.md" "$memory_feedback"

# ------------------------------------------------------------------------------
# check-crlf
# ------------------------------------------------------------------------------
echo "== check-crlf"
bash_case "$deny_on_windows" "python - <<'EOF'
import pathlib
p = pathlib.Path('a.py'); p.write_text(p.read_text(encoding='utf-8').replace('a', 'b'), encoding='utf-8')
EOF"
bash_case "$deny_on_windows" "python -c \"open('out.txt', 'w', encoding='utf-8').write('x')\""
bash_case "$deny_on_windows" "python -c \"open('out.txt', mode='a').write('x')\""
bash_case "$deny_on_windows" "python -c \"import csv; csv.writer(open('o.csv', 'w', newline=''))\""
bash_case "$deny_on_windows" "uv run python -c \"import pandas; frame.to_csv('o.csv', index=False)\""
bash_case "$deny_on_windows" "python script.py > out.txt"
bash_case "$deny_on_windows" "python -c \"print(1)\" > out.txt"
bash_case "$deny_on_windows" "x=\$(date) && python -c 'print(len(\"a|b\"))' >out.txt"
bash_case "$deny_on_windows" "cd src && uv run build.py >> log.txt 2>&1"
bash_case "$deny_on_windows" "pwsh -NoProfile -c 'Get-Process' > procs.txt"
bash_case "$deny_on_windows" "pwsh -c '\$text | Set-Content out.txt'"
powershell_case "$deny_on_windows" "Get-ChildItem | Out-File list.txt"
powershell_case "$deny_on_windows" "\"a\", \"b\" | set-content x.txt"
powershell_case "$deny_on_windows" "Add-Content log.txt 'line'"
powershell_case "$deny_on_windows" "Get-Process > procs.txt"
powershell_case "$deny_on_windows" "git status >> log.txt"
python_file_case "$deny_on_windows" 'C:\scratch\edit.py' "for file in files:
    file.write_text(text, encoding=\"utf-8\")"
python_file_case "$deny_on_windows" '/tmp/edit.py' "with open(path, \"w\") as f:
    f.write(text)"
run_case "$deny_on_windows" check-crlf.sh "$(jq -nc '{tool_name:"Edit",tool_input:{file_path:"/src/a.py",old_string:"x",new_string:"Path(p).write_text(s)"}}')" "edit: /src/a.py"
bash_case pass "python - <<'EOF'
p.write_text(
    text,
    encoding='utf-8',
    newline='\\n',
)
EOF"
bash_case pass "python -c \"open('out.txt', 'w', encoding='utf-8', newline='\\n').write('x')\""
bash_case pass "python -c \"open('in.txt', encoding='utf-8').read()\""
bash_case pass "python -c \"open('out.bin', 'wb').write(b'x')\""
bash_case pass "python -c \"import csv; csv.writer(f, lineterminator='\\n')\""
bash_case pass "python script.py | tr -d '\\r' > out.txt"
bash_case pass "python script.py > /dev/null 2>&1"
bash_case pass "python -c \"print(2 > 1)\""
powershell_case pass "Write-Host 'a > b'"
bash_case pass "uv run pytest -q 2>&1 | tail -5"
bash_case pass "cat > notes.txt <<'EOF'
a
EOF"
bash_case pass "grep -n 'write_text(' src/*.py"
bash_case pass "git log > history.txt"
bash_case pass "pwsh -c '\$text | Set-Content out.txt -NoNewline'"
powershell_case pass "[IO.File]::WriteAllText(\$path, \"a\`nb\`n\")"
powershell_case pass "Get-Process 2>&1 > \$null"
powershell_case pass "Get-Content x.txt | Select-Object -First 3"
python_file_case pass 'C:\scratch\edit.py' "file.write_text(text, encoding=\"utf-8\", newline=\"\\n\")"
python_file_case pass 'C:\src\README.md' "Use p.write_text(text) to save."
bash_case pass "BYPASS_CRLF=1 python script.py > out.txt"
BYPASS_CRLF=1 python_file_case pass '/tmp/edit.py' "open(path, \"w\")"

# ------------------------------------------------------------------------------
# check-justfile
# ------------------------------------------------------------------------------
echo "== check-justfile"
file_case block check-justfile.sh "$justfiles/missing-attributes/justfile"
file_case block check-justfile.sh "$justfiles/no-default/justfile"
file_case block check-justfile.sh "$justfiles/syntax-error/justfile"
run_case context check-justfile.sh "$(jq -nc --arg f "$justfiles/no-default/justfile" '{tool_input:{file_path:$f},cursor_version:"1"}')" "cursor: $justfiles/no-default/justfile"
file_case block check-justfile.sh "$justfiles/no-default/justfile" '"cursor_version"'
file_case pass check-justfile.sh "$project/justfile"
file_case pass check-justfile.sh "$justfiles/valid/justfile"
file_case pass check-justfile.sh "$justfiles/valid/README.md"
BYPASS_JUSTFILE=1 file_case pass check-justfile.sh "$justfiles/syntax-error/justfile"

# ------------------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------------------
echo
if [ "$failures" -gt 0 ]; then
  echo "$failures of $total failed"
  exit 1
fi
echo "all $total passed"
