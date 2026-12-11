#!/usr/bin/env python3
"""Generate the README artwork in assets/, in dark and light variants.

    python3 assets/build.py

Writes assets/<name>-dark.svg and assets/<name>-light.svg.  The animations are
plain CSS inside each SVG, which GitHub keeps when it shows an SVG as an image.

For previews, --freeze SECONDS writes copies with every animation paused at
that moment into --out (used to check frames of the demo by eye):

    python3 assets/build.py --freeze 3.0 --out /tmp/frames
"""
import argparse
import html
import os

HERE = os.path.dirname(os.path.abspath(__file__))

SANS = ("-apple-system, BlinkMacSystemFont, 'Segoe UI', 'Noto Sans', Helvetica, "
        "Arial, sans-serif")
MONO = ("ui-monospace, SFMono-Regular, 'SF Mono', Menlo, Consolas, "
        "'Liberation Mono', 'DejaVu Sans Mono', monospace")

THEMES = {
    "dark": dict(
        bg="#0d1117", card="#161b22", border="#30363d", text="#e6edf3",
        text2="#9da7b3", text3="#6e7681", a1="#7dd3fc", a2="#a78bfa",
        ok="#3fb950", okbg="#3fb950", okbg_op=0.14, dot="#ffffff", dot_op=0.05,
        glow_op=0.22, pill="#0b0f14",
    ),
    "light": dict(
        bg="#ffffff", card="#f6f8fa", border="#d0d7de", text="#1f2328",
        text2="#59636e", text3="#818b98", a1="#0284c7", a2="#7c3aed",
        ok="#1a7f37", okbg="#1a7f37", okbg_op=0.10, dot="#000000", dot_op=0.06,
        glow_op=0.14, pill="#0d1117",
    ),
}

# The terminal is dark in both themes, like most people's terminals.
TERM = dict(bg="#0b0f14", bar="#12171e", border="#2a313b", text="#e6edf3",
            out="#c9d1d9", prompt="#7dd3fc", cmd="#7ee787", hint="#7d8590",
            caret="#c9d1d9", key="#161b22", keytext="#9da7b3", hash="#d29922")

CW = 9.03       # monospace cell width at 15px; every glyph is placed on this grid
FS = 15         # terminal font size


def esc(s):
    return html.escape(s, quote=True)


def mono_x(x0, text, cw=CW):
    """Per-glyph x positions so text sits on a fixed grid in any font."""
    return " ".join(f"{x0 + i * cw:.2f}" for i in range(len(text)))


def svg_open(w, h, title, style):
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
        f'viewBox="0 0 {w} {h}" role="img" aria-label="{esc(title)}">',
        f"<title>{esc(title)}</title>",
        "<style>",
        f".sans{{font-family:{SANS}}} .mono{{font-family:{MONO}}}",
        style,
        "</style>",
    ]


class Timeline:
    """Collects @keyframes for one shared animation cycle of T seconds."""

    def __init__(self, period):
        self.T = period
        self.css = []
        self.n = 0

    def add(self, stops, timing="linear"):
        """stops: [(seconds, 'css; props'), ...] -> class name to apply."""
        self.n += 1
        name = f"k{self.n}"
        if stops[0][0] != 0:
            stops = [(0, stops[0][1])] + stops
        if stops[-1][0] != self.T:
            stops = stops + [(self.T, stops[-1][1])]
        frames = " ".join(f"{t / self.T * 100:.3f}%{{{p}}}" for t, p in stops)
        self.css.append(f"@keyframes {name}{{{frames}}}")
        self.css.append(f".{name}{{animation:{name} {self.T}s {timing} infinite}}")
        return name


# ----------------------------------------------------------------------------
# Hero banner


def hero(t):
    w, h = 880, 280
    cx = w / 2
    style = f"""
@keyframes drift1{{0%{{transform:translate(0,0)}}100%{{transform:translate(70px,26px)}}}}
@keyframes drift2{{0%{{transform:translate(0,0)}}100%{{transform:translate(-80px,-20px)}}}}
@keyframes blink{{0%,49%{{opacity:1}}50%,100%{{opacity:0}}}}
@keyframes hint{{0%,16%{{opacity:0;transform:translateX(-6px)}}26%,78%{{opacity:1;transform:translateX(0)}}88%,100%{{opacity:0;transform:translateX(0)}}}}
@keyframes sweep{{0%{{transform:translateX(-60px);opacity:0}}15%{{opacity:1}}85%{{opacity:1}}100%{{transform:translateX(60px);opacity:0}}}}
.g1{{animation:drift1 14s ease-in-out infinite alternate}}
.g2{{animation:drift2 18s ease-in-out infinite alternate}}
.caret{{animation:blink 1.1s infinite}}
.hint{{animation:hint 7s ease-in-out infinite}}
.sweep{{animation:sweep 4.5s ease-in-out infinite}}
"""
    o = svg_open(w, h, "alias-nudge: see what your aliases really run, as you type", style)
    o += [
        "<defs>",
        f'<linearGradient id="word" x1="0" x2="1" y1="0" y2="0"><stop offset="0" stop-color="{t["a1"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}"/></linearGradient>',
        f'<radialGradient id="glowA"><stop offset="0" stop-color="{t["a1"]}" stop-opacity="{t["glow_op"]}"/>'
        f'<stop offset="1" stop-color="{t["a1"]}" stop-opacity="0"/></radialGradient>',
        f'<radialGradient id="glowB"><stop offset="0" stop-color="{t["a2"]}" stop-opacity="{t["glow_op"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}" stop-opacity="0"/></radialGradient>',
        '<pattern id="dots" width="22" height="22" patternUnits="userSpaceOnUse">'
        f'<circle cx="2" cy="2" r="1" fill="{t["dot"]}" fill-opacity="{t["dot_op"]}"/></pattern>',
        f'<clipPath id="card"><rect width="{w}" height="{h}" rx="16"/></clipPath>',
        f'<linearGradient id="bar" x1="0" x2="1"><stop offset="0" stop-color="{t["a1"]}" stop-opacity="0"/>'
        f'<stop offset=".5" stop-color="{t["a1"]}"/><stop offset="1" stop-color="{t["a2"]}" stop-opacity="0"/></linearGradient>',
        "</defs>",
        '<g clip-path="url(#card)">',
        f'<rect width="{w}" height="{h}" fill="{t["bg"]}"/>',
        f'<rect width="{w}" height="{h}" fill="url(#dots)"/>',
        '<ellipse class="g1" cx="220" cy="70" rx="300" ry="190" fill="url(#glowA)"/>',
        '<ellipse class="g2" cx="690" cy="250" rx="320" ry="200" fill="url(#glowB)"/>',
        "</g>",
        f'<rect x=".5" y=".5" width="{w - 1}" height="{h - 1}" rx="16" fill="none" stroke="{t["border"]}"/>',
        f'<text class="sans" x="{cx}" y="102" text-anchor="middle" font-size="64" font-weight="700" '
        f'letter-spacing="-1.5" fill="url(#word)">alias-nudge</text>',
        f'<text class="sans" x="{cx}" y="142" text-anchor="middle" font-size="18" fill="{t["text2"]}">'
        "See what your aliases really run, as you type.</text>",
    ]
    # thin accent bar with a light sweeping across it
    o += [
        f'<rect x="{cx - 70}" y="158" width="140" height="1.5" rx=".75" fill="{t["border"]}"/>',
        f'<rect class="sweep" x="{cx - 30}" y="157.5" width="60" height="2.5" rx="1.25" fill="url(#bar)"/>',
    ]
    # product glimpse: a terminal pill with the hint fading in and out
    typed, gap, hint_text = "update", 4, "=> curl -fsSL https://get.example.sh | sh"
    pre = "$ "
    cells = len(pre) + len(typed) + gap + len(hint_text)
    cw, fs = 8.4, 14
    pw = cells * cw + 44
    px = cx - pw / 2
    x0 = px + 22
    o += [
        f'<rect x="{px}" y="184" width="{pw}" height="40" rx="10" fill="{t["pill"]}" stroke="{TERM["border"]}"/>',
        f'<text class="mono" y="209" font-size="{fs}" xml:space="preserve">'
        f'<tspan x="{mono_x(x0, pre, cw)}" fill="{TERM["prompt"]}">{esc(pre)}</tspan>'
        f'<tspan x="{mono_x(x0 + len(pre) * cw, typed, cw)}" fill="{TERM["cmd"]}">{esc(typed)}</tspan></text>',
    ]
    caret_x = x0 + (len(pre) + len(typed)) * cw
    o.append(f'<rect class="caret" x="{caret_x + 1:.2f}" y="197" width="1.8" height="17" fill="{TERM["caret"]}"/>')
    hx = x0 + (len(pre) + len(typed) + gap) * cw
    o.append(f'<text class="mono hint" y="209" font-size="{fs}" font-style="italic" fill="{TERM["hint"]}">'
             f'<tspan x="{mono_x(hx, hint_text, cw)}">{esc(hint_text)}</tspan></text>')
    o.append("</svg>")
    return "\n".join(o)


# ----------------------------------------------------------------------------
# Animated terminal demo


def demo(t):
    w, h = 880, 368
    T = 17.0
    HOLD, GONE = 16.3, 16.7          # everything fades out between these
    tl = Timeline(T)

    win_x, win_y, win_w, win_h = 40, 32, 800, 216
    bar_h = 36
    x0 = win_x + 26
    line_y = [win_y + bar_h + 38 + i * 28 for i in range(4)]
    prompt = "~/project $ "
    P = len(prompt)
    gap = 4
    step = 0.11

    def times(start, text):
        return [start + i * step for i in range(len(text))]

    # Scene 1: an alias that hides a piped install script.  Cleared with C-u.
    s1_text, s1_at, s1_hint_at, s1_clear = "update", 0.6, 1.9, 4.6
    s1_hint = "=> curl -fsSL https://get.example.sh | sh"
    # Scene 2: a nested alias, followed live as arguments are typed, then run.
    s2_a, s2_a_at, s2_b, s2_b_at = "gl", 5.3, " -2", 7.3
    s2_hint_a, s2_hint_b = "=> git log --oneline", "=> git log --oneline -2"
    s2_hint_a_at, s2_hint_b_at, t_enter = 5.9, 7.9, 9.6
    t_out = t_enter + 0.15
    # Output of `git log --oneline -2` in a made-up project.
    out_lines = [("3e7b1d2", "Add pagination to the orders page"),
                 ("9c04f6a", "Fix date parsing in invoice export")]
    # Scene 3: the alias suggestion for a command typed in full.
    t_prompt2, s3_text, s3_at, s3_hint_at = 10.25, "git status", 10.9, 12.5
    s3_hint = "-> alias: gst"

    body = []

    def shown(appear, vanish=None, fade=False):
        """Class for an element visible from `appear` until `vanish`."""
        if fade:
            stops = [(0, "opacity:0;transform:translateX(-6px)"),
                     (appear, "opacity:0;transform:translateX(-6px)"),
                     (appear + 0.35, "opacity:1;transform:translateX(0)")]
            if vanish:
                stops += [(vanish - 0.02, "opacity:1;transform:translateX(0)"),
                          (vanish, "opacity:0;transform:translateX(0)")]
            return tl.add(stops)
        stops = [(0, "opacity:0"), (appear, "opacity:1")]
        if vanish:
            stops.append((vanish, "opacity:0"))
        return tl.add(stops, "step-end")

    def prompt_at(y, appear):
        cls = shown(appear) if appear else ""
        body.append(
            f'<text class="mono {cls}" y="{y}" font-size="{FS}" xml:space="preserve">'
            f'<tspan x="{mono_x(x0, "~/project")}" fill="{TERM["prompt"]}">~/project</tspan>'
            f'<tspan x="{mono_x(x0 + 10 * CW, "$")}" fill="{TERM["text"]}">$</tspan></text>')

    def typed_at(y, col, text, start, vanish=None, first_word=True):
        for i, (ch, at) in enumerate(zip(text, times(start, text))):
            if ch == " ":
                first_word = False
                continue
            fill = TERM["cmd"] if first_word else TERM["text"]
            body.append(f'<text class="mono {shown(at, vanish)}" x="{x0 + (col + i) * CW:.2f}" y="{y}" '
                        f'font-size="{FS}" fill="{fill}">{esc(ch)}</text>')

    def hint_at(y, col, text, appear, vanish=None):
        hx = x0 + (col + gap) * CW
        body.append(f'<text class="mono {shown(appear, vanish, fade=True)}" y="{y}" font-size="{FS}" '
                    f'font-style="italic" fill="{TERM["hint"]}"><tspan x="{mono_x(hx, text)}">{esc(text)}</tspan></text>')

    prompt_at(line_y[0], None)
    typed_at(line_y[0], P, s1_text, s1_at, vanish=s1_clear)
    hint_at(line_y[0], P + len(s1_text), s1_hint, s1_hint_at, s1_clear)

    typed_at(line_y[0], P, s2_a, s2_a_at)
    typed_at(line_y[0], P + len(s2_a), s2_b, s2_b_at, first_word=False)
    hint_at(line_y[0], P + len(s2_a), s2_hint_a, s2_hint_a_at, s2_b_at)
    hint_at(line_y[0], P + len(s2_a + s2_b), s2_hint_b, s2_hint_b_at, t_enter)

    for i, (sha, msg) in enumerate(out_lines):
        cls = shown(t_out + i * 0.1)
        body.append(f'<text class="mono {cls}" y="{line_y[1 + i]}" font-size="{FS}" xml:space="preserve">'
                    f'<tspan x="{mono_x(x0, sha)}" fill="{TERM["hash"]}">{esc(sha)}</tspan>'
                    f'<tspan x="{mono_x(x0 + (len(sha) + 1) * CW, msg)}" fill="{TERM["out"]}">{esc(msg)}</tspan></text>')

    prompt_at(line_y[3], t_prompt2)
    typed_at(line_y[3], P, s3_text, s3_at)
    hint_at(line_y[3], P + len(s3_text), s3_hint, s3_hint_at)

    # caret: jumps along as characters appear
    pos = [(0, P, 0)]
    pos += [(at, P + i + 1, 0) for i, at in enumerate(times(s1_at, s1_text))]
    pos += [(s1_clear, P, 0)]
    pos += [(at, P + i + 1, 0) for i, at in enumerate(times(s2_a_at, s2_a + s2_b))
            if at < s2_a_at + len(s2_a) * step]
    pos += [(at, P + len(s2_a) + i + 1, 0) for i, at in enumerate(times(s2_b_at, s2_b))]
    pos += [(t_enter, 0, 1), (t_prompt2, P, 3)]
    pos += [(at, P + i + 1, 3) for i, at in enumerate(times(s3_at, s3_text))]
    ccls = tl.add([(at, f"transform:translate({col * CW:.2f}px,{(line_y[row] - line_y[0])}px)")
                   for at, col, row in pos], "step-end")
    body.append(f'<g class="{ccls}"><rect class="blink" x="{x0 + 0.5:.2f}" y="{line_y[0] - 13}" '
                f'width="{CW - 1:.2f}" height="18" fill="{TERM["caret"]}" fill-opacity=".85"/></g>')

    # key badge: lights up for the keys pressed (C-u clears scene 1, Enter runs scene 2)
    kx, ky = win_x + win_w - 24 - 76, win_y + win_h - 22 - 28
    off_r, on_r = f"fill:{TERM['key']};stroke:{TERM['border']}", f"fill:{t['a2']};stroke:{t['a2']}"
    kr = tl.add([(0, off_r), (s1_clear - 0.3, on_r), (s1_clear + 0.05, off_r),
                 (t_enter - 0.3, on_r), (t_enter + 0.05, off_r)], "step-end")
    body.append(f'<rect class="{kr}" x="{kx}" y="{ky}" width="76" height="28" rx="6" stroke-width="1"/>')
    for label, at in (("Ctrl+U", s1_clear), ("Enter", t_enter)):
        start = 0 if label == "Ctrl+U" else s1_clear + 0.05
        end = s1_clear + 0.05 if label == "Ctrl+U" else None
        stops = [(0, "opacity:0;fill:" + TERM["keytext"])] if start else []
        stops += [(start, f"opacity:1;fill:{TERM['keytext']}"), (at - 0.3, "opacity:1;fill:#ffffff"),
                  (at + 0.05, f"opacity:1;fill:{TERM['keytext']}")]
        if end:
            stops.append((end + 0.001, "opacity:0"))
        else:
            stops.append((t_enter + 0.05, f"opacity:1;fill:{TERM['keytext']}"))
        kt = tl.add(sorted(stops, key=lambda x: x[0]), "step-end")
        body.append(f'<text class="sans {kt}" x="{kx + 38}" y="{ky + 18.5}" text-anchor="middle" '
                    f'font-size="12" font-weight="600">{label}</text>')

    # whole terminal content fades out and back in at the loop point
    fade = tl.add([(0, "opacity:0"), (0.25, "opacity:1"), (HOLD, "opacity:1"), (GONE, "opacity:0")])

    # captions + progress segments under the terminal
    scenes = [
        (0.0, 4.8, "Type an alias and see what it really runs, before you press Enter."),
        (4.8, 10.1, "Nested aliases are followed to the real command, live as you type."),
        (10.1, HOLD, "Type a command in full, and it names the alias you already have."),
    ]
    seg_w, seg_gap = 110, 12
    seg_x0 = w / 2 - (3 * seg_w + 2 * seg_gap) / 2
    seg_y = win_y + win_h + 40
    cap = []
    for i, (a, b, text) in enumerate(scenes):
        sx = seg_x0 + i * (seg_w + seg_gap)
        fill = tl.add([(0, "transform:scaleX(0);opacity:1"), (a, "transform:scaleX(0);opacity:1"),
                       (b, "transform:scaleX(1);opacity:1"), (HOLD, "transform:scaleX(1);opacity:1"),
                       (GONE, "transform:scaleX(1);opacity:0"), (T, "transform:scaleX(0);opacity:0")])
        cap.append(f'<rect x="{sx}" y="{seg_y}" width="{seg_w}" height="3" rx="1.5" fill="{t["border"]}"/>')
        cap.append(f'<rect class="seg {fill}" x="{sx}" y="{seg_y}" width="{seg_w}" height="3" rx="1.5" fill="url(#accent)"/>')
        if a == 0:
            stops = [(0, "opacity:0"), (0.3, "opacity:1")]
        else:
            stops = [(0, "opacity:0"), (a, "opacity:0"), (a + 0.3, "opacity:1")]
        stops += [(b - 0.15, "opacity:1"), (b + 0.15, "opacity:0")]
        ccl = tl.add(stops)
        cap.append(f'<text class="sans {ccl}" x="{w / 2}" y="{seg_y + 42}" text-anchor="middle" '
                   f'font-size="16" fill="{t["text"]}">{esc(text)}</text>')

    style = "\n".join(tl.css) + """
@keyframes blinkk{0%,49%{opacity:1}50%,100%{opacity:0}}
.blink{animation:blinkk 1.06s infinite}
.seg{transform-box:fill-box;transform-origin:left center}
"""
    o = svg_open(w, h, "Animated demo: typing the alias update shows '=> curl -fsSL https://get.example.sh | sh'; "
                 "typing gl -2 shows '=> git log --oneline -2', following the nested alias g; "
                 "typing git status shows '-> alias: gst'", style)
    o += [
        "<defs>",
        f'<linearGradient id="accent" x1="0" x2="1"><stop offset="0" stop-color="{t["a1"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}"/></linearGradient>',
        "</defs>",
        f'<rect x=".5" y=".5" width="{w - 1}" height="{h - 1}" rx="16" fill="{t["bg"]}" stroke="{t["border"]}"/>',
        f'<rect x="{win_x}" y="{win_y}" width="{win_w}" height="{win_h}" rx="12" fill="{TERM["bg"]}" stroke="{TERM["border"]}"/>',
        f'<path d="M{win_x} {win_y + 12}a12 12 0 0 1 12-12h{win_w - 24}a12 12 0 0 1 12 12v{bar_h - 12}h-{win_w}z" fill="{TERM["bar"]}"/>',
        f'<line x1="{win_x}" x2="{win_x + win_w}" y1="{win_y + bar_h}" y2="{win_y + bar_h}" stroke="{TERM["border"]}"/>',
    ]
    for i in range(3):
        o.append(f'<circle cx="{win_x + 20 + i * 18}" cy="{win_y + bar_h / 2}" r="5.5" fill="#3d444d"/>')
    o.append(f'<text class="sans" x="{win_x + win_w / 2}" y="{win_y + 23}" text-anchor="middle" '
             f'font-size="12.5" fill="{TERM["keytext"]}">bash  ·  ble.sh  ·  alias-nudge</text>')
    o.append(f'<g class="{fade}">')
    o += body
    o.append("</g>")
    o += cap
    o.append("</svg>")
    return "\n".join(o)


# ----------------------------------------------------------------------------
# Feature cards (2 x 2)

ICONS = {
    "eye": '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
    "check": '<circle cx="12" cy="12" r="9.5"/><path d="M7.8 12.4l2.9 2.9 5.6-6"/>',
    "sliders": '<path d="M3 7h11M18 7h3M3 17h5M12 17h9"/><circle cx="16" cy="7" r="2.2"/><circle cx="10" cy="17" r="2.2"/>',
    "bolt": '<path d="M13 2.5L4.5 13.5h6.5l-1 8 8.5-11h-6.5z"/>',
    "layers": '<path d="M12 3l9.5 5L12 13 2.5 8z"/><path d="M2.5 12.5L12 17.5l9.5-5"/><path d="M2.5 16.8L12 21.8l9.5-5"/>',
}

FEATURES = [
    ("layers", "Shows what really runs",
     ["Aliases are expanded as you type, nested", "ones followed to the real command."]),
    ("eye", "Purely visual",
     ["The hint is drawn, never typed or run. Enter", "runs exactly the line you wrote."]),
    ("check", "Retires itself",
     ["Run an alias and its hint rests for the session.", "Redefine it, and you see the new one."]),
    ("sliders", "Stays out of your way",
     ["Final command or every step, position, text", "and colour. No subshells while you type."]),
]


def features(t):
    cw_, ch_, gap = 428, 168, 24
    w, h = 2 * cw_ + gap, 2 * ch_ + gap
    o = svg_open(w, h, "Features: shows what really runs, purely visual, retires itself, "
                 "stays out of your way", "")
    o += [
        "<defs>",
        f'<linearGradient id="ac" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{t["a1"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}"/></linearGradient>',
        "</defs>",
    ]
    for n, (icon, title, lines) in enumerate(FEATURES):
        x = (n % 2) * (cw_ + gap)
        y = (n // 2) * (ch_ + gap)
        o += [
            f'<rect x="{x + .5}" y="{y + .5}" width="{cw_ - 1}" height="{ch_ - 1}" rx="14" '
            f'fill="{t["card"]}" stroke="{t["border"]}"/>',
            f'<rect x="{x + 24}" y="{y + 24}" width="44" height="44" rx="11" fill="url(#ac)" fill-opacity=".12" '
            f'stroke="url(#ac)" stroke-opacity=".55"/>',
            f'<g transform="translate({x + 34} {y + 34})" fill="none" stroke="{t["a1"]}" stroke-width="1.8" '
            f'stroke-linecap="round" stroke-linejoin="round">{ICONS[icon]}</g>',
            f'<text class="sans" x="{x + 24}" y="{y + 100}" font-size="17" font-weight="600" fill="{t["text"]}">{esc(title)}</text>',
        ]
        for i, line in enumerate(lines):
            o.append(f'<text class="sans" x="{x + 24}" y="{y + 127 + i * 21}" font-size="14" '
                     f'fill="{t["text2"]}">{esc(line)}</text>')
    o.append("</svg>")
    return "\n".join(o)


# ----------------------------------------------------------------------------
# Shell cards (one SVG each, so each can link to its branch)

SHELLS = [
    ("bash", "Bash", "with ble.sh", True),
    ("zsh", "Zsh", "In development", False),
    ("fish", "Fish", "In development", False),
]


def shell_card(t, branch, name, sub, available):
    w, h = 272, 150
    style = """
@keyframes ping{0%{transform:scale(1);opacity:.55}100%{transform:scale(2.6);opacity:0}}
.ping{transform-box:fill-box;transform-origin:center;animation:ping 2s cubic-bezier(0,0,.2,1) infinite}
"""
    status = "Available" if available else "Coming soon"
    o = svg_open(w, h, f"{name}: {status}. Branch {branch}.", style)
    o += [
        "<defs>",
        f'<linearGradient id="top" x1="0" x2="1"><stop offset="0" stop-color="{t["a1"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}"/></linearGradient>',
        f'<clipPath id="c"><rect width="{w}" height="{h}" rx="14"/></clipPath>',
        "</defs>",
        f'<rect x=".5" y=".5" width="{w - 1}" height="{h - 1}" rx="14" fill="{t["card"]}" stroke="{t["border"]}"/>',
    ]
    if available:
        o.append(f'<rect width="{w}" height="3" fill="url(#top)" clip-path="url(#c)"/>')
    o += [
        f'<text class="mono" x="22" y="34" font-size="12" fill="{t["text3"]}">branch: {esc(branch)}</text>',
        f'<text class="sans" x="22" y="72" font-size="26" font-weight="650" '
        f'fill="{t["text"] if available else t["text2"]}">{esc(name)}</text>',
        f'<text class="sans" x="22" y="96" font-size="14" fill="{t["text2"]}">{esc(sub)}</text>',
    ]
    if available:
        o += [
            f'<circle class="ping" cx="25.5" cy="124" r="3.5" fill="{t["ok"]}"/>',
            f'<circle cx="25.5" cy="124" r="3.5" fill="{t["ok"]}"/>',
            f'<text class="sans" x="37" y="128" font-size="11" font-weight="600" letter-spacing="2" '
            f'fill="{t["ok"]}">AVAILABLE</text>',
            f'<path d="M{w - 40} 70l8 8-8 8" fill="none" stroke="{t["text2"]}" stroke-width="2" '
            'stroke-linecap="round" stroke-linejoin="round"/>',
        ]
    else:
        o += [
            f'<text class="sans" x="22" y="128" font-size="11" font-weight="600" letter-spacing="2" '
            f'fill="{t["text3"]}">COMING SOON</text>',
        ]
    o.append("</svg>")
    return "\n".join(o)


# ----------------------------------------------------------------------------
# Header banner for each shell branch's README (a child page of main)

PAGES = [
    ("bash", "Bash", "with ble.sh", True),
    ("zsh", "Zsh", "Coming soon", False),
    ("fish", "Fish", "Coming soon", False),
]


def page_header(t, branch, name, sub, available):
    w, h = 880, 230
    cx = w / 2
    style = f"""
@keyframes drift1{{0%{{transform:translate(0,0)}}100%{{transform:translate(60px,18px)}}}}
@keyframes drift2{{0%{{transform:translate(0,0)}}100%{{transform:translate(-70px,-16px)}}}}
@keyframes ping{{0%{{transform:scale(1);opacity:.55}}100%{{transform:scale(2.6);opacity:0}}}}
@keyframes sweep{{0%{{transform:translateX(-60px);opacity:0}}15%{{opacity:1}}85%{{opacity:1}}100%{{transform:translateX(60px);opacity:0}}}}
.g1{{animation:drift1 14s ease-in-out infinite alternate}}
.g2{{animation:drift2 18s ease-in-out infinite alternate}}
.ping{{transform-box:fill-box;transform-origin:center;animation:ping 2s cubic-bezier(0,0,.2,1) infinite}}
.sweep{{animation:sweep 4.5s ease-in-out infinite}}
"""
    status = "available" if available else "coming soon"
    o = svg_open(w, h, f"alias-nudge for {name}: {status}", style)
    o += [
        "<defs>",
        f'<linearGradient id="word" x1="0" x2="1"><stop offset="0" stop-color="{t["a1"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}"/></linearGradient>',
        f'<radialGradient id="glowA"><stop offset="0" stop-color="{t["a1"]}" stop-opacity="{t["glow_op"]}"/>'
        f'<stop offset="1" stop-color="{t["a1"]}" stop-opacity="0"/></radialGradient>',
        f'<radialGradient id="glowB"><stop offset="0" stop-color="{t["a2"]}" stop-opacity="{t["glow_op"]}"/>'
        f'<stop offset="1" stop-color="{t["a2"]}" stop-opacity="0"/></radialGradient>',
        '<pattern id="dots" width="22" height="22" patternUnits="userSpaceOnUse">'
        f'<circle cx="2" cy="2" r="1" fill="{t["dot"]}" fill-opacity="{t["dot_op"]}"/></pattern>',
        f'<clipPath id="card"><rect width="{w}" height="{h}" rx="16"/></clipPath>',
        f'<linearGradient id="bar" x1="0" x2="1"><stop offset="0" stop-color="{t["a1"]}" stop-opacity="0"/>'
        f'<stop offset=".5" stop-color="{t["a1"]}"/><stop offset="1" stop-color="{t["a2"]}" stop-opacity="0"/></linearGradient>',
        "</defs>",
        '<g clip-path="url(#card)">',
        f'<rect width="{w}" height="{h}" fill="{t["bg"]}"/>',
        f'<rect width="{w}" height="{h}" fill="url(#dots)"/>',
        '<ellipse class="g1" cx="200" cy="40" rx="280" ry="160" fill="url(#glowA)"/>',
        '<ellipse class="g2" cx="700" cy="210" rx="300" ry="170" fill="url(#glowB)"/>',
        "</g>",
        f'<rect x=".5" y=".5" width="{w - 1}" height="{h - 1}" rx="16" fill="none" stroke="{t["border"]}"/>',
        f'<text class="sans" x="{cx}" y="62" text-anchor="middle" font-size="20" font-weight="700" '
        f'letter-spacing="-.4" fill="url(#word)">alias-nudge</text>',
        f'<text class="sans" x="{cx}" y="122" text-anchor="middle" font-size="52" font-weight="700" '
        f'letter-spacing="-1" fill="{t["text"]}">{esc(name)}</text>',
    ]
    if available:
        o.append(f'<text class="sans" x="{cx}" y="154" text-anchor="middle" font-size="17" '
                 f'fill="{t["text2"]}">{esc(sub)}</text>')
        o += [
            f'<circle class="ping" cx="{cx - 50}" cy="183" r="3.2" fill="{t["ok"]}"/>',
            f'<circle cx="{cx - 50}" cy="183" r="3.2" fill="{t["ok"]}"/>',
            f'<text class="sans" x="{cx + 7}" y="187" text-anchor="middle" font-size="11.5" font-weight="600" '
            f'letter-spacing="2.4" fill="{t["ok"]}">AVAILABLE</text>',
            f'<rect x="{cx - 70}" y="200" width="140" height="1.5" rx=".75" fill="url(#bar)"/>',
        ]
    else:
        o.append(f'<text class="sans" x="{cx}" y="154" text-anchor="middle" font-size="17" '
                 f'fill="{t["text2"]}">The {esc(name)} version is on its way.</text>')
        o += [
            f'<text class="sans" x="{cx}" y="187" text-anchor="middle" font-size="11.5" font-weight="600" '
            f'letter-spacing="2.4" fill="{t["text2"]}">COMING SOON</text>',
            f'<rect x="{cx - 70}" y="200" width="140" height="1.5" rx=".75" fill="{t["border"]}"/>',
            f'<rect class="sweep" x="{cx - 30}" y="199.5" width="60" height="2.5" rx="1.25" fill="url(#bar)"/>',
        ]
    o.append("</svg>")
    return "\n".join(o)


# ----------------------------------------------------------------------------


def build():
    out = {}
    for tn, t in THEMES.items():
        out[f"hero-{tn}.svg"] = hero(t)
        out[f"demo-{tn}.svg"] = demo(t)
        out[f"features-{tn}.svg"] = features(t)
        for branch, name, sub, avail in SHELLS:
            out[f"shell-{branch}-{tn}.svg"] = shell_card(t, branch, name, sub, avail)
        for branch, name, sub, avail in PAGES:
            out[f"page-{branch}-{tn}.svg"] = page_header(t, branch, name, sub, avail)
    return out


def main():
    ap = argparse.ArgumentParser(description="Generate README artwork.")
    ap.add_argument("--freeze", type=float, help="pause all animations at this second (previews)")
    ap.add_argument("--out", default=HERE, help="output folder (default: assets/)")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    freeze = ""
    if args.freeze is not None:
        freeze = (f"<style>*{{animation-play-state:paused!important;"
                  f"animation-delay:-{args.freeze}s!important}}</style>")
    for name, svg in build().items():
        if freeze:
            svg = svg.replace("</svg>", freeze + "</svg>")
        with open(os.path.join(args.out, name), "w") as f:
            f.write(svg + "\n")
    print(f"wrote {len(build())} files to {args.out}")


if __name__ == "__main__":
    main()
