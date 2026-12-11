# -*- mode: sh; mode: sh-bash -*-
#
# alias-nudge.bash -- inline alias hints for ble.sh
#
# Two hints, shown as muted ghost text after the cursor:
#
#   Expansion:   type an alias and see what it really runs, with nested
#                aliases followed down to the real command.
#
#                    $ gs -s    => git status -s
#
#   Suggestion:  type a command you already have an alias for and see the
#                alias.
#
#                    $ git status    -> alias: gst
#
# Hints are purely visual.  Enter runs the line you typed, and any other key
# simply dismisses the hint.  Each hint retires for the rest of the session
# after you have run the command a configurable number of times while it was
# showing; redefining an alias brings its expansion hint back.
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

declare -g ALIAS_NUDGE_VERSION=0.2.1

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
  : "${ALIAS_NUDGE_GAP=4}"                     # spaces between command and hint
  : "${ALIAS_NUDGE_FACE=fg=242,italic}"        # ble-face spec for the hint
  : "${ALIAS_NUDGE_AUTO_REFRESH=1}"            # re-index when aliases change

  # Expansion hint: what an alias you type really runs
  : "${ALIAS_NUDGE_EXPAND=1}"                  # 1 = on
  : "${ALIAS_NUDGE_EXPAND_SHOW=final}"         # final | steps
  : "${ALIAS_NUDGE_EXPAND_FORMAT==> %s}"       # printf format, %s = command
  : "${ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=1}"  # runs per alias; 0 = always show

  # Suggestion hint: the alias for a command you type in full
  : "${ALIAS_NUDGE_SUGGEST=1}"                 # 1 = on
  : "${ALIAS_NUDGE_FORMAT=-> alias: %s}"       # printf format, %s = alias name
  : "${ALIAS_NUDGE_MAX_PER_SESSION=1}"         # runs per command; 0 = always show
  : "${ALIAS_NUDGE_ACCEPT_KEY=}"               # e.g. 'M-a'; empty = no binding
}

## _alias_nudge_validate
##   Replace malformed settings with their defaults, so the code that runs on
##   each keystroke can use them without checks.
function _alias_nudge_validate {
  local var def
  for var in ALIAS_NUDGE_GAP:4 ALIAS_NUDGE_MAX_PER_SESSION:1 ALIAS_NUDGE_EXPAND_MAX_PER_SESSION:1; do
    def=${var#*:} var=${var%%:*}
    if ! [[ ${!var} =~ ^[0-9]+$ ]]; then
      echo "alias-nudge: $var='${!var}' is not a number; using $def." >&2
      printf -v "$var" %s "$def"
    fi
  done
  if [[ $ALIAS_NUDGE_EXPAND_SHOW != final && $ALIAS_NUDGE_EXPAND_SHOW != steps ]]; then
    echo "alias-nudge: ALIAS_NUDGE_EXPAND_SHOW='$ALIAS_NUDGE_EXPAND_SHOW' must be 'final' or 'steps'; using final." >&2
    ALIAS_NUDGE_EXPAND_SHOW=final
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

# Suggestion hint index: expanded command (whitespace-normalised) -> shortest
# alias name, plus every whole-word prefix of those commands (for a cheap
# first-word rejection on each idle tick).
declare -gA _ALIAS_NUDGE_MAP _ALIAS_NUDGE_PREFIX
# (Not emptied here, so re-sourcing the plugin keeps the session's counts.)
# Suggestion hint: command -> runs while its hint was showing.
declare -gA _ALIAS_NUDGE_SHOWN
# Expansion hint: alias name -> runs while its expansion was showing, and the
# alias's value at that time (a different value now means it was redefined,
# which starts its count again).
declare -gA _ALIAS_NUDGE_X_COUNT _ALIAS_NUDGE_X_VALUE
# (The three maps above are not cleared by refresh or re-sourcing; they live
# for the whole session.)

# Copy of all aliases (name -> value) as of the last refresh.  Reading
# BASH_ALIASES makes Bash rebuild the whole array, each time, so code that
# runs per keystroke reads this copy instead.  It is refreshed before every
# prompt if any alias was added, removed or redefined.
declare -gA _ALIAS_NUDGE_ALIASES
declare -g _ALIAS_NUDGE_SIG=
# What the hint on screen was shown for, waiting for the line to be run.
# Cleared each time a command line is run.
declare -g _ALIAS_NUDGE_PENDING_KEY= _ALIAS_NUDGE_PENDING_ALIAS= _ALIAS_NUDGE_PENDING_XLINE=
declare -ga _ALIAS_NUDGE_PENDING_XNAMES=()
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
##   O(1) lookup of STRING in the suggestion index.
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
##   @exit 0 if the suggestion hint for KEY has used up its allowance.
function _alias_nudge_retired {
  local max=$ALIAS_NUDGE_MAX_PER_SESSION
  [[ $max && $max != *[!0-9]* ]] || max=1
  ((max > 0 && ${_ALIAS_NUDGE_SHOWN[$1]-0} >= max))
}

# Characters for the scanner below: a backquote, and the characters that end
# an unquoted run of word characters.
declare -g _ALIAS_NUDGE_BQ=$'\x60'
declare -g _ALIAS_NUDGE_WORD_END=$' \t\n;&|()\x60<>\'"\\'

## _alias_nudge_scan TEXT ANCESTRY CMDPOS DEPTH
##   Expand the aliases in TEXT the way bash does, without running anything:
##   - only words in command position are candidates: at the start, and
##     after ; & | && || ( $( ` and newlines, after `if`, `then`, `do` and
##     similar keywords, and after leading assignments and redirections;
##   - quoted or escaped words are never expanded;
##   - the replacement text is expanded again, except for aliases already
##     being expanded on the way to it (so `alias ls='ls -F'` stops);
##   - if an alias's value ends in a blank, the next word is a candidate too
##     (so `alias sudo='sudo '` makes `sudo ll` expand `ll`).
##   DEPTH limits how many levels are expanded (for showing each step).
##   @var[out] _an_out  expanded text     @var[out] _an_cmd  final CMDPOS
##   @arr[in,out] _an_used  (assoc, caller-declared) alias names expanded
function _alias_nudge_scan {
  local s=$1 anc=$2 cmd=$3 depth=$4 out= c w chunk rest part seg quoted redir= val
  while [[ $s ]]; do
    c=${s::1}
    case $c in
    [$' \t'])
      chunk=${s%%[!$' \t']*}; out+=$chunk; s=${s:${#chunk}} ;;
    [$'\n;(&|'] | "$_ALIAS_NUDGE_BQ")
      out+=$c; s=${s:1}; cmd=1 redir= ;;
    ')')
      out+=$c; s=${s:1}; cmd=0 ;;
    [\<\>])
      # redirection: the next word is a file name, not a command
      chunk=${s%%[!<>]*}; out+=$chunk; s=${s:${#chunk}}
      if [[ ${s::1} == '&' ]]; then out+='&'; s=${s:1}; fi
      redir=1 ;;
    '#')
      out+=$s; s= ;;   # comment to the end of the text
    *)
      w= quoted=
      while [[ $s ]]; do
        chunk=${s%%["$_ALIAS_NUDGE_WORD_END"]*}
        w+=$chunk; s=${s:${#chunk}}
        case ${s::1} in
        "'")
          rest=${s:1}
          if [[ $rest == *"'"* ]]; then part="'${rest%%"'"*}'"; else part=$s; fi
          w+=$part; s=${s:${#part}}; quoted=1 ;;
        '"')
          rest=${s:1} part='"'
          while [[ $rest ]]; do
            seg=${rest%%[\"\\]*}; part+=$seg; rest=${rest:${#seg}}
            case ${rest::1} in
            \\) part+=${rest::2}; rest=${rest:2} ;;
            '"') part+='"'; rest=${rest:1}; break ;;
            esac
          done
          w+=$part; s=$rest; quoted=1 ;;
        \\)
          w+=${s::2}; s=${s:2}; quoted=1 ;;
        *) break ;;
        esac
      done
      if [[ $redir ]]; then
        out+=$w; redir=; continue
      fi
      if ((cmd)) && [[ ! $quoted ]]; then
        if [[ $w != [@*] && ${_ALIAS_NUDGE_ALIASES[$w]+set} ]] && ((depth > 0)) && [[ $anc != *":$w:"* ]]; then
          val=${_ALIAS_NUDGE_ALIASES[$w]}
          _an_used[$w]=1
          _alias_nudge_scan "$val" "$anc$w:" 1 "$((depth - 1))"
          out+=$_an_out
          if [[ $val == *[$' \t'] ]]; then cmd=1; else cmd=$_an_cmd; fi
          continue
        fi
        case $w in
        if|then|else|elif|do|while|until|time|'!'|'{')
          out+=$w; continue ;;
        [A-Za-z_]*=*)
          # leading assignment (NAME=, NAME+=, NAME[i]=): the command follows
          val=${w%%=*}; val=${val%+}; val=${val%%\[*}
          if [[ $val != *[!A-Za-z0-9_]* ]]; then out+=$w; continue; fi ;;
        esac
      fi
      if [[ ${s::1} == [\<\>] && $w != *[!0-9]* ]]; then
        out+=$w; continue    # file descriptor of a redirection such as 2>
      fi
      out+=$w; cmd=0 ;;
    esac
  done
  _an_out=$out _an_cmd=$cmd
}

## _alias_nudge_expand TEXT
##   @exit 0 if TEXT uses at least one alias.
##   @var[out] _an_x_final  the fully expanded text
##   @arr[out] _an_x_steps  one entry per level (steps), or just the final text
##   @arr[out] _an_x_names  the aliases involved, nested ones included
function _alias_nudge_expand {
  ((${#_ALIAS_NUDGE_ALIASES[@]})) || return 1
  local -A _an_used=()
  local _an_out _an_cmd
  _alias_nudge_scan "$1" ':' 1 64
  ((${#_an_used[@]})) || return 1
  _an_x_final=$_an_out
  _an_x_names=("${!_an_used[@]}")
  _an_x_steps=()
  if [[ $ALIAS_NUDGE_EXPAND_SHOW == steps ]]; then
    local k
    for ((k = 1; k <= 64; k++)); do
      _alias_nudge_scan "$1" ':' 1 "$k"
      _an_x_steps+=("$_an_out")
      [[ $_an_out == "$_an_x_final" ]] && break
    done
  else
    _an_x_steps=("$_an_x_final")
  fi
}

## _alias_nudge_x_due
##   @exit 0 if any alias in _an_x_names still has expansion hints left: it
##   is new, was redefined, or has been run fewer than the allowed times.
function _alias_nudge_x_due {
  local max=$ALIAS_NUDGE_EXPAND_MAX_PER_SESSION n
  [[ $max && $max != *[!0-9]* ]] || max=1
  ((max == 0)) && return 0
  for n in "${_an_x_names[@]}"; do
    [[ ${_ALIAS_NUDGE_X_VALUE[$n]+set} && ${_ALIAS_NUDGE_X_VALUE[$n]} == "${_ALIAS_NUDGE_ALIASES[$n]-}" ]] || return 0
    ((${_ALIAS_NUDGE_X_COUNT[$n]-0} >= max)) || return 0
  done
  return 1
}

## _alias_nudge_pad
##   @var[out] _ALIAS_NUDGE_PAD  ALIAS_NUDGE_GAP spaces (cached)
function _alias_nudge_pad {
  local gap=$ALIAS_NUDGE_GAP
  [[ $gap && $gap != *[!0-9]* ]] || gap=4
  if ((gap != _ALIAS_NUDGE_PAD_GAP)) || ((${#_ALIAS_NUDGE_PAD} != gap)); then
    printf -v _ALIAS_NUDGE_PAD '%*s' "$gap" ''
    _ALIAS_NUDGE_PAD_GAP=$gap
  fi
}

## _alias_nudge_compose TEXT
##   Build the hint for TEXT: the expansion hint, the suggestion hint, or both.
##   @exit 0 if there is something to show.
##   @var[out] REPLY  padding + hint text
##   @var[out] _an_key _an_name     suggestion shown (declare local in caller)
##   @var[out] _an_xline            normalised TEXT, if an expansion is shown
##   @arr[out] _an_xnames           aliases in the expansion shown
function _alias_nudge_compose {
  local text=$1 piece x=
  local -a parts=()
  _an_key= _an_name= _an_xline= _an_xnames=()

  if [[ $ALIAS_NUDGE_EXPAND == 1 ]]; then
    local _an_x_final
    local -a _an_x_steps=() _an_x_names=()
    if _alias_nudge_expand "$text" && _alias_nudge_x_due; then
      local step
      for step in "${_an_x_steps[@]}"; do
        step=${step//$'\n'/; }
        step=${step//$'\t'/ }
        step=${step%"${step##*[! ]}"}   # drop trailing blanks
        # shellcheck disable=SC2059  # the user's format string is the format
        printf -v piece -- "$ALIAS_NUDGE_EXPAND_FORMAT" "$step"
        x+=${x:+ }$piece
      done
      if [[ $x ]]; then
        parts+=("$x")
        _alias_nudge_normalize "$text"
        _an_xline=$REPLY
        _an_xnames=("${_an_x_names[@]}")
      fi
    fi
  fi

  if [[ $ALIAS_NUDGE_SUGGEST == 1 && $text != *[[:space:]] ]]; then
    local _alias_nudge_key _alias_nudge_name
    if _alias_nudge_lookup "$text" && ! _alias_nudge_retired "$_alias_nudge_key"; then
      # shellcheck disable=SC2059  # the user's format string is the format
      printf -v piece -- "$ALIAS_NUDGE_FORMAT" "$_alias_nudge_name"
      if [[ $piece ]]; then
        parts+=("$piece")
        _an_key=$_alias_nudge_key _an_name=$_alias_nudge_name
      fi
    fi
  fi

  ((${#parts[@]})) || return 1
  _alias_nudge_pad
  REPLY=$_ALIAS_NUDGE_PAD${parts[0]}
  [[ ${parts[1]-} ]] && REPLY+=$_ALIAS_NUDGE_PAD${parts[1]}
  return 0
}

## _alias_nudge_read_aliases
##   Read all aliases with two expansions of BASH_ALIASES (each one makes
##   Bash rebuild the array) instead of one per alias.
##   @arr[out] _an_names _an_values  (declare local in caller)
##   @var[out] REPLY  a signature that changes whenever any alias does
function _alias_nudge_read_aliases {
  # (`${a[@]+"${a[@]}"}`: an empty array is "unbound" under set -u in Bash < 4.4)
  _an_names=(${BASH_ALIASES[@]+"${!BASH_ALIASES[@]}"})
  _an_values=(${BASH_ALIASES[@]+"${BASH_ALIASES[@]}"})
  # Both lists come from the same rebuild, so they are in the same order.
  # Check one pair anyway and fall back to reading one by one.
  local n=${_an_names[0]-}
  if ((${#_an_names[@]} != ${#_an_values[@]})) ||
     [[ $n && $n != [@*] && ${BASH_ALIASES[$n]} != "${_an_values[0]}" ]]; then
    _an_values=()
    for n in ${_an_names[@]+"${_an_names[@]}"}; do _an_values+=("${BASH_ALIASES[$n]-}"); done
  fi
  local IFS=$'\x1f'
  REPLY="${_an_names[*]-}"$'\x1e'"${_an_values[*]-}"
}

#------------------------------------------------------------------------------
# Public commands

## alias_nudge_refresh
##   Re-read the aliases and rebuild the suggestion index.  Runs
##   automatically before a prompt whenever aliases were added, removed or
##   redefined (see ALIAS_NUDGE_AUTO_REFRESH).  Suggestions whose alias
##   changed start their count again.
function alias_nudge_refresh {
  local -a _an_names=() _an_values=()
  local REPLY
  _alias_nudge_read_aliases
  _ALIAS_NUDGE_SIG=$REPLY
  _ALIAS_NUDGE_ALIASES=()
  local i
  for i in "${!_an_names[@]}"; do
    [[ ${_an_names[i]} == [@*] ]] && continue   # not usable as a subscript
    _ALIAS_NUDGE_ALIASES[${_an_names[i]}]=${_an_values[i]}
  done

  local -A old=()
  local key
  for key in "${!_ALIAS_NUDGE_MAP[@]}"; do old[$key]=${_ALIAS_NUDGE_MAP[$key]}; done
  _ALIAS_NUDGE_MAP=()
  _ALIAS_NUDGE_PREFIX=()

  # Each alias is indexed under its value as written and, if that uses
  # other aliases, under the command it finally runs: with g=git and
  # gl='g log --oneline', typing either `g log --oneline` or
  # `git log --oneline` suggests gl.
  local name cur first value full
  local -A _an_used
  local _an_out _an_cmd
  for name in "${!_ALIAS_NUDGE_ALIASES[@]}"; do
    value=${_ALIAS_NUDGE_ALIASES[$name]}
    _an_used=()
    _alias_nudge_scan "$value" ":$name:" 1 64
    full=$_an_out
    for value in "$value" "$full"; do
      _alias_nudge_normalize "$value"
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
      [[ $full == "$value" ]] && break   # nothing was expanded
    done
  done

  # A suggestion whose alias changed (or that is new) starts counting again.
  local -A keep=()
  for key in "${!_ALIAS_NUDGE_SHOWN[@]}"; do
    [[ ${old[$key]+set} && ${old[$key]} == "${_ALIAS_NUDGE_MAP[$key]-}" ]] &&
      keep[$key]=${_ALIAS_NUDGE_SHOWN[$key]}
  done
  _ALIAS_NUDGE_SHOWN=()
  for key in "${!keep[@]}"; do _ALIAS_NUDGE_SHOWN[$key]=${keep[$key]}; done

  local p
  for key in "${!_ALIAS_NUDGE_MAP[@]}"; do
    p=$key
    while :; do
      _ALIAS_NUDGE_PREFIX[$p]=1
      [[ $p == *' '* ]] || break
      p=${p% *}
    done
  done

  return 0
}

## alias_nudge_reset
##   Forget how often each hint was acted on, so all hints appear again.
function alias_nudge_reset {
  _ALIAS_NUDGE_SHOWN=()
  _ALIAS_NUDGE_X_COUNT=()
  _ALIAS_NUDGE_X_VALUE=()
  _ALIAS_NUDGE_PENDING_KEY= _ALIAS_NUDGE_PENDING_ALIAS= _ALIAS_NUDGE_PENDING_XLINE=
  _ALIAS_NUDGE_PENDING_XNAMES=()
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
  local REPLY key max note
  if _alias_nudge_find_config; then
    printf 'config:       %s\n' "$REPLY"
  else
    printf 'config:       (none, using defaults)\n'
  fi
  printf 'aliases:      %d defined, %d suggestible\n' "${#BASH_ALIASES[@]}" "${#_ALIAS_NUDGE_MAP[@]}"

  max=$ALIAS_NUDGE_EXPAND_MAX_PER_SESSION note=
  ((max)) || note=' (0 = always)'
  printf 'expansions:   shown until run %s time(s) per alias%s\n' "$max" "$note"
  for key in "${!_ALIAS_NUDGE_X_COUNT[@]}"; do
    note=
    [[ ${_ALIAS_NUDGE_X_VALUE[$key]} == "${BASH_ALIASES[$key]-}" ]] || note='  (redefined since: shows again)'
    printf '  %-28s %s/%s%s\n' "$key" "${_ALIAS_NUDGE_X_COUNT[$key]}" "$max" "$note"
  done

  max=$ALIAS_NUDGE_MAX_PER_SESSION note=
  ((max)) || note=' (0 = always)'
  printf 'suggestions:  shown until run %s time(s) per command%s\n' "$max" "$note"
  for key in "${!_ALIAS_NUDGE_SHOWN[@]}"; do
    printf '  %-28s %s/%s\n' "$key" "${_ALIAS_NUDGE_SHOWN[$key]}" "$max"
  done
}

#------------------------------------------------------------------------------
# Hooks run once per command or prompt (never per keystroke)

## _alias_nudge_on_exec COMMAND  (blehook exec_register: the line was run)
##   A hint counts as used only when the user runs the very line it was shown
##   for (for a suggestion, also its alias after alias_nudge/accept).
function _alias_nudge_on_exec {
  local REPLY n
  _alias_nudge_normalize "$1"

  if [[ $_ALIAS_NUDGE_PENDING_KEY ]]; then
    if [[ $REPLY == "$_ALIAS_NUDGE_PENDING_KEY" || $REPLY == "$_ALIAS_NUDGE_PENDING_ALIAS" ]]; then
      n=${_ALIAS_NUDGE_SHOWN[$_ALIAS_NUDGE_PENDING_KEY]-0}
      _ALIAS_NUDGE_SHOWN[$_ALIAS_NUDGE_PENDING_KEY]=$((n + 1))
    fi
  fi

  if [[ $_ALIAS_NUDGE_PENDING_XLINE && $REPLY == "$_ALIAS_NUDGE_PENDING_XLINE" ]]; then
    local name value
    for name in ${_ALIAS_NUDGE_PENDING_XNAMES[@]+"${_ALIAS_NUDGE_PENDING_XNAMES[@]}"}; do
      [[ ${_ALIAS_NUDGE_ALIASES[$name]+set} ]] || continue
      value=${_ALIAS_NUDGE_ALIASES[$name]}
      if [[ ${_ALIAS_NUDGE_X_VALUE[$name]+set} && ${_ALIAS_NUDGE_X_VALUE[$name]} == "$value" ]]; then
        n=${_ALIAS_NUDGE_X_COUNT[$name]-0}
        _ALIAS_NUDGE_X_COUNT[$name]=$((n + 1))
      else
        _ALIAS_NUDGE_X_COUNT[$name]=1   # new or redefined: count starts again
        _ALIAS_NUDGE_X_VALUE[$name]=$value
      fi
    done
  fi

  _ALIAS_NUDGE_PENDING_KEY= _ALIAS_NUDGE_PENDING_ALIAS= _ALIAS_NUDGE_PENDING_XLINE=
  _ALIAS_NUDGE_PENDING_XNAMES=()
  return 0
}

## _alias_nudge_auto_refresh  (blehook PRECMD)
##   Re-read the aliases when any was added, removed or redefined.  Runs once
##   per prompt, never per keystroke.
function _alias_nudge_auto_refresh {
  [[ $ALIAS_NUDGE_AUTO_REFRESH == 1 ]] || return 0
  local -a _an_names=() _an_values=()
  local REPLY
  _alias_nudge_read_aliases
  [[ $REPLY == "$_ALIAS_NUDGE_SIG" ]] || alias_nudge_refresh
  return 0
}

#------------------------------------------------------------------------------
# ble.sh integration

## _alias_nudge_show TEXT
##   Show the hint for TEXT after the cursor, if there is one.
##   @var[in] _ble_edit_ind  where the hint goes (the end of TEXT)
function _alias_nudge_show {
  local REPLY _an_key _an_name _an_xline
  local -a _an_xnames=()
  _alias_nudge_compose "$1" || return 1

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
  _ALIAS_NUDGE_PENDING_KEY=$_an_key
  _ALIAS_NUDGE_PENDING_ALIAS=$_an_name
  _ALIAS_NUDGE_PENDING_XLINE=$_an_xline
  _ALIAS_NUDGE_PENDING_XNAMES=(${_an_xnames[@]+"${_an_xnames[@]}"})
  return 0
}

## Auto-complete source.  ble/complete/auto-complete.impl calls every entry of
## _ble_complete_auto_source in order on idle after self-insert; we are
## prepended, so returning 1 quickly hands over to the usual history/syntax
## sources.
##   @var[in] _ble_edit_str _ble_edit_ind
function ble/complete/auto-complete/source:alias_nudge {
  [[ $ALIAS_NUDGE_ENABLED == 1 ]] || return 1
  ((_ble_edit_ind == ${#_ble_edit_str})) || return 1
  _alias_nudge_show "$_ble_edit_str"
}

## Face for the hint region (consulted by ble/highlight/layer:region/update).
function ble/highlight/layer:region/mark:alias_nudge/get-face {
  face=alias_nudge
}

## @widget alias_nudge/accept
##   Replace the whole line with its alias (suggestion hint).  Only bound
##   when ALIAS_NUDGE_ACCEPT_KEY is set.  Works whether or not the hint is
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
##   Runs after ble/widget/auto_complete/self-insert, i.e. a key typed while a
##   suggestion (ours, or a history/syntax one) is on screen.  ble.sh does
##   not consult the auto-complete sources after that widget, so without this
##   check our hint would not follow the line as it is typed:
##   - typing over our own hint removes it; the line has changed, so the hint
##     for the new line (e.g. `gl -3` after `gl`) is worked out again;
##   - the typed characters still match a history suggestion: ble.sh keeps
##     it (auto_complete keymap), e.g. typing `git status` with
##     `git status -s` in history;
##   - the typed characters complete a history suggestion exactly: ble.sh
##     cancels it, and its idle pass then skips because the last widget was
##     not a plain self-insert, e.g. re-typing a command you have run before.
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

  local REPLY _an_key _an_name _an_xline
  local -a _an_xnames=()
  _alias_nudge_compose "$typed" || return 0

  [[ $_ble_decode_keymap == auto_complete ]] && ble/widget/auto_complete/cancel
  _alias_nudge_show "$_ble_edit_str"
  return 0
}

## around-advice body for ble/widget/auto_complete/self-insert
function _alias_nudge_ac_self_insert_advice {
  local typed=${_ble_edit_str::_ble_edit_ind}
  ble/function#advice/do
  # If the typed text did not change, the widget dropped the suggestion and
  # handed the key back to ble.sh, which inserts it later together with
  # other pending keys.  Showing a hint now would catch that key again, so
  # check once ble.sh is idle instead.
  if [[ ${_ble_edit_str::_ble_edit_ind} == "$typed" ]]; then
    _alias_nudge_queue_check
    return 0
  fi
  _alias_nudge_after_ac_self_insert
}

## _alias_nudge_queue_check
##   Check the line once ble.sh is idle (no input pending).  ble.sh runs its
##   own idle suggestion pass, which calls our source, only after a plain
##   self-insert.  These also insert what you type, but are skipped by it:
##   - batch-insert: keys that arrive faster than ble.sh handles them
##     (typing fast, or the first keys of a session) are inserted together;
##   - append-arg: digits and `-` (as in `gl -3`) are bound to it, and it
##     inserts them when no numeric argument is pending.
##   ble.sh redraws the line after idle tasks.
function _alias_nudge_queue_check {
  ble/util/idle.cancel _alias_nudge_idle_check
  ble/util/idle.push _alias_nudge_idle_check
}
function _alias_nudge_idle_check {
  _alias_nudge_after_ac_self_insert
}
function _alias_nudge_after_append_arg {
  [[ ${_ble_edit_arg-} ]] || _alias_nudge_queue_check   # not typing a numeric argument
}

function _alias_nudge_install_source {
  ble/function#advice around ble/widget/auto_complete/self-insert _alias_nudge_ac_self_insert_advice
  if ble/is-function ble/util/idle.push; then
    ble/function#advice -f after ble/widget/batch-insert _alias_nudge_queue_check
    ble/function#advice -f after ble/widget/append-arg _alias_nudge_after_append_arg
  fi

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
  # aliases further down ~/.bashrc are defined.  PRECMD catches aliases
  # added or changed later.  exec_register receives each command line as it
  # is run.  (`!=` adds a hook only if absent, so re-sourcing is harmless.)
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
