#!/usr/bin/env bash
#
# Tests for alias-nudge.bash.  Runs in plain Bash: no ble.sh and no
# terminal needed.  The ble.sh functions the plugin calls are replaced with
# small stubs that record what would have been displayed.
#
#   bash test/test-alias-nudge.bash
#
# shellcheck disable=SC1091  # the plugin is sourced via a computed path
# shellcheck disable=SC2016  # '$(' and '`' are literal search strings

set -u
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf -- "$tmp"' EXIT

pass=0 fail=0
check() { # check DESCRIPTION COMMAND...
  local desc=$1; shift
  if "$@"; then
    pass=$((pass+1)); printf '  ok    %s\n' "$desc"
  else
    fail=$((fail+1)); printf '  FAIL  %s\n' "$desc"
  fi
}
eq() { [[ $1 == "$2" ]] || { printf '        expected [%s], got [%s]\n' "$2" "$1"; return 1; }; }

#------------------------------------------------------------------------------
# Isolate from the user's real config: no XDG config, our own config file.

export XDG_CONFIG_HOME=$tmp/no-such-dir
export ALIAS_NUDGE_CONFIG=$tmp/test.conf
cp -- "$here/../alias-nudge.conf" "$ALIAS_NUDGE_CONFIG"

#------------------------------------------------------------------------------
# Aliases under test

unalias -a
alias gst='git status'
alias gs='git   status'            # shorter alias, extra spaces -> wins
alias gco='git checkout'
alias ls='ls --color=auto'         # self-referential -> ignored
alias grep='grep --color=auto'     # self-referential -> ignored
alias ll='ls -l'
alias la='ls -la'
alias vimconfig='vi'               # longer than its expansion -> ignored
alias ga='git add'
alias gb='git add'                 # same length tie -> alphabetical (ga)

_ALIAS_NUDGE_NO_BLE_WARNING=1
source "$here/../alias-nudge.bash" || { echo 'failed to source plugin'; exit 1; }

#------------------------------------------------------------------------------
# Stubs and simulated user actions

shown_hint= shown_count=0
function ble/complete/auto-complete/enter {
  # type comp1 suggest cand word insert suffix
  shown_hint=$3
  shown_count=$((shown_count+1))
  return 0
}

# The user types $1 and pauses (cursor at the end unless $2 says otherwise):
# ble.sh's idle auto-complete pass calls our source.
type_line() {
  _ble_edit_str=$1
  _ble_edit_ind=${2-${#1}}
  _ble_edit_mark_active=
  shown_hint=
  ble/complete/auto-complete/source:alias_nudge
}

# The user presses Enter on $1: ble.sh calls the exec_register hook.
run_line() { _alias_nudge_on_exec "$1"; }

# Write a config file and reload it.
use_config() { printf '%s\n' "$@" > "$ALIAS_NUDGE_CONFIG"; alias_nudge_reload_config; }

#------------------------------------------------------------------------------
echo '== config file'

check 'bundled config: gap 4'                eq "$ALIAS_NUDGE_GAP" 4
check 'bundled config: max 1 per session'    eq "$ALIAS_NUDGE_MAX_PER_SESSION" 1
check 'bundled config: format'               eq "$ALIAS_NUDGE_FORMAT" '-> alias: %s'
use_config 'ALIAS_NUDGE_GAP=7' 'ALIAS_NUDGE_MAX_PER_SESSION=3'
check 'reload_config applies gap'            eq "$ALIAS_NUDGE_GAP" 7
check 'reload_config applies max'            eq "$ALIAS_NUDGE_MAX_PER_SESSION" 3
warning=$(use_config 'ALIAS_NUDGE_GAP=lots' 2>&1; echo "gap=$ALIAS_NUDGE_GAP")
check 'invalid gap warns and uses 4'         eq "${warning##*$'\n'}" 'gap=4'
check '  ...with a warning message'          eq "${warning%%:*}" 'alias-nudge'
REPLY=; ALIAS_NUDGE_CONFIG=$tmp/missing.conf _alias_nudge_find_config
check 'falls back to bundled config'         eq "$REPLY" "$here/../alias-nudge.conf"
cp -- "$here/../alias-nudge.conf" "$ALIAS_NUDGE_CONFIG"
alias_nudge_reload_config

echo '== alias parsing'

check 'git status -> shortest alias gs'      eq "${_ALIAS_NUDGE_MAP[git status]-}" gs
check 'git checkout -> gco'                  eq "${_ALIAS_NUDGE_MAP[git checkout]-}" gco
check 'ls -l -> ll'                          eq "${_ALIAS_NUDGE_MAP[ls -l]-}" ll
check 'tie on length -> alphabetical (ga)'   eq "${_ALIAS_NUDGE_MAP[git add]-}" ga
check 'alias longer than command ignored'    eq "${_ALIAS_NUDGE_MAP[vi]-none}" none
check 'prefix index has first word "git"'    eq "${_ALIAS_NUDGE_PREFIX[git]-}" 1
check 'prefix index has "git status"'        eq "${_ALIAS_NUDGE_PREFIX[git status]-}" 1
REPLY=; _alias_nudge_normalize $'  git \t status  '
check 'normalisation collapses/trims blanks' eq "$REPLY" 'git status'

echo '== self-alias filtering'

check 'ls --color=auto not indexed'          eq "${_ALIAS_NUDGE_MAP[ls --color=auto]-none}" none
check 'grep --color=auto not indexed'        eq "${_ALIAS_NUDGE_MAP[grep --color=auto]-none}" none
type_line 'ls'
check 'typing "ls" shows no hint'            eq "$shown_hint" ''
type_line 'ls --color=auto'
check 'typing "ls --color=auto" no hint'     eq "$shown_hint" ''

echo '== hint rendering and gap'

type_line 'git status'
check 'exact match: hint 4 spaces right'     eq "$shown_hint" '    -> alias: gs'
check 'region face is alias_nudge'            eq "$_ble_edit_mark_active" alias_nudge
ALIAS_NUDGE_GAP=0
type_line 'git status'
check 'gap 0: hint right after command'      eq "$shown_hint" '-> alias: gs'
ALIAS_NUDGE_GAP=10
type_line 'git status'
check 'gap 10: ten spaces'                   eq "$shown_hint" '          -> alias: gs'
ALIAS_NUDGE_GAP=4
type_line $'  git \t status'
check 'whitespace-insensitive match'         eq "$shown_hint" '    -> alias: gs'
type_line 'git status '
check 'trailing space (args coming): no hint' eq "$shown_hint" ''
type_line 'git stat'
check 'partial command shows no hint'        eq "$shown_hint" ''
type_line 'git status -s'
check 'longer command shows no hint'         eq "$shown_hint" ''
type_line 'git status' 3
check 'cursor not at end shows no hint'      eq "$shown_hint" ''
type_line 'echo hello'
check 'unrelated command shows no hint'      eq "$shown_hint" ''
ALIAS_NUDGE_FORMAT='# alias: %s'
type_line 'git checkout'
check 'custom format is used'                eq "$shown_hint" '    # alias: gco'
ALIAS_NUDGE_FORMAT='-> alias: %s'
ALIAS_NUDGE_ENABLED=0
type_line 'git checkout'
check 'ALIAS_NUDGE_ENABLED=0 disables'    eq "$shown_hint" ''
ALIAS_NUDGE_ENABLED=1

echo '== counted only when the command is run'

alias_nudge_reset
ALIAS_NUDGE_MAX_PER_SESSION=1
type_line 'git checkout'
type_line 'git checkout'
check 'seen but not run: still hinted'       eq "$shown_hint" '    -> alias: gco'
check '  ...count still 0'                   eq "${_ALIAS_NUDGE_SHOWN[git checkout]-0}" 0
run_line 'git checkout -b topic'
type_line 'git checkout'
check 'ran a different command: still hinted' eq "$shown_hint" '    -> alias: gco'
run_line 'git checkout'
check 'ran it with hint showing: count 1'    eq "${_ALIAS_NUDGE_SHOWN[git checkout]-0}" 1
type_line 'git checkout'
check 'max 1 reached: no more hint'          eq "$shown_hint" ''
type_line 'git  checkout'
check 'spacing variant: still no hint'       eq "$shown_hint" ''
type_line 'ls -l'
check 'other alias still hinted'             eq "$shown_hint" '    -> alias: ll'
run_line 'echo hi'
run_line 'ls -l'
check 'run without hint on that line: not counted' eq "${_ALIAS_NUDGE_SHOWN[ls -l]-0}" 0
alias_nudge_refresh
type_line 'git checkout'
check 'counts survive alias_nudge_refresh'    eq "$shown_hint" ''
alias_nudge_reset
type_line 'git checkout'
check 'alias_nudge_reset clears counts'       eq "$shown_hint" '    -> alias: gco'

echo '== hints per session'

alias_nudge_reset
ALIAS_NUDGE_MAX_PER_SESSION=3
for i in 1 2 3; do
  type_line 'git checkout'; got[i]=$shown_hint; run_line 'git checkout'
done
type_line 'git checkout'
h='    -> alias: gco'
check 'max 3: hinted on runs 1-3'            eq "${got[1]}|${got[2]}|${got[3]}" "$h|$h|$h"
check 'max 3: gone on the 4th'               eq "$shown_hint" ''
ALIAS_NUDGE_MAX_PER_SESSION=0
for i in 1 2 3 4 5; do type_line 'git checkout'; run_line 'git checkout'; done
type_line 'git checkout'
check 'max 0: never retires'                 eq "$shown_hint" '    -> alias: gco'
ALIAS_NUDGE_MAX_PER_SESSION=1

echo '== refresh'

alias gp='git push'
type_line 'git push'
check 'new alias unknown before refresh'     eq "$shown_hint" ''
_alias_nudge_auto_refresh                      # what the PRECMD hook does
type_line 'git push'
check 'auto-refresh picks up new alias'      eq "$shown_hint" '    -> alias: gp'
alias gpush='git push --force-with-lease'
alias_nudge_refresh
check 'alias_nudge_refresh indexes new alias' eq "${_ALIAS_NUDGE_MAP[git push --force-with-lease]-}" gpush
unalias gco
alias_nudge_reset
type_line 'git checkout'
check 'removed alias is not hinted'          eq "$shown_hint" ''
alias gco='git checkout'

echo '== ble.sh wiring (stubbed ble.sh API)'

# Minimal stand-ins: record hooks/faces/bindings, run "after-load" code now.
declare -a hooks=() faces=() binds=() advices=()
BLE_VERSION=0.4.0-stub
_ble_complete_auto_source=(history syntax)
blehook()                 { hooks+=("$1"); }
ble/function#advice()     { advices+=("$*"); }
ble-face()                { faces+=("$1"); }
ble-bind()                { binds+=("$*"); }
blehook/eval-after-load() { eval -- "$2"; }

_ALIAS_NUDGE_SHOWN[sentinel]=1
printf '%s\n' "ALIAS_NUDGE_ACCEPT_KEY='M-a'" > "$ALIAS_NUDGE_CONFIG"
source "$here/../alias-nudge.bash"
source "$here/../alias-nudge.bash"        # re-sourcing must be harmless
check 'source registered first, once'        eq "${_ble_complete_auto_source[*]}" 'alias_nudge history syntax'
check 'face defined and set'                 eq "${faces[*]::2}" 'alias_nudge:=fg=242,italic alias_nudge=fg=242,italic'
check 'ATTACH, PRECMD, exec_register hooks'  eq "${hooks[*]::3}" 'ATTACH!=alias_nudge_refresh PRECMD!=_alias_nudge_auto_refresh exec_register!=_alias_nudge_on_exec'
check 'accept key from config, 3 keymaps'    eq "${binds[*]::3}" "-m emacs -f M-a alias_nudge/accept -m vi_imap -f M-a alias_nudge/accept -m auto_complete -f M-a alias_nudge/accept"
check 'self-insert advice installed'         eq "${advices[0]-}" 'around ble/widget/auto_complete/self-insert _alias_nudge_ac_self_insert_advice'
check 're-sourcing keeps session counts'     eq "${_ALIAS_NUDGE_SHOWN[sentinel]-}" 1
faces=()
printf '%s\n' "ALIAS_NUDGE_FACE='fg=red'" > "$ALIAS_NUDGE_CONFIG"
alias_nudge_reload_config
check 'reload_config re-applies the face'    eq "${faces[*]}" 'alias_nudge:=fg=red alias_nudge=fg=red'

# accept widget: replaces the whole line with the alias; running it counts.
alias_nudge_reset
_ble_decode_keymap=emacs
reset_called=
ble-edit/content/reset-and-check-dirty() { _ble_edit_str=$1; reset_called=1; }
ble/widget/bell() { :; }
_ble_edit_str='git  status' _ble_edit_ind=11
ble/widget/alias_nudge/accept
check 'accept widget replaces line with alias' eq "$_ble_edit_str|$_ble_edit_ind" 'gs|2'
run_line 'gs'
check 'running the accepted alias counts'    eq "${_ALIAS_NUDGE_SHOWN[git status]-0}" 1
_ble_edit_str='echo hi' reset_called=
ble/widget/alias_nudge/accept
check 'accept widget leaves non-match alone' eq "$_ble_edit_str|$reset_called" 'echo hi|'

# A history suggestion is on screen while the user types (auto_complete
# keymap).  ble.sh does not consult the sources then; the advice must.
alias_nudge_reset
ac_cancelled=
ble/widget/auto_complete/cancel() {
  _ble_edit_str=${_ble_edit_str::_ble_edit_ind}; _ble_edit_mark=$_ble_edit_ind
  _ble_decode_keymap=emacs; _ble_edit_mark_active=; ac_cancelled=1
}
suggest() { # suggest TYPED SUGGESTION-TAIL: history suggestion on screen
  _ble_decode_keymap=auto_complete _ble_edit_mark_active=auto_complete
  _ble_edit_str=$1$2 _ble_edit_ind=${#1} _ble_edit_mark=$((${#1}+${#2}))
  shown_hint= ac_cancelled=
}
suggest 'git status' ' -s'
_alias_nudge_after_ac_self_insert
check 'history suggestion swapped for hint'  eq "$ac_cancelled|$_ble_edit_str|$shown_hint" '1|git status|    -> alias: gs'
suggest 'git stat' 'us -s'
_alias_nudge_after_ac_self_insert
check 'partial: history suggestion kept'     eq "$ac_cancelled|$shown_hint" '|'
# typed text completed the suggestion exactly: ble.sh already cancelled it
_ble_decode_keymap=emacs _ble_edit_mark_active= _ble_edit_str='git status' _ble_edit_ind=10 shown_hint=
_alias_nudge_after_ac_self_insert
check 'exact completion of suggestion: hint' eq "$shown_hint" '    -> alias: gs'
_ble_edit_str='git status ' _ble_edit_ind=11 shown_hint=
_alias_nudge_after_ac_self_insert
check 'trailing space: no hint'              eq "$shown_hint" ''
# a key typed over our own hint must only dismiss it
ble/function#advice/do() { :; }
_ble_decode_keymap=emacs _ble_edit_mark_active=alias_nudge _ble_edit_str='git status' _ble_edit_ind=10 shown_hint=
_alias_nudge_ac_self_insert_advice
check 'typing over our hint: not re-shown'   eq "$shown_hint" ''
_ALIAS_NUDGE_SHOWN[git status]=1
suggest 'git status' ' -s'
_alias_nudge_after_ac_self_insert
check 'retired: history suggestion kept'     eq "$ac_cancelled|$shown_hint" '|'
unset BLE_VERSION

echo '== keystroke path makes no subshells'

# Bash cannot count forks directly, so inspect the code that runs on each
# idle tick for command substitutions, pipes and external tools.
body=$(declare -f ble/complete/auto-complete/source:alias_nudge _alias_nudge_lookup \
                  _alias_nudge_normalize _alias_nudge_retired _alias_nudge_render \
                  _alias_nudge_after_ac_self_insert _alias_nudge_ac_self_insert_advice)
no_cmdsubst() { [[ $body != *'$('* && $body != *'`'* ]]; }
no_pipes() {  # `case` labels such as `emacs | vi_imap)` are not pipelines
  local line
  while IFS= read -r line; do
    [[ $line == *')' ]] && continue
    [[ $line == *' | '* ]] && { printf '        pipeline: %s\n' "$line"; return 1; }
  done <<< "$body"
  return 0
}
rex='(^|[^[:alnum:]_/-])(grep|sed|awk|cut|tr|wc)[[:space:]]'
no_tools()    { [[ ! $body =~ $rex ]]; }
check 'no $(...) or backticks in hot path'   no_cmdsubst
check 'no pipelines in hot path'             no_pipes
check 'no grep/sed/awk/... in hot path'      no_tools

# Timing needs $EPOCHREALTIME (Bash 5.0+); it is informational only.
if [[ ${EPOCHREALTIME-} ]]; then
  alias_nudge_reset
  ALIAS_NUDGE_MAX_PER_SESSION=0
  start=$EPOCHREALTIME
  for ((i = 0; i < 2000; i++)); do type_line 'echo something not aliased' ; done
  for ((i = 0; i < 2000; i++)); do type_line 'git status' ; done
  end=$EPOCHREALTIME
  us=$(( (${end/[.,]/} - ${start/[.,]/}) / 4000 ))
  printf '  info  %d µs per idle lookup (average of 4000)\n' "$us"
fi

echo
printf '%d passed, %d failed\n' "$pass" "$fail"
((fail == 0))
