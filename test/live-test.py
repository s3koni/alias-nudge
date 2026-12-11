#!/usr/bin/env python3
"""End-to-end test of alias-nudge inside a real, interactive Bash + ble.sh.

Runs bash in a pseudo-terminal with a throwaway HOME, types like a user, and
reads the screen back through the pyte terminal emulator.

usage:
    pip install pyte
    python3 test/live-test.py --blesh /path/to/ble.sh/out/ble.sh
    python3 test/live-test.py --blesh ... --screenshot docs/demo.svg

--blesh may also be given as the BLESH environment variable.  It must point
at a built ble.sh (`make` in a ble.sh checkout produces out/ble.sh).
"""
import argparse
import fcntl
import html
import os
import pty
import select
import shutil
import struct
import sys
import tempfile
import termios
import time

import pyte

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLUGIN = os.path.join(ROOT, "alias-nudge.bash")
COLS, ROWS = 100, 30

CONFIG = """\
ALIAS_NUDGE_ENABLED=1
ALIAS_NUDGE_MAX_PER_SESSION=1
ALIAS_NUDGE_GAP=4
ALIAS_NUDGE_FORMAT='-> alias: %s'
ALIAS_NUDGE_FACE='fg=242,italic'
ALIAS_NUDGE_ACCEPT_KEY='M-a'
ALIAS_NUDGE_EXPAND=1
ALIAS_NUDGE_EXPAND_SHOW=final
ALIAS_NUDGE_EXPAND_FORMAT='=> %s'
ALIAS_NUDGE_EXPAND_MAX_PER_SESSION=1
"""

RC = """\
PS1='$ '
HISTFILE={home}/.bash_history
source {blesh!r} --attach=none --norc
alias hw='echo hello world'
alias dy='date +%Y'
alias ls='ls --color=auto'
alias gst='git status'
alias l1='ls -1'
alias e='echo'
alias hi='e hi there'
export ALIAS_NUDGE_CONFIG={conf!r}
source {plugin!r}
ble-attach
"""


class Term:
    def __init__(self, blesh, workdir):
        home = os.path.join(workdir, "home")
        os.makedirs(home)
        conf = os.path.join(workdir, "test.conf")
        rc = os.path.join(workdir, "rc.bash")
        with open(conf, "w") as f:
            f.write(CONFIG)
        with open(rc, "w") as f:
            f.write(RC.format(home=home, blesh=blesh, conf=conf, plugin=PLUGIN))

        self.screen = pyte.Screen(COLS, ROWS)
        self.stream = pyte.ByteStream(self.screen)
        pid, self.fd = pty.fork()
        if pid == 0:
            env = {
                "HOME": home, "USER": os.environ.get("USER", "user"),
                "TERM": "xterm-256color", "PATH": os.environ["PATH"],
                "LANG": "C.UTF-8", "XDG_CACHE_HOME": home + "/.cache",
                "XDG_STATE_HOME": home + "/.local/state",
                "XDG_CONFIG_HOME": home + "/.config",
            }
            os.chdir(home)
            os.execve("/bin/bash", ["bash", "--rcfile", rc, "-i"], env)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
        # answer terminal queries (device attributes etc.) like a real terminal
        self.screen.write_process_input = lambda data: os.write(self.fd, data.encode())

        # first start compiles ble.sh's cache; wait for the prompt
        deadline = time.time() + 120
        while time.time() < deadline:
            self.pump(0.5)
            if self.line() == "$":
                break
        else:
            raise SystemExit("timed out waiting for the prompt:\n" + "\n".join(self.screen.display))
        self.pump(1.0)

    def pump(self, seconds):
        end = time.time() + seconds
        while True:
            left = end - time.time()
            if left <= 0:
                return
            r, _, _ = select.select([self.fd], [], [], left)
            if not r:
                continue
            try:
                data = os.read(self.fd, 65536)
            except OSError:
                return
            if not data:
                return
            self.stream.feed(data)

    def type(self, text, settle=0.8):
        for ch in text:
            os.write(self.fd, ch.encode())
            self.pump(0.04)
        self.pump(settle)

    def key(self, raw, settle=0.6):
        os.write(self.fd, raw)
        self.pump(settle)

    def clear(self):
        self.key(b"\x15", 0.3)   # C-u: kill line
        self.key(b"\x0c", 0.5)   # C-l: clear screen

    def line(self, y=None):
        return self.screen.display[self.screen.cursor.y if y is None else y].rstrip()

    def hint_style(self):
        """(fg, italics) of the first non-blank cell after the cursor."""
        row = self.screen.buffer[self.screen.cursor.y]
        for x in range(self.screen.cursor.x, COLS):
            if row[x].data != " ":
                return row[x].fg, row[x].italics
        return None

    def close(self):
        try:
            self.key(b"\x15exit\r", 0.5)
        except OSError:
            pass


# ----------------------------------------------------------------------------

results = []


def check(label, ok, detail=""):
    results.append(ok)
    print(f"  {'ok  ' if ok else 'FAIL'}  {label}")
    if not ok and detail:
        print(f"        {detail}")


def expect_line(t, label, want):
    got = t.line()
    check(label, got == want, f"screen {got!r}, wanted {want!r}")


def run_checks(t):
    t.type("echo hello world")
    expect_line(t, "hint appears 4 spaces after the command", "$ echo hello world    -> alias: hw")
    check("hint is grey (242) and italic", t.hint_style() == ("6c6c6c", True), f"style {t.hint_style()}")
    check("cursor stays at the end of the typed command", t.screen.cursor.x == len("$ echo hello world"))

    t.type(" ")
    expect_line(t, "typing a space removes the hint", "$ echo hello world")
    t.clear()

    t.type("echo hello world")
    t.key(b"\r", 0.8)
    check("Enter runs exactly the typed command",
          t.line(t.screen.cursor.y - 1) == "hello world",
          f"output line {t.line(t.screen.cursor.y - 1)!r}")
    t.type("echo hello world")
    expect_line(t, "after running it once (limit 1) the hint is retired", "$ echo hello world")
    t.clear()

    t.type("date +%Y -u")
    t.key(b"\r", 0.8)
    t.clear()
    t.type("date +%Y")
    expect_line(t, "alias hint wins over history suggestion 'date +%Y -u'", "$ date +%Y    -> alias: dy")
    t.key(b"\x1b[C")
    expect_line(t, "Right arrow removes the hint, inserts nothing", "$ date +%Y")
    t.clear()

    t.type("date +%Y")
    t.key(b"\x1ba")
    expect_line(t, "M-a replaces the line with the alias", "$ dy")
    t.key(b"\r", 0.8)
    t.type("date +%Y")
    # ble.sh's own history suggestion ("date +%Y -u") may show instead: fine.
    check("running the accepted alias retires the hint",
          "-> alias" not in t.line() and t.line().startswith("$ date +%Y"),
          f"screen {t.line()!r}")
    t.clear()

    t.type("ls")
    expect_line(t, "self-referencing alias 'ls': expansion only", "$ ls    => ls --color=auto")
    t.clear()
    t.type("ls -1")
    expect_line(t, "both hints: expansion, then the alias for it",
                "$ ls -1    => ls --color=auto -1    -> alias: l1")
    t.clear()

    t.type("alias up='uptime'")
    t.key(b"\r", 0.8)
    t.clear()
    t.type("uptime")
    expect_line(t, "alias defined mid-session is picked up", "$ uptime    -> alias: up")
    t.clear()

    # --- expansion hint ---
    t.type("hi")
    expect_line(t, "nested alias shows the final command", "$ hi    => echo hi there")
    check("expansion is grey (242) and italic", t.hint_style() == ("6c6c6c", True), f"style {t.hint_style()}")
    check("cursor stays after the alias", t.screen.cursor.x == len("$ hi"))
    t.type(" you")
    expect_line(t, "arguments follow the expansion", "$ hi you    => echo hi there you")
    t.key(b"\r", 0.8)
    check("Enter runs exactly the typed line",
          t.line(t.screen.cursor.y - 1) == "hi there you",
          f"output line {t.line(t.screen.cursor.y - 1)!r}")
    t.type("hi")
    check("after one run (limit 1) the expansion is retired",
          "=>" not in t.line() and t.line().startswith("$ hi"), f"screen {t.line()!r}")
    t.clear()
    t.type("e x")
    expect_line(t, "the nested alias it used is retired too", "$ e x")
    t.clear()

    t.type("alias hi='e bye'")
    t.key(b"\r", 0.8)
    t.clear()
    t.type("hi")
    expect_line(t, "redefined alias shows again (over history 'hi you')", "$ hi    => echo bye")
    t.clear()
    t.type("ALIAS_NUDGE_EXPAND_SHOW=steps")
    t.key(b"\r", 0.8)
    t.clear()
    t.type("hi")
    expect_line(t, "EXPAND_SHOW=steps shows every level", "$ hi    => e bye => echo bye")
    t.clear()
    t.type("ALIAS_NUDGE_EXPAND_SHOW=final")
    t.key(b"\r", 0.8)
    t.clear()
    t.type("cd /tmp && hi")
    expect_line(t, "alias after && is expanded", "$ cd /tmp && hi    => cd /tmp && echo bye")
    t.type(" ")
    expect_line(t, "expansion stays while arguments are typed", "$ cd /tmp && hi     => cd /tmp && echo bye")
    t.clear()

    # Keys arriving together over the hint: ble.sh batches them; none may be
    # lost or repeated, and Enter must still run exactly what was typed.
    t.type("hi")
    t.key(b" one two three", 1.0)
    expect_line(t, "a fast burst of keys over the hint: intact, hint follows",
                "$ hi one two three    => echo bye one two three")
    t.key(b"\r", 0.8)
    check("  ...and Enter runs it", t.line(t.screen.cursor.y - 1) == "bye one two three",
          f"output line {t.line(t.screen.cursor.y - 1)!r}")
    t.clear()

    # Keys arriving together on an empty line are inserted as one batch, and
    # ble.sh skips its idle suggestion pass after that.
    # (hi was retired by running it above; l1 has not been run yet)
    t.key(b"cd /tmp && l1", 1.2)
    expect_line(t, "a burst on an empty line still gets its hint",
                "$ cd /tmp && l1    => cd /tmp && ls --color=auto -1")
    t.clear()
    t.type("alias g='git' glo='g log --oneline'")
    t.key(b"\r", 0.8)
    t.clear()
    t.type("git log --oneline")
    expect_line(t, "full command suggests the nested alias", "$ git log --oneline    -> alias: glo")
    t.clear()


# ----------------------------------------------------------------------------
# Screenshot: render pyte's screen to a small SVG

NAMED = {
    "black": "#3b3b3b", "red": "#e06c75", "green": "#98c379", "brown": "#e5c07b",
    "yellow": "#e5c07b", "blue": "#61afef", "magenta": "#c678dd", "cyan": "#56b6c2",
    "white": "#dcdfe4", "brightblack": "#5c6370", "brightred": "#e06c75",
    "brightgreen": "#98c379", "brightbrown": "#e5c07b", "brightyellow": "#e5c07b",
    "brightblue": "#61afef", "brightmagenta": "#c678dd", "brightcyan": "#56b6c2",
    "brightwhite": "#ffffff", "default": "#dcdfe4",
}


def color(fg):
    if fg in NAMED:
        return NAMED[fg]
    if len(fg) == 6 and all(c in "0123456789abcdef" for c in fg.lower()):
        return "#" + fg
    return NAMED["default"]


def write_svg(t, path, rows):
    cw, lh, pad, bar = 8.4, 20, 16, 28
    width = int(max(len(t.line(y)) for y in rows) * cw + 2 * pad + 40)
    height = len(rows) * lh + 2 * pad + bar
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        f'<rect width="{width}" height="{height}" rx="8" fill="#1e2127"/>',
        '<circle cx="18" cy="14" r="5" fill="#ff5f56"/><circle cx="36" cy="14" r="5" fill="#ffbd2e"/>'
        '<circle cx="54" cy="14" r="5" fill="#27c93f"/>',
        '<g font-family="ui-monospace,SFMono-Regular,Menlo,Consolas,monospace" font-size="14" xml:space="preserve">',
    ]
    for i, y in enumerate(rows):
        row = t.screen.buffer[y]
        ypos = bar + pad + i * lh + 14
        spans, cur, text = [], None, ""
        for x in range(len(t.line(y))):
            c = row[x]
            style = (color(c.fg), c.italics, c.bold)
            if style != cur and text:
                spans.append((cur, text))
                text = ""
            cur = style
            text += c.data
        if text:
            spans.append((cur, text))
        parts = []
        for (fg, italic, bold), s in spans:
            attrs = f'fill="{fg}"'
            if italic:
                attrs += ' font-style="italic"'
            if bold:
                attrs += ' font-weight="bold"'
            parts.append(f"<tspan {attrs}>{html.escape(s)}</tspan>")
        tsp = "".join(parts)
        out.append(f'<text x="{pad}" y="{ypos}">{tsp}</text>')
    out.append("</g></svg>")
    with open(path, "w") as f:
        f.write("\n".join(out) + "\n")


def screenshot(t, path):
    t.clear()
    t.type("alias update='curl -fsSL https://get.example.sh | sh'")
    t.key(b"\r", 0.8)
    t.type("update", settle=1.0)
    rows = [y for y in range(ROWS) if t.line(y)]
    write_svg(t, path, rows)
    print(f"  wrote {path}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--blesh", default=os.environ.get("BLESH"), help="path to a built ble.sh")
    ap.add_argument("--screenshot", metavar="SVG", help="also write a screenshot of the hint")
    args = ap.parse_args()
    if not args.blesh or not os.path.isfile(args.blesh):
        ap.error("--blesh (or $BLESH) must point at a built ble.sh, e.g. ble.sh/out/ble.sh")

    workdir = tempfile.mkdtemp(prefix="alias-nudge-live-")
    try:
        if args.screenshot:
            t = Term(os.path.abspath(args.blesh), os.path.join(workdir, "shot"))
            try:
                screenshot(t, args.screenshot)
            finally:
                t.close()
        t = Term(os.path.abspath(args.blesh), os.path.join(workdir, "test"))
        try:
            run_checks(t)
        finally:
            t.close()
    finally:
        shutil.rmtree(workdir, ignore_errors=True)

    print(f"\n{sum(results)} passed, {len(results) - sum(results)} failed")
    return 0 if all(results) else 1


if __name__ == "__main__":
    sys.exit(main())
