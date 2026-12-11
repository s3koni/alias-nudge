# alias-nudge

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

alias-nudge reminds you about aliases you already have. When the line you've typed is exactly what one of your aliases expands to, a muted hint appears to the right of the command:

![Typing "git status" shows a grey italic hint "-> alias: gst" after the command](docs/demo.svg)

- **The hint is only visual.** Enter runs exactly what you typed. Hint text never ends up in your command.
- **It stops once you've acted on it.** After you've run the command a set number of times while its hint is showing, that hint doesn't appear again for the rest of the session.
- **It's configurable.** You choose how far right the hint sits, its text, its colour, and how many times it appears.

## Choose your shell

Each shell has its own version on its own branch. This `main` branch only holds this overview.

| Shell | Branch | Status | Documentation |
|---|---|---|---|
| Bash (with [ble.sh](https://github.com/akinomyoga/ble.sh)) | [`bash`](https://github.com/s3koni/alias-nudge/tree/bash) | Available | [Bash README](https://github.com/s3koni/alias-nudge/blob/bash/README.md) |
| Zsh | [`zsh`](https://github.com/s3koni/alias-nudge/tree/zsh) | Planned | |
| Fish | [`fish`](https://github.com/s3koni/alias-nudge/tree/fish) | Planned | |

## Download

Every download URL has the same form. The branch name selects the shell:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/<branch>/<file>
```

### Bash

Requires Bash 4.2 or newer and ble.sh 0.4 or newer.

1. Download the plugin and the config file:

   ```bash
   mkdir -p ~/.local/share/alias-nudge ~/.config/alias-nudge
   curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.bash \
     -o ~/.local/share/alias-nudge/alias-nudge.bash
   [ -f ~/.config/alias-nudge/alias-nudge.conf ] ||
     curl -fsSL https://raw.githubusercontent.com/s3koni/alias-nudge/bash/alias-nudge.conf \
       -o ~/.config/alias-nudge/alias-nudge.conf
   ```

   Running these commands again updates the plugin and keeps your config.

2. Load the plugin by adding this line to `~/.blerc`:

   ```bash
   source ~/.local/share/alias-nudge/alias-nudge.bash
   ```

To install with git instead, or to load the plugin from `~/.bashrc`, see the [Bash README](https://github.com/s3koni/alias-nudge/blob/bash/README.md#installation). The Bash README also covers all the settings.

### Zsh

Not available yet. When it's released, its download URLs will use the `zsh` branch: `https://raw.githubusercontent.com/s3koni/alias-nudge/zsh/...`

### Fish

Not available yet. When it's released, its download URLs will use the `fish` branch: `https://raw.githubusercontent.com/s3koni/alias-nudge/fish/...`

## How the repository is organised

- **`main`** holds this overview and the download commands for every shell.
- **`bash`, `zsh`, `fish`** each hold one shell's version, with that shell's files at the root of the branch so plugin managers can install from it. Each branch has its own README, tests and changelog. The branches don't share code, only the idea and the setting names (`ALIAS_NUDGE_*`).
- **Releases** are tagged per shell, for example `bash-v0.1.0`. To pin a version, use the tag in place of the branch name in a download URL.

To report a bug, open an issue and say which shell you use. Pull requests should target that shell's branch.

## License

[MIT](LICENSE)
