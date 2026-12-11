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
check 'bundled config: expansion on'         eq "$ALIAS_NUDGE_EXPAND|$ALIAS_NUDGE_SUGGEST" '1|1'
check 'bundled config: expansion shows final' eq "$ALIAS_NUDGE_EXPAND_SHOW" final
check 'bundled config: expansion format'     eq "$ALIAS_NUDGE_EXPAND_FORMAT" '=> %s'
check 'bundled config: expansion max 1'      eq "$ALIAS_NUDGE_EXPAND_MAX_PER_SESSION" 1
use_config 'ALIAS_NUDGE_GAP=7' 'ALIAS_NUDGE_MAX_PER_SESSION=3'
check 'reload_config applies gap'            eq "$ALIAS_NUDGE_GAP" 7
check 'reload_config applies max'            eq "$ALIAS_NUDGE_MAX_PER_SESSION" 3
warning=$(use_config 'ALIAS_NUDGE_GAP=lots' 2>&1; echo "gap=$ALIAS_NUDGE_GAP")
check 'invalid gap warns and uses 4'         eq "${warning##*$'\n'}" 'gap=4'
check '  ...with a warning message'          eq "${warning%%:*}" 'alias-nudge'
warning=$(use_config 'ALIAS_NUDGE_EXPAND_SHOW=everything' 2>&1; echo "show=$ALIAS_NUDGE_EXPAND_SHOW")
check 'invalid EXPAND_SHOW warns, uses final' eq "${warning##*$'\n'}" 'show=final'
REPLY=; ALIAS_NUDGE_CONFIG=$tmp/missing.conf _alias_nudge_find_config
check 'falls back to bundled config'         eq "$REPLY" "$here/../alias-nudge.conf"
cp -- "$here/../alias-nudge.conf" "$ALIAS_NUDGE_CONFIG"
alias_nudge_reload_config

# The sections up to the ble.sh wiring test the suggestion hint on its own;
# the expansion hint is tested further down.
ALIAS_NUDGE_EXPAND=0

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
alias gp='git push origin'                     # redefined, same alias count
_alias_nudge_auto_refresh
check 'auto-refresh sees a redefined alias'  eq "${_ALIAS_NUDGE_MAP[git push origin]-}" gp
alias_nudge_reset
type_line 'git checkout'; run_line 'git checkout'
alias co='git checkout'                        # a shorter alias appears
_alias_nudge_auto_refresh
type_line 'git checkout'
check 'new best alias: suggestion shows again' eq "$shown_hint" '    -> alias: co'
unalias co
_alias_nudge_auto_refresh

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
ble/is-function()         { declare -F -- "$1" >/dev/null; }
declare -a idle=()
ble/util/idle.push()      { idle+=("$*"); }
ble/util/idle.cancel()    { local i; for i in "${!idle[@]}"; do [[ ${idle[i]} == "$1" ]] && unset 'idle[i]'; done; return 0; }

_ALIAS_NUDGE_SHOWN[git checkout]=2
printf '%s\n' "ALIAS_NUDGE_ACCEPT_KEY='M-a'" > "$ALIAS_NUDGE_CONFIG"
source "$here/../alias-nudge.bash"
source "$here/../alias-nudge.bash"        # re-sourcing must be harmless
check 'source registered first, once'        eq "${_ble_complete_auto_source[*]}" 'alias_nudge history syntax'
check 'face defined and set'                 eq "${faces[*]::2}" 'alias_nudge:=fg=242,italic alias_nudge=fg=242,italic'
check 'ATTACH, PRECMD, exec_register hooks'  eq "${hooks[*]::3}" 'ATTACH!=alias_nudge_refresh PRECMD!=_alias_nudge_auto_refresh exec_register!=_alias_nudge_on_exec'
check 'accept key from config, 3 keymaps'    eq "${binds[*]::3}" "-m emacs -f M-a alias_nudge/accept -m vi_imap -f M-a alias_nudge/accept -m auto_complete -f M-a alias_nudge/accept"
check 'self-insert advice installed'         eq "${advices[0]-}" 'around ble/widget/auto_complete/self-insert _alias_nudge_ac_self_insert_advice'
check 'batch-insert advice installed'        eq "${advices[1]-}" '-f after ble/widget/batch-insert _alias_nudge_queue_check'
check 'append-arg advice installed'          eq "${advices[2]-}" '-f after ble/widget/append-arg _alias_nudge_after_append_arg'
check 're-sourcing keeps session counts'     eq "${_ALIAS_NUDGE_SHOWN[git checkout]-}" 2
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
# a key typed over our own hint: the hint is worked out again for the new line
# shellcheck disable=SC2329  # called by the advice under test
ble/function#advice/do() { _ble_edit_str+=s _ble_edit_ind=10 _ble_edit_mark_active= _ble_decode_keymap=emacs; }
_ble_decode_keymap=auto_complete _ble_edit_mark_active=alias_nudge _ble_edit_str='git statu' _ble_edit_ind=9 shown_hint=
_alias_nudge_ac_self_insert_advice
check 'typing over our hint: recomputed'     eq "$_ble_edit_str|$shown_hint" 'git status|    -> alias: gs'
_ALIAS_NUDGE_SHOWN[git status]=1
suggest 'git status' ' -s'
_alias_nudge_after_ac_self_insert
check 'retired: history suggestion kept'     eq "$ac_cancelled|$shown_hint" '|'
unset BLE_VERSION

echo '== expansion: what an alias really runs'

ALIAS_NUDGE_EXPAND=1 ALIAS_NUDGE_SUGGEST=1 ALIAS_NUDGE_MAX_PER_SESSION=1
ALIAS_NUDGE_EXPAND_SHOW=final ALIAS_NUDGE_EXPAND_FORMAT='=> %s' ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=1
_ble_decode_keymap=emacs
alias g='git' glo='g log --oneline' sudo='sudo ' cleanup='rm -rf ~/tmp'
alias loopa='loopb x' loopb='loopa y' multi=$'cd /\nll'
alias_nudge_refresh
alias_nudge_reset

xp() { # xp LINE: expand LINE; REPLY = result, or (none)
  local _an_x_final; local -a _an_x_steps=() _an_x_names=()
  if _alias_nudge_expand "$1"; then REPLY=$_an_x_final; else REPLY='(none)'; fi
}
xcase() { # xcase LINE EXPECTED
  local REPLY; xp "$1"; check "expand: $1" eq "$REPLY" "$2"
}
check 'suggestion indexed as written'        eq "${_ALIAS_NUDGE_MAP[g log --oneline]-}" glo
check '  ...and fully expanded'              eq "${_ALIAS_NUDGE_MAP[git log --oneline]-}" glo
type_line 'git log --oneline'
check 'full command suggests nested alias'   eq "$shown_hint" '    -> alias: glo'
check 'mutual aliases: no self-suggestion'   eq "${_ALIAS_NUDGE_MAP[loopa y x]-none}|${_ALIAS_NUDGE_MAP[loopb x y]-none}" 'none|none'
xcase 'cleanup'                    'rm -rf ~/tmp'
xcase 'glo -5'                     'git log --oneline -5'
xcase 'ls'                         'ls --color=auto'
xcase 'll'                         'ls --color=auto -l'
xcase 'loopa'                      'loopa y x'
xcase 'sudo ll'                    'sudo  ls --color=auto -l'
xcase 'cd /tmp && ll'              'cd /tmp && ls --color=auto -l'
xcase 'cat f | ll; glo'            'cat f | ls --color=auto -l; git log --oneline'
xcase 'echo $(ll) `glo`'           'echo $(ls --color=auto -l) `git log --oneline`'
xcase 'diff <(ll a) <(ll b)'       'diff <(ls --color=auto -l a) <(ls --color=auto -l b)'
xcase 'FOO=1 BAR[2]=x ll'          'FOO=1 BAR[2]=x ls --color=auto -l'
xcase '2>/dev/null ll'             '2>/dev/null ls --color=auto -l'
xcase 'if ll; then glo; fi'        'if ls --color=auto -l; then git log --oneline; fi'
xcase '{ ll; }'                    '{ ls --color=auto -l; }'
xcase "'ll'"                       '(none)'
xcase '"ll"'                       '(none)'
xcase '\ll'                        '(none)'
xcase 'echo ll glo'                '(none)'
xcase 'echo > ll'                  '(none)'
xcase 'cat 2>&1 ll'                '(none)'
xcase 'echo hi # ll'               '(none)'
xcase "echo 'x; ll' \"; glo\""     '(none)'
xcase 'gitx status'                '(none)'
xnames() { local _an_x_final; local -a _an_x_steps _an_x_names; _alias_nudge_expand "$1"; printf '%s\n' "${_an_x_names[@]}" | sort | tr '\n' ' '; }
check 'nested aliases are all reported'      eq "$(xnames glo)" 'g glo '
check '  ...including through sudo'          eq "$(xnames 'sudo ll')" 'll ls sudo '

type_line 'glo'
check 'hint: final command, gap 4'           eq "$shown_hint" '    => git log --oneline'
check '  ...in the alias_nudge face'          eq "$_ble_edit_mark_active" alias_nudge
type_line 'glo '
check 'trailing space: still shown, trimmed' eq "$shown_hint" '    => git log --oneline'
type_line 'multi'
check 'newline in alias shown as "; "'       eq "$shown_hint" '    => cd /; ls --color=auto -l'
type_line 'cleanup' 3
check 'cursor not at end: no hint'           eq "$shown_hint" ''
type_line 'git log'
check 'no alias on the line: no hint'        eq "$shown_hint" ''
ALIAS_NUDGE_EXPAND_SHOW=steps
type_line 'glo -3'
check 'steps: every level shown'             eq "$shown_hint" '    => g log --oneline -3 => git log --oneline -3'
type_line 'cleanup'
check 'steps: single level, one step'        eq "$shown_hint" '    => rm -rf ~/tmp'
ALIAS_NUDGE_EXPAND_SHOW=final
ALIAS_NUDGE_EXPAND_FORMAT='(runs: %s)'
type_line 'cleanup'
check 'custom expansion format'              eq "$shown_hint" '    (runs: rm -rf ~/tmp)'
ALIAS_NUDGE_EXPAND_FORMAT='=> %s'

type_line 'ls -l'
check 'both hints: expansion then suggestion' eq "$shown_hint" '    => ls --color=auto -l    -> alias: ll'
ALIAS_NUDGE_SUGGEST=0
type_line 'ls -l'
check 'SUGGEST=0: expansion only'            eq "$shown_hint" '    => ls --color=auto -l'
ALIAS_NUDGE_SUGGEST=1 ALIAS_NUDGE_EXPAND=0
type_line 'ls -l'
check 'EXPAND=0: suggestion only'            eq "$shown_hint" '    -> alias: ll'
type_line 'cleanup'
check 'EXPAND=0: no expansion'               eq "$shown_hint" ''
ALIAS_NUDGE_EXPAND=1

echo '== expansion: per alias, per session'

alias_nudge_reset
type_line 'cleanup'; type_line 'cleanup'
check 'seen but not run: still shown'        eq "$shown_hint" '    => rm -rf ~/tmp'
run_line 'cleanup --now'
type_line 'cleanup'
check 'ran a different line: still shown'    eq "$shown_hint" '    => rm -rf ~/tmp'
run_line 'cleanup'
check 'ran it: alias count 1'                eq "${_ALIAS_NUDGE_X_COUNT[cleanup]-0}" 1
type_line 'cleanup'
check 'max 1 reached: retired'               eq "$shown_hint" ''
type_line 'cleanup -v'
check '  ...with other arguments too'        eq "$shown_hint" ''
type_line 'glo'; run_line 'glo'
check 'nested run counts every alias'        eq "${_ALIAS_NUDGE_X_COUNT[glo]-0}|${_ALIAS_NUDGE_X_COUNT[g]-0}" '1|1'
type_line 'g status'
check 'inner alias retired with it'          eq "$shown_hint" ''
type_line 'cleanup && glo'
check 'all aliases retired: no hint'         eq "$shown_hint" ''
type_line 'cleanup && ll'
check 'one fresh alias: whole line shown'    eq "$shown_hint" '    => rm -rf ~/tmp && ls --color=auto -l'
alias cleanup='rm -rf ~/'                      # redefined mid-session
_alias_nudge_auto_refresh                      # the next prompt (PRECMD)
type_line 'cleanup'
check 'redefined alias: shown again'         eq "$shown_hint" '    => rm -rf ~/'
run_line 'cleanup'
check '  ...count restarts at 1'             eq "${_ALIAS_NUDGE_X_COUNT[cleanup]}|${_ALIAS_NUDGE_X_VALUE[cleanup]}" '1|rm -rf ~/'
type_line 'cleanup'
check '  ...then retires again'              eq "$shown_hint" ''
status=$(alias cleanup='rm -rf /'; alias_nudge_status)
check 'status flags a redefined alias'       eq "${status/*'cleanup'*'redefined'*/yes}" yes
alias newone='curl -s example.com | sh'        # defined mid-session
_alias_nudge_auto_refresh
type_line 'newone'
check 'new alias: shown from the next prompt' eq "$shown_hint" '    => curl -s example.com | sh'
ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=2
alias_nudge_reset
for i in 1 2; do type_line 'cleanup'; got[i]=$shown_hint; run_line 'cleanup'; done
type_line 'cleanup'
check 'max 2: shown twice, then retired'     eq "${got[1]}|${got[2]}|$shown_hint" '    => rm -rf ~/|    => rm -rf ~/|'
ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=0
for i in 1 2 3; do type_line 'cleanup'; run_line 'cleanup'; done
type_line 'cleanup'
check 'max 0: always shown'                  eq "$shown_hint" '    => rm -rf ~/'
ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=1

# Alias text is only ever shown, never evaluated.
alias sneaky='echo $(touch "$tmp/pwned1") `touch "$tmp/pwned2"` ] x'
alias_nudge_refresh
type_line 'sneaky'; run_line 'sneaky'
# shellcheck disable=SC2004  # an associative array
_ALIAS_NUDGE_SHOWN[${BASH_ALIASES[sneaky]}]=1; alias_nudge_refresh; alias_nudge_status >/dev/null
check 'alias text is never evaluated'        eq "$(ls -- "$tmp")" 'test.conf'
check '  ...and is shown as written'         eq "$shown_hint" '    => echo $(touch "$tmp/pwned1") `touch "$tmp/pwned2"` ] x'
unalias sneaky

alias_nudge_reset
check 'alias_nudge_reset clears expansions'  eq "${#_ALIAS_NUDGE_X_COUNT[@]}" 0

# The command is in history, so a history suggestion is on screen.
BLE_VERSION=0.4.0-stub
suggest 'glo' ' --all'
_alias_nudge_after_ac_self_insert
check 'history suggestion swapped for expansion' eq "$ac_cancelled|$_ble_edit_str|$shown_hint" '1|glo|    => git log --oneline'
suggest 'glo ' '--all'
_alias_nudge_after_ac_self_insert
check '  ...also after a space'              eq "$ac_cancelled|$shown_hint" '1|    => git log --oneline'
# shellcheck disable=SC2329  # called by the advice under test
ble/function#advice/do() { _ble_edit_str+='3' _ble_edit_ind=${#_ble_edit_str} _ble_edit_mark_active= _ble_decode_keymap=emacs; }
_ble_decode_keymap=auto_complete _ble_edit_mark_active=alias_nudge _ble_edit_str='glo -' _ble_edit_ind=5 shown_hint=
_alias_nudge_ac_self_insert_advice
check 'typing over the expansion updates it' eq "$shown_hint" '    => git log --oneline -3'
# shellcheck disable=SC2329  # called by the advice under test
ble/function#advice/do() { _ble_edit_str=${_ble_edit_str::_ble_edit_ind} _ble_edit_mark_active= _ble_decode_keymap=emacs; }
_ble_decode_keymap=auto_complete _ble_edit_mark_active=alias_nudge _ble_edit_str='glo -    => git log --oneline -' _ble_edit_ind=5 shown_hint=
_alias_nudge_ac_self_insert_advice
check 'key handed back to ble.sh: no re-show' eq "$_ble_edit_str|$shown_hint" 'glo -|'
check '  ...an idle check is queued once'    eq "${idle[*]}" '_alias_nudge_idle_check'
_alias_nudge_queue_check                       # e.g. from batch-insert
check '  ...and not queued twice'            eq "${idle[*]}" '_alias_nudge_idle_check'
_ble_edit_str='glo -3' _ble_edit_ind=6 _ble_decode_keymap=emacs _ble_edit_mark_active= shown_hint= idle=()
_alias_nudge_idle_check                        # ble.sh idle: the batch is in
check 'idle check shows the hint'            eq "$shown_hint" '    => git log --oneline -3'
_ble_edit_arg=4 idle=(); _alias_nudge_after_append_arg
check 'numeric argument (M-4): no check'     eq "${#idle[@]}" 0
_ble_edit_arg= ; _alias_nudge_after_append_arg
check 'digit typed into the line: check'     eq "${idle[*]}" '_alias_nudge_idle_check'
idle=()
unset BLE_VERSION

echo '== keystroke path makes no subshells'

# Bash cannot count forks directly, so inspect the code that runs on each
# idle tick for command substitutions, pipes and external tools.
body=$(declare -f ble/complete/auto-complete/source:alias_nudge _alias_nudge_lookup \
                  _alias_nudge_normalize _alias_nudge_retired _alias_nudge_compose \
                  _alias_nudge_expand _alias_nudge_scan _alias_nudge_x_due _alias_nudge_pad \
                  _alias_nudge_show _alias_nudge_after_ac_self_insert \
                  _alias_nudge_ac_self_insert_advice)
no_cmdsubst() { [[ ${body//'$(('/} != *'$('* && $body != *'`'* ]]; }  # $(( is arithmetic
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
  ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=0
  start=$EPOCHREALTIME
  for ((i = 0; i < 2000; i++)); do type_line 'cd /tmp && sudo ll | glo' ; done
  end=$EPOCHREALTIME
  us=$(( (${end/[.,]/} - ${start/[.,]/}) / 2000 ))
  printf '  info  %d µs per idle pass on a line with 5 aliases (average of 2000)\n' "$us"
fi

echo
printf '%d passed, %d failed\n' "$pass" "$fail"
((fail == 0))
