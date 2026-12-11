<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/s3koni/alias-nudge/main/assets/page-bash-dark.svg">
  <img src="https://raw.githubusercontent.com/s3koni/alias-nudge/main/assets/page-bash-light.svg" width="880" alt="alias-nudge for Bash with ble.sh: available">
</picture>

<p>
  <a href="https://github.com/s3koni/alias-nudge"><b>Overview</b></a>
  &nbsp;&nbsp;/&nbsp;&nbsp;
  <b>Bash</b>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="https://github.com/s3koni/alias-nudge/tree/zsh">Zsh</a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="https://github.com/s3koni/alias-nudge/tree/fish">Fish</a>
</p>

<p>
  <a href="https://github.com/s3koni/alias-nudge/actions/workflows/ci.yml?query=branch%3Abash"><img src="https://img.shields.io/github/actions/workflow/status/s3koni/alias-nudge/ci.yml?branch=bash&style=flat-square&label=tests" alt="Tests"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7c3aed?style=flat-square" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/bash-4.2%2B-0284c7?style=flat-square" alt="Bash 4.2 or newer">
  <img src="https://img.shields.io/badge/ble.sh-0.4%2B-0284c7?style=flat-square" alt="ble.sh 0.4 or newer">
</p>

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/s3koni/alias-nudge/main/assets/demo-dark.svg">
  <img src="https://raw.githubusercontent.com/s3koni/alias-nudge/main/assets/demo-light.svg" width="880" alt="Animated demo: typing git status shows a grey hint '-> alias: gst'. Pressing Enter runs git status as typed. Typing it again shows no hint.">
</picture>

</div>

## About

alias-nudge reminds you about aliases you already have. When the line you've typed is exactly what one of your aliases expands to, a muted hint appears to the right of the command. This page covers the Bash version, a pure-Bash plugin for [ble.sh](https://github.com/akinomyoga/ble.sh). The [overview](https://github.com/s3koni/alias-nudge) has the other shells.

- **The hint is only visual.** Enter runs exactly what you typed, and any other key dismisses the hint. Hint text never ends up in your command.
- **Hints stop once you've acted on them.** A hint counts only when you run the command while it's showing. After the number of runs you choose (1 by default), that hint doesn't appear again for the rest of the session.
- **You choose where the hint sits.** It can follow the command directly or start a few spaces to the right, so it doesn't crowd what you're typing.
- **Typing stays fast.** Aliases are indexed once, when the plugin loads. On each check the plugin does a couple of associative-array lookups and starts no subshells or external commands such as `grep`, `sed` or `awk`.

## Requirements

- Bash 4.2 or newer. The plugin needs associative arrays and `declare -g`.
- ble.sh 0.4 or newer, with auto-complete turned on. Auto-complete is on by default (`bleopt complete_auto_complete=1`).

## Installation

Installing takes two steps: get the files, then load the plugin from your shell startup file.

### 1. Get the files

Both methods below install the same two files:

- the plugin, at `~/.local/share/alias-nudge/alias-nudge.bash`
- your config file, at `~/.config/alias-nudge/alias-nudge.conf`

#### Download (no git needed)

```bash
mkdir -p ~/.local/share/alias-nudge ~/.config/alias-nudge
curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.bash \
  -o ~/.local/share/alias-nudge/alias-nudge.bash
[ -f ~/.config/alias-nudge/alias-nudge.conf ] ||
  curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.conf \
    -o ~/.config/alias-nudge/alias-nudge.conf
```

To update, run the same commands again. They replace the plugin but keep your config, because the config is only downloaded if you don't have one yet.

#### Or clone with git

```bash
git clone --branch bash --single-branch https://github.com/s3koni/alias-nudge.git ~/.local/share/alias-nudge
mkdir -p ~/.config/alias-nudge
[ -f ~/.config/alias-nudge/alias-nudge.conf ] ||
  cp ~/.local/share/alias-nudge/alias-nudge.conf ~/.config/alias-nudge/
```

To update, run `git -C ~/.local/share/alias-nudge pull`. Your config in `~/.config` isn't affected.

### 2. Load the plugin

Load it from `~/.blerc` or from `~/.bashrc`. You only need one of the two.

#### In `~/.blerc`

```bash
# ~/.blerc
source ~/.local/share/alias-nudge/alias-nudge.bash
```

ble.sh usually reads `~/.blerc` before the aliases defined further down `~/.bashrc`. That's fine: the plugin rebuilds its alias index when ble.sh attaches, and again at each prompt if the number of aliases has changed.

#### In `~/.bashrc`

Source the plugin after ble.sh has loaded:

```bash
# ~/.bashrc
[[ $- == *i* ]] && source ~/.local/share/blesh/ble.sh --attach=none

alias gst='git status'
alias gco='git checkout'
# ... your other aliases ...

[[ ${BLE_VERSION-} ]] && source ~/.local/share/alias-nudge/alias-nudge.bash

[[ ${BLE_VERSION-} ]] && ble-attach
```

## Configuration

All settings live in `alias-nudge.conf`, a short Bash file with a comment above each setting. The plugin reads the first of these files that exists:

1. the file named by `$ALIAS_NUDGE_CONFIG`
2. `~/.config/alias-nudge/alias-nudge.conf` (or under `$XDG_CONFIG_HOME` if you've set it)
3. `alias-nudge.conf` in the same folder as `alias-nudge.bash`

New shells pick up your edits automatically. To apply them to a shell that's already open, run `alias_nudge_reload_config`. If you delete a setting from the file, the plugin uses its default.

| Setting | Default | Meaning |
|---|---|---|
| `ALIAS_NUDGE_ENABLED` | `1` | `1` turns hints on, `0` turns them off. |
| `ALIAS_NUDGE_MAX_PER_SESSION` | `1` | How many times you can run a command while its hint is showing before that hint stops appearing. `0` means hints never stop. |
| `ALIAS_NUDGE_GAP` | `4` | Number of spaces between the end of your command and the hint. `0` puts the hint right after the command. |
| `ALIAS_NUDGE_FORMAT` | `'-> alias: %s'` | `printf` format for the hint text. `%s` is replaced by the alias name. |
| `ALIAS_NUDGE_FACE` | `'fg=242,italic'` | Colour and style of the hint, in `ble-face` syntax, such as `fg=gray` or `fg=244,underline`. |
| `ALIAS_NUDGE_AUTO_REFRESH` | `1` | Rebuilds the alias index before a prompt when aliases have been added or removed. |
| `ALIAS_NUDGE_ACCEPT_KEY` | `''` | A key, such as `'M-a'`, that replaces the line with its alias. Empty means no key is bound. A change to this setting takes effect in new shells. |

What different gaps look like:

```text
ALIAS_NUDGE_GAP=0    $ git status-> alias: gst
ALIAS_NUDGE_GAP=4    $ git status    -> alias: gst
ALIAS_NUDGE_GAP=10   $ git status          -> alias: gst
```

### When a hint counts

A hint counts toward `ALIAS_NUDGE_MAX_PER_SESSION` only when you run the exact command it was shown for, while the hint is showing.

| What you do | Counts? |
|---|---|
| Type `git status`, see the hint, press Enter | Yes |
| See the hint, then keep typing and run `git status -s` | No |
| See the hint, then delete the line or press `C-c` | No* |
| Run `git status` from history or by pasting, so no hint appeared | No* |
| Press `ALIAS_NUDGE_ACCEPT_KEY` to switch to `gst`, then run it | Yes |

\* The plugin remembers the last hint it showed until the next command runs. If you abandon a hinted line and the very next thing you run is that same command, for example from history, it still counts.

## Commands

| Command | What it does |
|---|---|
| `alias_nudge_reload_config` | Re-reads the config file and applies it to the current shell. |
| `alias_nudge_refresh` | Rebuilds the alias index now. Run it after you redefine an existing alias, because automatic refresh only notices when aliases are added or removed. |
| `alias_nudge_reset` | Clears this session's counts, so every hint can appear again. |
| `alias_nudge_status` | Shows which config file is in use, how many aliases are indexed, and how many times each hinted command has been run. |

## Keys while a hint is showing

| Key | Effect |
|---|---|
| Enter | Removes the hint and runs the line exactly as typed. |
| Any character | Removes the hint and types the character normally. |
| Right arrow, End, `C-f`, `C-e` | Removes the hint. Nothing is inserted. |
| `C-g` | Removes the hint. |
| `ALIAS_NUDGE_ACCEPT_KEY` | Replaces the line with the alias, for example `git status` becomes `gst`. This key also works when no hint is showing. |

## Which aliases are hinted

- The plugin indexes every alias in `BASH_ALIASES`, using the command each one expands to. Differences in spacing are ignored, so `git  status` matches `git status`.
- **Self-referencing aliases are skipped.** An alias such as `alias ls='ls --color=auto'`, whose name is also the first word of its own command, is never suggested.
- **Aliases that save no typing are skipped.** If an alias name is not shorter than its command, it isn't hinted.
- **The shortest alias wins.** When several aliases expand to the same command, the plugin suggests the shortest name. Equal lengths are broken alphabetically.
- **Only an exact, complete match shows a hint.** The line must match the whole command, and the cursor must be at the end of the line. `git stat` and `git status -s` show nothing for `alias gst='git status'`.
- **A trailing space hides the hint.** If you type `git status ` with a space at the end, you're about to add arguments, so the hint stays out of the way.
- **The alias hint takes priority over ble.sh's history suggestion.** If `git status -s` is in your history, ble.sh normally suggests it while you type `git status`. Once the line exactly matches an alias, the alias hint replaces that suggestion. After the hint reaches its limit, history suggestions work as normal.
- A hint appears only after you type a character. Recalling a command from history or pasting one does not show a hint.

## How it works

ble.sh's auto-complete runs a list of *sources* (`_ble_complete_auto_source`, normally `history syntax`) when you pause after typing. The plugin adds `ble/complete/auto-complete/source:alias_nudge` to the front of that list. When the line doesn't match an alias, the source returns at once and ble.sh's usual history and syntax suggestions carry on as before.

When the line does match, the plugin calls `ble/complete/auto-complete/enter` to display the gap spaces and hint text as a suggestion, but sets the text to insert on acceptance to an empty string. That's why the keys that normally accept a suggestion only remove the hint. It also sets `_ble_edit_mark_active=alias_nudge`, so ble.sh draws the hint with the `alias_nudge` face (`ble/highlight/layer:region/mark:alias_nudge/get-face`).

| Hook | Purpose |
|---|---|
| `blehook/eval-after-load complete` | Registers the source after ble.sh loads its completion module, which happens lazily. |
| `ble/function#advice around ble/widget/auto_complete/self-insert` | While a history suggestion is showing, ble.sh doesn't check the suggestion sources again, so this advice does the check after each typed character. It covers two cases: the typed text still matches the history suggestion, and the typed text completes the suggestion exactly. |
| `blehook exec_register` | Receives each command line as it's run, and counts it if it matches the hint that was showing. |
| `blehook ATTACH` | Rebuilds the alias index when ble.sh attaches. |
| `blehook PRECMD` | Before each prompt, compares the number of aliases with the last count and rebuilds the index if it changed. |

## Other shells

Each shell has its own branch, because plugin managers expect a shell's files at the root of the repository. The [`main` branch](https://github.com/s3koni/alias-nudge) has an overview and the download commands for every shell.

| Branch | Contents | Status |
|---|---|---|
| [`main`](https://github.com/s3koni/alias-nudge) | Overview and downloads for every shell | |
| [`bash`](https://github.com/s3koni/alias-nudge/tree/bash) | Bash with ble.sh (this branch) | Available |
| [`zsh`](https://github.com/s3koni/alias-nudge/tree/zsh) | Zsh | Coming soon |
| [`fish`](https://github.com/s3koni/alias-nudge/tree/fish) | Fish | Coming soon |

The shell branches don't share history or code, only the idea and the setting names (`ALIAS_NUDGE_*`).

## Development

### Unit tests

```bash
bash test/test-alias-nudge.bash
```

The unit tests run in plain Bash, without ble.sh or a terminal. It uses its own temporary config file, so your settings don't affect it. It replaces the few ble.sh functions the plugin calls with stubs, then checks:

- reading, reloading and validating the config file, and falling back to the bundled one
- alias parsing, choosing the shortest alias, and ignoring differences in spacing
- skipping self-referencing aliases (`ls`, `grep`)
- when hints appear and where: the gap setting, full matches only, cursor at the end of the line, no hint after a trailing space, custom formats, the on/off switch
- replacing a history suggestion with the hint, and leaving it alone for partial matches, retired hints, or a key typed over the hint
- counting only commands that are run while their hint is showing, with limits of 1, 3, and unlimited (0)
- automatic and manual refresh, and that removed aliases aren't hinted
- the ble.sh wiring: source order, face, hooks, the self-insert advice, key bindings, and safe re-sourcing
- that the code run on each check contains no `$(...)`, pipelines or external tools

### Live test

`test/live-test.py` runs the plugin in a real interactive Bash with ble.sh, types like a user, and reads the screen back through the [pyte](https://github.com/selectel/pyte) terminal emulator. It uses a temporary home folder, so your own dotfiles and history aren't touched.

```bash
pip install pyte
git clone --recursive --depth 1 https://github.com/akinomyoga/ble.sh.git
make -C ble.sh
python3 test/live-test.py --blesh ble.sh/out/ble.sh
```

With `--screenshot docs/demo.svg`, it also saves a capture of the real screen. This is the latest one:

<img src="docs/demo.svg" alt="Real capture from the live test: typing git status in ble.sh shows the grey italic hint '-> alias: gst'">

### CI

GitHub Actions runs on every push and pull request:

- `shellcheck` on the plugin, config and tests
- the unit tests on Bash 4.2, 4.3, 4.4, 5.0, 5.1, 5.2 and 5.3
- the live test against the latest ble.sh

## License

[MIT](LICENSE)

<br>

<p align="center"><a href="https://github.com/s3koni/alias-nudge">Back to the alias-nudge overview</a></p>
