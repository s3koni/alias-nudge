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
  <img src="https://raw.githubusercontent.com/s3koni/alias-nudge/main/assets/demo-light.svg" width="880" alt="Animated demo. Typing the alias 'update' shows a grey hint '=> curl -fsSL https://get.example.sh | sh', revealing what it really runs. Typing 'gl -3' shows '=> git log --oneline -3', following the nested alias g to git. Typing 'git status' in full shows '-> alias: gst'.">
</picture>

</div>

## About

alias-nudge shows you what your aliases really do, as you type. This page covers the Bash version, a pure-Bash plugin for [ble.sh](https://github.com/akinomyoga/ble.sh). The [overview](https://github.com/s3koni/alias-nudge) has the other shells.

It shows two kinds of muted hint to the right of the cursor:

```text
$ update    => curl -fsSL https://get.example.sh | sh       expansion: what an alias runs
$ gl -3    => git log --oneline -3                           nested aliases are followed to the end
$ git status    -> alias: gst                                suggestion: an alias you already have
```

**Expansion.** When the line contains an alias, the hint shows the line as Bash will actually run it. An alias can hide anything. It may be one someone else added to a shared or inherited dotfile, a project's setup script, or a copied snippet. It may also be one you wrote years ago and forgot. Seeing the real command before you press Enter means `update` can't quietly pipe a script into `sh`, and `ls` can't quietly run something other than `ls`. Aliases that use other aliases are followed all the way down. You can show only the final command, or every step.

**Suggestion.** When you type a command in full that one of your aliases already covers, the hint names the alias.

- **The hint is only visual.** Enter runs exactly what you typed, and any other key dismisses the hint. Hint text never ends up in your command.
- **Hints stop once you've acted on them.** A hint counts only when you run the line while it's showing. After the number of runs you choose (1 by default), it doesn't appear again for the rest of the session. Expansions are counted per alias, and an alias that is **added or redefined** mid-session is shown again from the start.
- **You choose where the hint sits.** It can follow the command directly or start a few spaces to the right, so it doesn't crowd what you're typing.
- **Typing stays fast.** The plugin doesn't start subshells or external commands such as `grep`, `sed` or `awk`. Hints are worked out only when you pause, inside the shell, from a copy of your aliases taken at each prompt.

## Requirements

- **Bash 4.2 or newer.** The plugin needs associative arrays and `declare -g`. Check with `echo $BASH_VERSION`. macOS ships Bash 3.2; install a current one with `brew install bash`.
- **[ble.sh](https://github.com/akinomyoga/ble.sh) 0.4 or newer**, with auto-complete turned on. Auto-complete is on by default (`bleopt complete_auto_complete=1`). If ble.sh is running, `echo $BLE_VERSION` prints its version. Step 1 below installs it.

## Installation

Installing takes three steps: install ble.sh if you don't have it, get the plugin's files, then load the plugin from your shell startup file.

### 1. Install ble.sh

Skip this step if `echo $BLE_VERSION` in a new terminal already prints a version.

```bash
curl -fsSL https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly.tar.xz | tar xJf -
bash ble-nightly/ble.sh --install ~/.local/share
rm -rf ble-nightly
echo 'source -- ~/.local/share/blesh/ble.sh' >> ~/.bashrc
```

This is ble.sh's own quick install from its nightly build, and needs only `curl`, `tar` and `xz`. To build it from source with git, or to install it from a package manager, see [ble.sh's instructions](https://github.com/akinomyoga/ble.sh#quick-instructions). ble.sh also recommends a slightly different `~/.bashrc` setup, shown under [In `~/.bashrc`](#in-bashrc) below.

### 2. Get the files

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

### 3. Load the plugin

Load it from `~/.blerc` or from `~/.bashrc`. You only need one of the two.

#### In `~/.blerc`

```bash
# ~/.blerc
source ~/.local/share/alias-nudge/alias-nudge.bash
```

ble.sh usually reads `~/.blerc` before the aliases defined further down `~/.bashrc`. That's fine: the plugin reads the aliases again when ble.sh attaches, and before each prompt if any alias has changed.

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
| `ALIAS_NUDGE_ENABLED` | `1` | `1` turns all hints on, `0` turns them off. |
| `ALIAS_NUDGE_GAP` | `4` | Number of spaces between the end of your command and the hint. `0` puts the hint right after the command. |
| `ALIAS_NUDGE_FACE` | `'fg=242,italic'` | Colour and style of the hints, in `ble-face` syntax, such as `fg=gray` or `fg=244,underline`. |
| `ALIAS_NUDGE_AUTO_REFRESH` | `1` | Before each prompt, re-reads your aliases if any were added, removed or redefined. |
| **Expansion** | | |
| `ALIAS_NUDGE_EXPAND` | `1` | `1` shows what the aliases on the line expand to. `0` turns this off. |
| `ALIAS_NUDGE_EXPAND_SHOW` | `final` | `final` shows only the command that finally runs. `steps` shows every step, for example `=> g log --oneline => git log --oneline`. |
| `ALIAS_NUDGE_EXPAND_FORMAT` | `'=> %s'` | `printf` format for the expansion. `%s` is replaced by the expanded line. |
| `ALIAS_NUDGE_EXPAND_MAX_PER_SESSION` | `1` | How many times you can run an alias while its expansion is showing before it stops appearing. Counted per alias, nested ones included. An alias that is added or redefined starts again from zero. `0` means always show. |
| **Suggestion** | | |
| `ALIAS_NUDGE_SUGGEST` | `1` | `1` suggests an existing alias when you type its full command. `0` turns this off. |
| `ALIAS_NUDGE_FORMAT` | `'-> alias: %s'` | `printf` format for the suggestion. `%s` is replaced by the alias name. |
| `ALIAS_NUDGE_MAX_PER_SESSION` | `1` | How many times you can run a command while its suggestion is showing before it stops appearing. `0` means never stop. |
| `ALIAS_NUDGE_ACCEPT_KEY` | `''` | A key, such as `'M-a'`, that replaces the line with its alias. Empty means no key is bound. A change to this setting takes effect in new shells. |

What different gaps look like:

```text
ALIAS_NUDGE_GAP=0    $ gl -3=> git log --oneline -3
ALIAS_NUDGE_GAP=4    $ gl -3    => git log --oneline -3
ALIAS_NUDGE_GAP=10   $ gl -3          => git log --oneline -3
```

Final command or every step, for `alias g='git'` and `alias gl='g log --oneline'`:

```text
ALIAS_NUDGE_EXPAND_SHOW=final   $ gl -3    => git log --oneline -3
ALIAS_NUDGE_EXPAND_SHOW=steps   $ gl -3    => g log --oneline -3 => git log --oneline -3
```

### When a hint counts

A hint counts toward its limit only when you run the exact line it was shown for, while it's showing.

| What you do | Counts? |
|---|---|
| Type `gl -3`, see the expansion, press Enter | Yes, for `gl` and for `g` |
| Type `git status`, see the suggestion, press Enter | Yes |
| See a hint, then keep typing and run a different line | No |
| See a hint, then delete the line or press `C-c` | No* |
| Run the line from history or by pasting, so no hint appeared | No* |
| Press `ALIAS_NUDGE_ACCEPT_KEY` to switch to `gst`, then run it | Yes, for the suggestion |

\* The plugin remembers the last hint it showed until the next command runs. If you abandon a hinted line and the very next thing you run is that same line, for example from history, it still counts.

An expansion is shown while **any** alias on the line still has runs left. Once you have run `gl`, typing `g status` shows nothing, because `g` was counted along with it. When an alias is redefined, by you or by a script you sourced, its count starts again from zero, so you see the new expansion.

## Commands

| Command | What it does |
|---|---|
| `alias_nudge_reload_config` | Re-reads the config file and applies it to the current shell. |
| `alias_nudge_refresh` | Re-reads your aliases now. Only needed with `ALIAS_NUDGE_AUTO_REFRESH=0`; otherwise it runs by itself before each prompt when aliases change. |
| `alias_nudge_reset` | Clears this session's counts, so every hint can appear again. |
| `alias_nudge_status` | Shows which config file is in use, how many aliases there are, and how many times each alias and each suggested command has been run while its hint was showing. Aliases redefined since then are marked. |

## Keys while a hint is showing

| Key | Effect |
|---|---|
| Enter | Removes the hint and runs the line exactly as typed. |
| Any character | Removes the hint and types the character normally. |
| Right arrow, End, `C-f`, `C-e` | Removes the hint. Nothing is inserted. |
| `C-g` | Removes the hint. |
| `ALIAS_NUDGE_ACCEPT_KEY` | Replaces the line with the suggested alias, for example `git status` becomes `gst`. This key also works when no hint is showing. |

## What the expansion follows

The plugin expands the line the way Bash does, without running anything:

- **Only words in command position are expanded:** the first word, and the first word after `;`, `&&`, `||`, `|`, `&`, `(`, `$(`, a backquote, or a new line. Words after the keywords `if`, `then`, `else`, `elif`, `do`, `while`, `until`, `time`, `!` and `{` count too, as do commands after leading assignments (`FOO=1 ll`) and redirections (`2>/dev/null ll`). In `echo ll`, `ll` is just an argument and stays as it is.
- **Quoted words are not expanded:** `'ll'`, `"ll"` and `\ll` stay as typed, just as Bash runs them without the alias. Text in quotes and comments is never mistaken for a command.
- **Nested aliases are followed** until a real command is reached. An alias isn't expanded again inside its own expansion, so `alias ls='ls -F'` stops at `ls -F`, and two aliases that refer to each other stop after one round.
- **An alias that ends in a space** makes the next word an alias candidate too, so with `alias sudo='sudo '`, typing `sudo ll` shows `=> sudo ls -l`.
- **Multi-line aliases** are shown on one line, with `; ` in place of each new line.
- The expansion stays while you add arguments. Bash only expands aliases, so functions and commands from `PATH` show no hint.

## Which aliases are suggested

- **Self-referencing aliases are skipped.** An alias such as `alias ls='ls --color=auto'`, whose name is also the first word of its own command, is never suggested. Its expansion is still shown when you type `ls`.
- **Aliases that save no typing are skipped.** If an alias name is not shorter than its command, it isn't suggested.
- **The shortest alias wins.** When several aliases expand to the same command, the plugin suggests the shortest name. Equal lengths are broken alphabetically.
- **Only an exact, complete match is suggested.** The line must match the whole command, ignoring differences in spacing, and the cursor must be at the end of the line. `git stat` and `git status -s` show nothing for `alias gst='git status'`.
- **A trailing space hides the suggestion.** If you type `git status ` with a space at the end, you're about to add arguments, so the suggestion stays out of the way.
- **Nested aliases are suggested by what they finally run.** With `alias g='git'` and `alias gl='g log --oneline'`, typing either `g log --oneline` or `git log --oneline` suggests `gl`.
- **Both hints can show together.** With `alias ls='ls --color=auto'` and `alias l1='ls -1'`, typing `ls -1` shows `=> ls --color=auto -1    -> alias: l1`.

Both hints:

- **take priority over ble.sh's history suggestion.** Once the line has a hint, it replaces the history suggestion. Lines without a hint, and hints that have reached their limit, leave history suggestions working as normal.
- **appear only after you type.** Recalling a command from history does not show one.

## How it works

ble.sh's auto-complete runs a list of *sources* (`_ble_complete_auto_source`, normally `history syntax`) when you pause after typing. The plugin adds `ble/complete/auto-complete/source:alias_nudge` to the front of that list. When the line has no hint, the source returns at once and ble.sh's usual history and syntax suggestions carry on as before.

When the line has a hint, the plugin calls `ble/complete/auto-complete/enter` to display the gap spaces and hint text as a suggestion, but sets the text to insert on acceptance to an empty string. That's why the keys that normally accept a suggestion only remove the hint. It also sets `_ble_edit_mark_active=alias_nudge`, so ble.sh draws the hint with the `alias_nudge` face (`ble/highlight/layer:region/mark:alias_nudge/get-face`).

| Hook | Purpose |
|---|---|
| `blehook/eval-after-load complete` | Registers the source after ble.sh loads its completion module, which happens lazily. |
| `ble/function#advice around ble/widget/auto_complete/self-insert` | While a suggestion is showing, ble.sh doesn't check the sources again, so this advice does the check after each typed character: when the typed text still matches a history suggestion, when it completes one exactly, and when it is typed over the plugin's own hint. |
| `ble/function#advice after ble/widget/batch-insert` and `ble/widget/append-arg` | ble.sh runs its suggestion pass only after a plain `self-insert`. Keys that arrive faster than ble.sh handles them are inserted as one batch, and digits and `-` go through `append-arg`, so a line such as `gl -3` would otherwise get no hint. These queue a check with `ble/util/idle.push` for when ble.sh is idle. |
| `blehook exec_register` | Receives each command line as it's run, and counts it if it matches the hint that was showing. |
| `blehook ATTACH` | Reads the aliases when ble.sh attaches, after the rest of `~/.bashrc` has defined them. |
| `blehook PRECMD` | Before each prompt, checks whether any alias was added, removed or redefined, and re-reads them if so. |

Expansion runs from a copy of your aliases taken at the last prompt. This is because each access to `BASH_ALIASES` makes Bash rebuild the whole array, which gets slow with many aliases. A line is expanded by a small scanner written in Bash. It follows the rules in [What the expansion follows](#what-the-expansion-follows), never evaluates the text, and limits nesting to 64 levels.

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

The unit tests run in plain Bash, without ble.sh or a terminal. They use their own temporary config file, so your settings don't affect them. They replace the few ble.sh functions the plugin calls with stubs, then check:

- reading, reloading and validating the config file, and falling back to the bundled one
- expansion of about 25 kinds of line, covering nesting, loops, `sudo`-style aliases, `&&`, pipes, `$(...)`, backquotes, process substitution, assignments, redirections, keywords, quotes, escapes and comments
- `final` and `steps`, the expansion format, multi-line aliases, and showing both hints together
- per-alias counting of expansions, nested aliases counted along with their parent, and counts starting again for aliases added or redefined mid-session
- that alias text containing `$(...)` or backquotes is shown but never run
- suggestions: alias parsing, choosing the shortest alias, ignoring spacing, skipping self-referencing aliases, the gap, full matches only, trailing spaces, custom formats
- replacing a history suggestion with a hint, updating the hint when a key is typed over it, and leaving keys that ble.sh hands back alone
- queueing an idle check after batched keys and after digits typed into the line, but not while a numeric argument is typed
- suggesting a nested alias by the command it finally runs
- counting only lines that are run while their hint is showing, with limits of 1, 2, 3 and unlimited (0)
- automatic refresh when aliases are added, removed or redefined
- the ble.sh wiring: source order, face, hooks, the self-insert advice, key bindings, and safe re-sourcing
- that the code run on each check contains no `$(...)`, backquotes, pipelines or external tools

### Live test

`test/live-test.py` runs the plugin in a real interactive Bash with ble.sh, types like a user, and reads the screen back through the [pyte](https://github.com/selectel/pyte) terminal emulator. It uses a temporary home folder, so your own dotfiles and history aren't touched. Its 28 checks cover both hints, Enter running exactly the typed line, the limits, redefinition, `steps`, history suggestions, the accept key, nested suggestions, and bursts of keys typed over a hint and on an empty line.

```bash
pip install pyte
git clone --recursive --depth 1 https://github.com/akinomyoga/ble.sh.git
make -C ble.sh
python3 test/live-test.py --blesh ble.sh/out/ble.sh
```

With `--screenshot docs/demo.svg`, it also saves a capture of the real screen. This is the latest one:

<img src="docs/demo.svg" alt="Real capture from the live test: after defining alias update='curl -fsSL https://get.example.sh | sh', typing update in ble.sh shows the grey italic hint '=> curl -fsSL https://get.example.sh | sh'">

### CI

GitHub Actions runs on every push and pull request:

- `shellcheck` on the plugin, config and tests
- the unit tests on Bash 4.2, 4.3, 4.4, 5.0, 5.1, 5.2 and 5.3
- the live test against the latest ble.sh

## License

[MIT](LICENSE)

<br>

<p align="center"><a href="https://github.com/s3koni/alias-nudge">Back to the alias-nudge overview</a></p>
