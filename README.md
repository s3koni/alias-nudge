<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/hero-dark.svg">
  <img src="assets/hero-light.svg" width="880" alt="alias-nudge: see what your aliases really run, as you type. Typing the alias update shows '=> curl -fsSL https://get.example.sh | sh'.">
</picture>

<p>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7c3aed?style=flat-square" alt="License: MIT"></a>
  <a href="https://github.com/s3koni/alias-nudge/actions/workflows/ci.yml?query=branch%3Abash"><img src="https://img.shields.io/github/actions/workflow/status/s3koni/alias-nudge/ci.yml?branch=bash&style=flat-square&label=bash%20tests" alt="Bash tests"></a>
  <img src="https://img.shields.io/badge/bash-4.2%2B-0284c7?style=flat-square" alt="Bash 4.2 or newer">
  <img src="https://img.shields.io/badge/ble.sh-0.4%2B-0284c7?style=flat-square" alt="ble.sh 0.4 or newer">
</p>

<p>
  <a href="#install"><b>Install</b></a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="#choose-your-shell"><b>Shells</b></a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="https://github.com/s3koni/alias-nudge/blob/bash/README.md#configuration"><b>Configuration</b></a>
  &nbsp;&nbsp;·&nbsp;&nbsp;
  <a href="#download-urls"><b>Download URLs</b></a>
</p>

<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/demo-dark.svg">
  <img src="assets/demo-light.svg" width="880" alt="Animated demo. Typing the alias update shows a grey hint '=> curl -fsSL https://get.example.sh | sh', revealing what it really runs. Typing gl shows '=> git log --oneline', following the nested alias g; adding -2 updates it to '=> git log --oneline -2', and Enter runs it. Typing git status in full shows '-> alias: gst'.">
</picture>

</div>

## Why alias-nudge

An alias can hide anything. It might come from a dotfile you inherited, a project's setup script, a snippet you copied, or something you wrote years ago and forgot. `update` might pipe a script from the internet into `sh`. `ls` might not run `ls` at all. You can't tell from the name, and Bash won't show you before it runs.

alias-nudge shows you, quietly, as you type. When the line contains an alias, a muted hint beside the cursor shows the line as Bash will actually run it, with nested aliases followed all the way to the real command. It also works the other way round: type a command in full that one of your aliases already covers, and it names the alias.

The hint is only ever drawn, never typed or run, and Enter runs exactly what you wrote. Once you've run an alias, its hint rests for the rest of the session. If the alias is redefined, by you or by something you sourced, you see the new expansion straight away.

```text
$ update    => curl -fsSL https://get.example.sh | sh
$ gl -2    => git log --oneline -2
$ git status    -> alias: gst
```

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/features-dark.svg">
  <img src="assets/features-light.svg" width="880" alt="Shows what really runs: aliases are expanded as you type, nested ones followed to the real command. Purely visual: the hint is drawn, never typed or run; Enter runs exactly the line you wrote. Retires itself: run an alias and its hint rests for the session; redefine it, and you see the new one. Stays out of your way: final command or every step, position, text and colour; no subshells while you type.">
</picture>

## Choose your shell

Each shell's version lives on its own branch. Select a card to open that branch.

<p align="center">
  <a href="https://github.com/s3koni/alias-nudge/tree/bash"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/shell-bash-dark.svg"><img src="assets/shell-bash-light.svg" width="272" alt="Bash with ble.sh: available"></picture></a>
  <a href="https://github.com/s3koni/alias-nudge/tree/zsh"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/shell-zsh-dark.svg"><img src="assets/shell-zsh-light.svg" width="272" alt="Zsh: coming soon"></picture></a>
  <a href="https://github.com/s3koni/alias-nudge/tree/fish"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/shell-fish-dark.svg"><img src="assets/shell-fish-light.svg" width="272" alt="Fish: coming soon"></picture></a>
</p>

## Install

### Bash

Requires Bash 4.2 or newer (check with `echo $BASH_VERSION`; on macOS, `brew install bash`) and [ble.sh](https://github.com/akinomyoga/ble.sh) 0.4 or newer.

**1. Install ble.sh**

Skip this step if `echo $BLE_VERSION` in a new terminal already prints a version.

```bash
curl -fsSL https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly.tar.xz | tar xJf -
bash ble-nightly/ble.sh --install ~/.local/share
rm -rf ble-nightly
echo 'source -- ~/.local/share/blesh/ble.sh' >> ~/.bashrc
```

This is ble.sh's own quick install, and needs only `curl`, `tar` and `xz`. To build it from source or use a package manager, see [ble.sh's instructions](https://github.com/akinomyoga/ble.sh#quick-instructions).

**2. Download the plugin and its config file**

```bash
mkdir -p ~/.local/share/alias-nudge ~/.config/alias-nudge
curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.bash \
  -o ~/.local/share/alias-nudge/alias-nudge.bash
[ -f ~/.config/alias-nudge/alias-nudge.conf ] ||
  curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.conf \
    -o ~/.config/alias-nudge/alias-nudge.conf
```

**3. Load it from `~/.blerc`**

```bash
echo 'source ~/.local/share/alias-nudge/alias-nudge.bash' >> ~/.blerc
```

Open a new terminal, type one of your aliases, and pause. To update, run step 2 again: it replaces the plugin and keeps your config.

To install with git, load from `~/.bashrc`, or change the settings, see the [Bash documentation](https://github.com/s3koni/alias-nudge/blob/bash/README.md#installation).

<details>
<summary><b>Zsh</b> &nbsp;<sub>coming soon</sub></summary>
<br>

Not available yet. When it's released, it will download from the `zsh` branch:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/zsh/<file>
```

</details>

<details>
<summary><b>Fish</b> &nbsp;<sub>coming soon</sub></summary>
<br>

Not available yet. When it's released, it will download from the `fish` branch:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/fish/<file>
```

</details>

## Download URLs

Every file downloads from the same address. The branch name selects the shell:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/<branch>/<file>
```

| Shell | Branch | Files | Status |
|---|---|---|---|
| Bash | [`bash`](https://github.com/s3koni/alias-nudge/tree/bash) | `alias-nudge.bash`, `alias-nudge.conf` | Available |
| Zsh | [`zsh`](https://github.com/s3koni/alias-nudge/tree/zsh) | | Coming soon |
| Fish | [`fish`](https://github.com/s3koni/alias-nudge/tree/fish) | | Coming soon |

To pin a release, put its tag where the branch name goes. Tags are named per shell, for example `bash-v0.2.1`:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/bash-v0.2.1/alias-nudge.bash
https://raw.githubusercontent.com/s3koni/alias-nudge/bash-v0.2.1/alias-nudge.conf
```

## How the repository is organised

- **`main`** holds this page and its artwork. It contains no plugin code.
- **`bash`, `zsh`, `fish`** each hold one shell's version, with that shell's files at the root of the branch so plugin managers can install from it. Each has its own README, tests and changelog.
- The shell versions share the idea and the setting names (`ALIAS_NUDGE_*`), not code.

To report a bug, open an issue and say which shell you use. Pull requests should target that shell's branch. The artwork on this page is generated by [`assets/build.py`](assets/build.py).

## License

[MIT](LICENSE)
