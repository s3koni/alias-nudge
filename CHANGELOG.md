# Changelog

## 0.1.0 (2026-12-11)

First release, for Bash and ble.sh.

- Shows a muted hint after the cursor when the typed line is exactly what one of your aliases expands to.
- Counts a hint only when you run the command while it's showing. The number of runs before a hint stops appearing is configurable per session.
- Configurable gap between the command and the hint, plus format, colour and an optional key that replaces the line with its alias.
- Settings live in a config file (`alias-nudge.conf`), which can be reloaded in a running shell.
- Takes priority over ble.sh's history suggestion when the line exactly matches an alias.
- Skips self-referencing aliases such as `alias ls='ls --color=auto'`.
- Tested on Bash 4.2 to 5.3, plus an end-to-end test in a real ble.sh session.
