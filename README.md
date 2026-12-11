# alias-nudge for Zsh

This branch will hold the Zsh version of alias-nudge. **It isn't written yet.**

alias-nudge reminds you about aliases you already have: when the line you've typed is exactly what one of your aliases expands to, a muted hint appears to the right of the command.

- For an overview and the versions for other shells, see the [`main` branch](https://github.com/s3koni/alias-nudge).
- The Bash version (for [ble.sh](https://github.com/akinomyoga/ble.sh)) is available on the [`bash` branch](https://github.com/s3koni/alias-nudge/tree/bash).

## Download

When this version is released, its files will download from this branch:

```text
https://raw.githubusercontent.com/s3koni/alias-nudge/zsh/<file>
```

## Plan

- Same behaviour and setting names (`ALIAS_NUDGE_*`) as the Bash version, where Zsh allows.
- Files at the root of this branch, so Zsh plugin managers can install from it.
- Releases tagged `zsh-v<version>`, for example `zsh-v0.1.0`.

## License

[MIT](LICENSE)
