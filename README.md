<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/hero-dark.svg">
  <img src="assets/hero-light.svg" width="880" alt="alias-nudge: quiet reminders for the aliases you already have">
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
  <img src="assets/demo-light.svg" width="880" alt="Animated demo: typing git status shows a grey hint '-> alias: gst'. Pressing Enter runs git status as typed. Typing it again shows no hint.">
</picture>

</div>

## Why alias-nudge

You set up aliases to save keystrokes, then muscle memory keeps typing the long version. alias-nudge notices when the line you've typed is exactly what one of your aliases expands to, and shows the alias quietly beside it. It never changes what you typed, and once you've run the command, it stops reminding you about it for the rest of the session.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/features-dark.svg">
  <img src="assets/features-light.svg" width="880" alt="Purely visual: the hint is drawn, never typed. Retires itself: after you run the command, the hint stays quiet for the session. Stays out of your way: configurable position, text and colour. No cost per keystroke: aliases are indexed once.">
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

Requires Bash 4.2 or newer and [ble.sh](https://github.com/akinomyoga/ble.sh) 0.4 or newer.

**1. Download the plugin and its config file**

```bash
mkdir -p ~/.local/share/alias-nudge ~/.config/alias-nudge
curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.bash \
  -o ~/.local/share/alias-nudge/alias-nudge.bash
[ -f ~/.config/alias-nudge/alias-nudge.conf ] ||
  curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.conf \
    -o ~/.config/alias-nudge/alias-nudge.conf
```

**2. Load it from `~/.blerc`**

```bash
source ~/.local/share/alias-nudge/alias-nudge.bash
```

Open a new terminal, type a command you have an alias for, and pause. To update, run step 1 again: it replaces the plugin and keeps your config.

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

To pin a release, put its tag where the branch name goes. Tags are named per shell, for example `bash-v0.1.0`:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/bash-v0.1.0/alias-nudge.bash
```

## How the repository is organised

- **`main`** holds this page and its artwork. It contains no plugin code.
- **`bash`, `zsh`, `fish`** each hold one shell's version, with that shell's files at the root of the branch so plugin managers can install from it. Each has its own README, tests and changelog.
- The shell versions share the idea and the setting names (`ALIAS_NUDGE_*`), not code.

To report a bug, open an issue and say which shell you use. Pull requests should target that shell's branch. The artwork on this page is generated by [`assets/build.py`](assets/build.py).

## License

[MIT](LICENSE)
