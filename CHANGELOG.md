# Changelog

## 0.2.0 (2026-12-11)

- **New: expansion hint.** When the line contains an alias, a muted hint shows what Bash will actually run, for example `$ gl -3    => git log --oneline -3`. It is meant to catch aliases that hide something you didn't expect.
  - Nested aliases are followed to the real command. `ALIAS_NUDGE_EXPAND_SHOW=steps` shows every step instead of only the final command.
  - Aliases are expanded where Bash expands them: after `;`, `&&`, `||` and `|`, inside `$(...)`, after keywords, assignments and redirections, and after aliases ending in a space such as `sudo`. Quoted words, comments and arguments are left alone.
  - Counted per alias for each session (`ALIAS_NUDGE_EXPAND_MAX_PER_SESSION`). An alias that is added or redefined mid-session is shown again from the start.
  - New settings: `ALIAS_NUDGE_EXPAND`, `ALIAS_NUDGE_EXPAND_SHOW`, `ALIAS_NUDGE_EXPAND_FORMAT` and `ALIAS_NUDGE_EXPAND_MAX_PER_SESSION`.
- New `ALIAS_NUDGE_SUGGEST` setting turns the existing alias suggestion on or off.
- Both hints can show together, expansion first.
- Automatic refresh now also notices redefined aliases, not only added or removed ones. A suggestion whose alias changed is shown again.
- Hints update while you type over them.
- Aliases are read with two expansions of `BASH_ALIASES` per prompt instead of one per alias. Bash rebuilds that array on every access.
- `alias_nudge_status` lists expansion counts and marks redefined aliases.

## 0.1.0 (2026-12-11)

First release, for Bash and ble.sh.

- Shows a muted hint after the cursor when the typed line is exactly what one of your aliases expands to.
- Counts a hint only when you run the command while it's showing. The number of runs before a hint stops appearing is configurable per session.
- Configurable gap between the command and the hint, plus format, colour and an optional key that replaces the line with its alias.
- Settings live in a config file (`alias-nudge.conf`), which can be reloaded in a running shell.
- Takes priority over ble.sh's history suggestion when the line exactly matches an alias.
- Skips self-referencing aliases such as `alias ls='ls --color=auto'`.
- Tested on Bash 4.2 to 5.3, plus an end-to-end test in a real ble.sh session.
