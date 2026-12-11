# -*- mode: sh; mode: sh-bash -*-
#
# alias-nudge.bash -- inline "you have an alias for that" hints for ble.sh
#
# When the line you are typing is exactly the expansion of one of your
# aliases (e.g. `git status` while `alias gst='git status'` exists), a muted
# ghost-text suffix is shown after the cursor:
#
#     $ git status    -> alias: gst
#
# The hint is purely visual.  Enter runs the line you typed, and any other key
# simply dismisses the hint.  Once you have run the command a configurable
# number of times after seeing its hint, that hint stops appearing for the
# rest of the shell session.
#
# Usage (after ble.sh is loaded, e.g. in ~/.blerc or ~/.bashrc):
#
#     source /path/to/alias-nudge.bash
#
# Settings live in a config file; see alias-nudge.conf next to this file.
#
# Requirements: Bash >= 4.2 (associative arrays + `declare -g`), ble.sh 0.4+.
#
# https://github.com/s3koni/alias-nudge/tree/bash
# SPDX-License-Identifier: MIT

if [ -z "${BASH_VERSION-}" ] || ((BASH_VERSINFO[0] < 4 || BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 2)); then
  echo 'alias-nudge: Bash 4.2 or newer is required.' >&2
  # shellcheck disable=SC2317  # exit is the fallback when not sourced
  return 1 2>/dev/null || exit 1
fi

declare -g ALIAS_NUDGE_VERSION=0.1.0

# Directory of this file, used to find the bundled alias-nudge.conf.
if [[ ${BASH_SOURCE[0]} == */* ]]; then
  declare -g _ALIAS_NUDGE_DIR=${BASH_SOURCE[0]%/*}
else
  declare -g _ALIAS_NUDGE_DIR=.
fi

#------------------------------------------------------------------------------
# Configuration
#
# Settings are read from the first of these files that exists:
#   1. $ALIAS_NUDGE_CONFIG
#   2. ${XDG_CONFIG_HOME:-~/.config}/alias-nudge/alias-nudge.conf
#   3. alias-nudge.conf next to this script
# Anything a config file leaves unset falls back to the defaults below.

## _alias_nudge_set_defaults
function _alias_nudge_set_defaults {
  : "${ALIAS_NUDGE_ENABLED=1}"                 # 1 = on, anything else = off
  : "${ALIAS_NUDGE_FORMAT=-> alias: %s}"       # printf format, %s = alias name
  : "${ALIAS_NUDGE_GAP=4}"                     # spaces between command and hint
  : "${ALIAS_NUDGE_FACE=fg=242,italic}"        # ble-face spec for the hint
  : "${ALIAS_NUDGE_MAX_PER_SESSION=1}"         # runs before a hint retires; 0 = never retire
  : "${ALIAS_NUDGE_AUTO_REFRESH=1}"            # re-index when alias count changes
  : "${ALIAS_NUDGE_ACCEPT_KEY=}"               # e.g. 'M-a'; empty = no binding
}

## _alias_nudge_validate
##   Replace malformed numeric settings with their defaults, so the code that
##   runs on each keystroke can use them in arithmetic without checks.
function _alias_nudge_validate {
  if ! [[ $ALIAS_NUDGE_GAP =~ ^[0-9]+$ ]]; then
    echo "alias-nudge: ALIAS_NUDGE_GAP='$ALIAS_NUDGE_GAP' is not a number; using 4." >&2
    ALIAS_NUDGE_GAP=4
  fi
  if ! [[ $ALIAS_NUDGE_MAX_PER_SESSION =~ ^[0-9]+$ ]]; then
    echo "alias-nudge: ALIAS_NUDGE_MAX_PER_SESSION='$ALIAS_NUDGE_MAX_PER_SESSION' is not a number; using 1." >&2
    ALIAS_NUDGE_MAX_PER_SESSION=1
  fi
}

## _alias_nudge_find_config
##   @var[out] REPLY  path of the config file in use
function _alias_nudge_find_config {
  local f
  for f in "${ALIAS_NUDGE_CONFIG-}" \
           "${XDG_CONFIG_HOME:-$HOME/.config}/alias-nudge/alias-nudge.conf" \
           "$_ALIAS_NUDGE_DIR/alias-nudge.conf"; do
    if [[ $f && -f $f && -r $f ]]; then
      REPLY=$f
      return 0
    fi
  done
  return 1
}

#------------------------------------------------------------------------------
# State

# expanded command (whitespace-normalised) -> shortest alias name
declare -gA _ALIAS_NUDGE_MAP=()
# every whole-word prefix of every key in _ALIAS_NUDGE_MAP -> 1
#   ("git" and "git status" for "git status"), used for the cheap
#   first-word rejection on each idle tick.
declare -gA _ALIAS_NUDGE_PREFIX=()
# expanded command -> number of times it was run while its hint was shown.
#   Not cleared by alias_nudge_refresh (or by re-sourcing this file); it lives
#   for the whole session.
declare -gA _ALIAS_NUDGE_SHOWN
declare -g _ALIAS_NUDGE_ALIAS_COUNT=-1
# The hint currently on screen (or last shown on this line), waiting for the
# line to be run.  Cleared each time a command line is run.
declare -g _ALIAS_NUDGE_PENDING_KEY= _ALIAS_NUDGE_PENDING_ALIAS=
# Cached padding for ALIAS_NUDGE_GAP.
declare -g _ALIAS_NUDGE_PAD= _ALIAS_NUDGE_PAD_GAP=0

#------------------------------------------------------------------------------
# Pure helpers (no forks, no subshells)

## _alias_nudge_normalize STRING
##   Collapse runs of blanks to one space and trim both ends.
##   @var[out] REPLY
function _alias_nudge_normalize {
  local s=${1//[$'\t\n\r']/ }
  while [[ $s == *'  '* ]]; do s=${s//'  '/' '}; done
  s=${s# }
  REPLY=${s% }
}

## _alias_nudge_lookup STRING
##   O(1) lookup of STRING in the alias index.
##   @var[out] _alias_nudge_key   normalised command (declare local in caller)
##   @var[out] _alias_nudge_name  alias name         (declare local in caller)
##   @exit 0 if STRING is exactly the expansion of a live alias.
function _alias_nudge_lookup {
  # Cheap rejection first: is the first word the start of any indexed command?
  local s=${1#"${1%%[![:space:]]*}"}
  local first=${s%%[[:space:]]*}
  [[ $first && $first != [@*] && ${_ALIAS_NUDGE_PREFIX[$first]-} ]] || return 1

  local REPLY
  _alias_nudge_normalize "$s"
  [[ $REPLY && $REPLY != [@*] ]] || return 1
  _alias_nudge_name=${_ALIAS_NUDGE_MAP[$REPLY]-}
  # Also make sure the alias was not removed since the last refresh.
  [[ $_alias_nudge_name && ${BASH_ALIASES[$_alias_nudge_name]+set} ]] || return 1
  _alias_nudge_key=$REPLY
}

## _alias_nudge_retired KEY
##   @exit 0 if the hint for KEY has used up its per-session allowance.
function _alias_nudge_retired {
  local max=$ALIAS_NUDGE_MAX_PER_SESSION
  [[ $max =~ ^[0-9]+$ ]] || max=1
  ((max > 0 && ${_ALIAS_NUDGE_SHOWN[$1]-0} >= max))
}

## _alias_nudge_render NAME
##   @var[out] REPLY  padding + formatted hint
function _alias_nudge_render {
  local gap=$ALIAS_NUDGE_GAP
  [[ $gap =~ ^[0-9]+$ ]] || gap=4
  if ((gap != _ALIAS_NUDGE_PAD_GAP)) || ((${#_ALIAS_NUDGE_PAD} != gap)); then
    printf -v _ALIAS_NUDGE_PAD '%*s' "$gap" ''
    _ALIAS_NUDGE_PAD_GAP=$gap
  fi
  # shellcheck disable=SC2059  # the user's format string is the format
  printf -v REPLY -- "$ALIAS_NUDGE_FORMAT" "$1"
  [[ $REPLY ]] && REPLY=$_ALIAS_NUDGE_PAD$REPLY
}

#------------------------------------------------------------------------------
# Public commands

## alias_nudge_refresh
##   Rebuild the alias index from BASH_ALIASES.  Call it after redefining an
##   existing alias mid-session (added/removed aliases are picked up
##   automatically, see ALIAS_NUDGE_AUTO_REFRESH).
function alias_nudge_refresh {
  _ALIAS_NUDGE_MAP=()
  _ALIAS_NUDGE_PREFIX=()

  local name key cur first REPLY
  for name in "${!BASH_ALIASES[@]}"; do
    _alias_nudge_normalize "${BASH_ALIASES[$name]}"
    key=$REPLY
    [[ $key && $key != [@*] ]] || continue

    # Skip self-referential aliases such as `alias ls='ls --color=auto'`.
    first=${key%% *}
    [[ $first == "$name" ]] && continue

    # An alias that is not shorter than what it expands to saves nothing.
    ((${#name} < ${#key})) || continue

    # Keep the shortest alias per command (ties broken alphabetically).
    cur=${_ALIAS_NUDGE_MAP[$key]-}
    if [[ ! $cur ]] || ((${#name} < ${#cur})) ||
         { ((${#name} == ${#cur})) && [[ $name < $cur ]]; }; then
      _ALIAS_NUDGE_MAP[$key]=$name
    fi
  done

  local p
  for key in "${!_ALIAS_NUDGE_MAP[@]}"; do
    p=$key
    while :; do
      _ALIAS_NUDGE_PREFIX[$p]=1
      [[ $p == *' '* ]] || break
      p=${p% *}
    done
  done

  _ALIAS_NUDGE_ALIAS_COUNT=${#BASH_ALIASES[@]}
  return 0
}

## alias_nudge_reset
##   Forget how often each hint was acted on, so all hints appear again.
function alias_nudge_reset {
  _ALIAS_NUDGE_SHOWN=()
  _ALIAS_NUDGE_PENDING_KEY= _ALIAS_NUDGE_PENDING_ALIAS=
}

## alias_nudge_reload_config
##   Re-read the config file and apply it to the running session.
function alias_nudge_reload_config {
  local REPLY
  if _alias_nudge_find_config; then
    # shellcheck disable=SC1090
    source "$REPLY" || echo "alias-nudge: error while reading '$REPLY'." >&2
  fi
  _alias_nudge_set_defaults
  _alias_nudge_validate
  [[ ${_ALIAS_NUDGE_BLE_READY-} ]] && _alias_nudge_apply_face
  return 0
}

## alias_nudge_status
##   Print the config file in use and how far each hint has got this session.
function alias_nudge_status {
  local REPLY key max=$ALIAS_NUDGE_MAX_PER_SESSION
  if _alias_nudge_find_config; then
    printf 'config:  %s\n' "$REPLY"
  else
    printf 'config:  (none, using defaults)\n'
  fi
  printf 'aliases: %d indexed\n' "${#_ALIAS_NUDGE_MAP[@]}"
  local note=
  ((max)) || note=' (0 = unlimited)'
  printf 'limit:   %s run(s) per hint per session%s\n' "$max" "$note"
  for key in "${!_ALIAS_NUDGE_SHOWN[@]}"; do
    printf '  %-30s %s/%s\n' "$key" "${_ALIAS_NUDGE_SHOWN[$key]}" "$max"
  done
}

#------------------------------------------------------------------------------
# Hooks run once per command or prompt (never per keystroke)

## _alias_nudge_on_exec COMMAND  (blehook exec_register: the line was run)
##   A hint counts as used only when the user runs the very command it was
##   shown for (or its alias, after alias_nudge/accept).
function _alias_nudge_on_exec {
  [[ $_ALIAS_NUDGE_PENDING_KEY ]] || return 0
  local key=$_ALIAS_NUDGE_PENDING_KEY name=$_ALIAS_NUDGE_PENDING_ALIAS REPLY
  _ALIAS_NUDGE_PENDING_KEY= _ALIAS_NUDGE_PENDING_ALIAS=
  _alias_nudge_normalize "$1"
  if [[ $REPLY == "$key" || $REPLY == "$name" ]]; then
    local n=${_ALIAS_NUDGE_SHOWN[$key]-0}
    _ALIAS_NUDGE_SHOWN[$key]=$((n + 1))
  fi
  return 0
}

## _alias_nudge_auto_refresh  (blehook PRECMD: one integer compare per prompt)
function _alias_nudge_auto_refresh {
  [[ $ALIAS_NUDGE_AUTO_REFRESH == 1 ]] || return 0
  ((${#BASH_ALIASES[@]} == _ALIAS_NUDGE_ALIAS_COUNT)) || alias_nudge_refresh
  return 0
}

#------------------------------------------------------------------------------
# ble.sh integration

## Auto-complete source.  ble/complete/auto-complete.impl calls every entry of
## _ble_complete_auto_source in order on idle after self-insert; we are
## prepended, so returning 1 quickly hands over to the usual history/syntax
## sources.
##   @var[in] _ble_edit_str _ble_edit_ind
function ble/complete/auto-complete/source:alias_nudge {
  [[ $ALIAS_NUDGE_ENABLED == 1 ]] || return 1
  ((_ble_edit_ind == ${#_ble_edit_str})) || return 1
  # A trailing blank means more arguments are coming: stay out of the way.
  [[ $_ble_edit_str == *[[:space:]] ]] && return 1

  local _alias_nudge_key _alias_nudge_name
  _alias_nudge_lookup "$_ble_edit_str" || return 1
  _alias_nudge_retired "$_alias_nudge_key" && return 1

  local REPLY
  _alias_nudge_render "$_alias_nudge_name"
  [[ $REPLY ]] || return 1

  # Insert the hint as a suggestion region [_ble_edit_ind, _ble_edit_mark).
  #   type=r: not a prefix completion, so typed characters never get merged
  #     into the hint; they cancel it and are inserted normally.
  #   comp1=_ble_edit_ind, insert='' and suffix='': "accepting" it with
  #     right/end/C-f/C-j inserts nothing, so the hint text can never become
  #     part of the command.
  #   RET hits auto_complete/cancel-default, which removes the hint and
  #     re-dispatches RET, so exactly the typed line runs.
  ble/complete/auto-complete/enter r "$_ble_edit_ind" "$REPLY" '' '' '' '' || return 1
  _ble_edit_mark_active=alias_nudge   # selects our face, see below

  # Counted in _alias_nudge_on_exec once this line is actually run.
  _ALIAS_NUDGE_PENDING_KEY=$_alias_nudge_key
  _ALIAS_NUDGE_PENDING_ALIAS=$_alias_nudge_name
  return 0
}

## Face for the hint region (consulted by ble/highlight/layer:region/update).
function ble/highlight/layer:region/mark:alias_nudge/get-face {
  face=alias_nudge
}

## @widget alias_nudge/accept
##   Replace the whole line with its alias.  Only bound when
##   ALIAS_NUDGE_ACCEPT_KEY is set.  Works whether or not the hint is
##   currently visible.
function ble/widget/alias_nudge/accept {
  if [[ $_ble_decode_keymap == auto_complete ]]; then
    if [[ $_ble_edit_mark_active != alias_nudge ]]; then
      # Some other suggestion (history, syntax) is showing: drop it and
      # re-run this key in the base keymap.
      ble/widget/auto_complete/cancel-default
      return "$?"
    fi
    ble/widget/auto_complete/cancel
  fi

  local _alias_nudge_key _alias_nudge_name
  if _alias_nudge_lookup "$_ble_edit_str"; then
    ble-edit/content/reset-and-check-dirty "$_alias_nudge_name"
    _ble_edit_ind=${#_ble_edit_str}
    _ble_edit_mark=0
    # Running the alias now counts as acting on the hint.
    _ALIAS_NUDGE_PENDING_KEY=$_alias_nudge_key
    _ALIAS_NUDGE_PENDING_ALIAS=$_alias_nudge_name
    return 0
  fi
  ble/widget/bell
  return 1
}

## _alias_nudge_after_ac_self_insert
##   Runs after ble/widget/auto_complete/self-insert (a key typed while a
##   history/syntax suggestion is on screen), unless our own hint was the one
##   showing.  ble.sh does not consult the auto-complete sources in either of
##   these situations, so without this check the alias hint would never
##   appear once the command is in history:
##   - the typed characters still match the suggestion: ble.sh keeps it
##     (auto_complete keymap), e.g. typing `git status` with `git status -s`
##     in history;
##   - the typed characters complete the suggestion exactly: ble.sh cancels
##     it, and its idle pass then skips because the last widget was not a
##     plain self-insert, e.g. re-typing a command you have run before.
function _alias_nudge_after_ac_self_insert {
  [[ $ALIAS_NUDGE_ENABLED == 1 ]] || return 0

  local typed
  case $_ble_decode_keymap in
  (auto_complete)
    [[ $_ble_edit_mark_active != alias_nudge ]] || return 0
    ((_ble_edit_mark == ${#_ble_edit_str})) || return 0  # suggestion must be the line's tail
    typed=${_ble_edit_str::_ble_edit_ind} ;;
  (emacs|vi_imap)
    ((_ble_edit_ind == ${#_ble_edit_str})) || return 0
    typed=$_ble_edit_str ;;
  (*) return 0 ;;
  esac

  [[ $typed == *[[:space:]] ]] && return 0

  local _alias_nudge_key _alias_nudge_name
  _alias_nudge_lookup "$typed" || return 0
  _alias_nudge_retired "$_alias_nudge_key" && return 0

  [[ $_ble_decode_keymap == auto_complete ]] && ble/widget/auto_complete/cancel
  ble/complete/auto-complete/source:alias_nudge
  return 0
}

## around-advice body for ble/widget/auto_complete/self-insert
function _alias_nudge_ac_self_insert_advice {
  # A key typed over our own hint just dismisses it: leave that alone.
  local was_ours=
  [[ $_ble_edit_mark_active == alias_nudge ]] && was_ours=1
  ble/function#advice/do
  [[ $was_ours ]] || _alias_nudge_after_ac_self_insert
}

function _alias_nudge_install_source {
  ble/function#advice around ble/widget/auto_complete/self-insert _alias_nudge_ac_self_insert_advice

  local s
  for s in "${_ble_complete_auto_source[@]}"; do
    [[ $s == alias_nudge ]] && return 0
  done
  _ble_complete_auto_source=(alias_nudge "${_ble_complete_auto_source[@]}")
}

function _alias_nudge_apply_face {
  # `name:=spec` defines the face (a no-op if it already exists) and
  # `name=spec` sets it, so this also works when reloading the config.
  # Both are deferred by ble.sh until its faces are initialised.
  ble-face "alias_nudge:=$ALIAS_NUDGE_FACE"
  ble-face "alias_nudge=$ALIAS_NUDGE_FACE"
}

function _alias_nudge_ble_setup {
  _alias_nudge_apply_face

  # _ble_complete_auto_source lives in lib/core-complete.sh, which ble.sh
  # loads lazily, so register after it has been loaded.
  blehook/eval-after-load complete _alias_nudge_install_source

  # Index again on attach: in the usual setup ~/.blerc is read before the
  # aliases further down ~/.bashrc are defined.  PRECMD catches aliases added
  # later.  exec_register receives each command line as it is run.
  # (`!=` adds a hook only if absent, so re-sourcing is harmless.)
  blehook ATTACH!=alias_nudge_refresh
  blehook PRECMD!=_alias_nudge_auto_refresh
  blehook exec_register!=_alias_nudge_on_exec

  if [[ $ALIAS_NUDGE_ACCEPT_KEY ]]; then
    local q=\' Q="'\''" key
    key=\'${ALIAS_NUDGE_ACCEPT_KEY//$q/$Q}\'
    blehook/eval-after-load keymap_emacs "ble-bind -m emacs   -f $key alias_nudge/accept"
    blehook/eval-after-load keymap_vi    "ble-bind -m vi_imap -f $key alias_nudge/accept"
    blehook/eval-after-load complete     "ble-bind -m auto_complete -f $key alias_nudge/accept"
  fi
  declare -g _ALIAS_NUDGE_BLE_READY=1
}

#------------------------------------------------------------------------------
# Startup

alias_nudge_reload_config
alias_nudge_refresh

if [[ ${BLE_VERSION-} ]] && declare -F blehook/eval-after-load >/dev/null; then
  _alias_nudge_ble_setup
elif [[ ! ${_ALIAS_NUDGE_NO_BLE_WARNING-} ]]; then
  echo 'alias-nudge: ble.sh is not loaded; hints are inactive (indexing only).' >&2
fi
