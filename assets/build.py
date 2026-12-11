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
            caret="#c9d1d9", key="#161b22", keytext="#9da7b3")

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
    o = svg_open(w, h, "alias-nudge: quiet reminders for the aliases you already have", style)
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
        "Quiet reminders for the aliases you already have.</text>",
    ]
    # thin accent bar with a light sweeping across it
    o += [
        f'<rect x="{cx - 70}" y="158" width="140" height="1.5" rx=".75" fill="{t["border"]}"/>',
        f'<rect class="sweep" x="{cx - 30}" y="157.5" width="60" height="2.5" rx="1.25" fill="url(#bar)"/>',
    ]
    # product glimpse: a terminal pill with the hint fading in and out
    typed, gap, hint_text = "git status", 4, "-> alias: gst"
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
        f'<tspan x="{mono_x(x0 + len(pre) * cw, "git", cw)}" fill="{TERM["cmd"]}">git</tspan>'
        f'<tspan x="{mono_x(x0 + (len(pre) + 4) * cw, "status", cw)}" fill="{TERM["text"]}">status</tspan></text>',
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
    T = 11.0
    tl = Timeline(T)

    win_x, win_y, win_w, win_h = 40, 32, 800, 216
    bar_h = 36
    x0 = win_x + 26
    line_y = [win_y + bar_h + 38 + i * 28 for i in range(4)]
    prompt = "~/project $ "
    P = len(prompt)
    typed = "git status"
    gap, hint_text = 4, "-> alias: gst"

    type1 = [0.8 + i * 0.11 for i in range(len(typed))]
    t_hint, t_enter, t_out = 2.2, 4.6, 4.75
    t_prompt2 = 5.25
    type2 = [6.0 + i * 0.11 for i in range(len(typed))]

    body = []

    def prompt_at(y, appear):
        cls = tl.add([(0, "opacity:0"), (appear, "opacity:1")], "step-end") if appear else ""
        body.append(
            f'<text class="mono {cls}" y="{y}" font-size="{FS}" xml:space="preserve">'
            f'<tspan x="{mono_x(x0, "~/project")}" fill="{TERM["prompt"]}">~/project</tspan>'
            f'<tspan x="{mono_x(x0 + 10 * CW, "$")}" fill="{TERM["text"]}">$</tspan></text>')

    def typed_at(y, times):
        for i, (ch, at) in enumerate(zip(typed, times)):
            if ch == " ":
                continue
            cls = tl.add([(0, "opacity:0"), (at, "opacity:1")], "step-end")
            fill = TERM["cmd"] if i < 3 else TERM["text"]
            body.append(f'<text class="mono {cls}" x="{x0 + (P + i) * CW:.2f}" y="{y}" '
                        f'font-size="{FS}" fill="{fill}">{esc(ch)}</text>')

    prompt_at(line_y[0], None)
    typed_at(line_y[0], type1)
    prompt_at(line_y[3], t_prompt2)
    typed_at(line_y[3], type2)

    # the hint: fades in after a pause, vanishes on Enter
    hcls = tl.add([
        (0, "opacity:0;transform:translateX(-6px)"),
        (t_hint, "opacity:0;transform:translateX(-6px)"),
        (t_hint + 0.35, "opacity:1;transform:translateX(0)"),
        (t_enter - 0.02, "opacity:1;transform:translateX(0)"),
        (t_enter, "opacity:0;transform:translateX(0)"),
    ])
    hx = x0 + (P + len(typed) + gap) * CW
    body.append(f'<text class="mono {hcls}" y="{line_y[0]}" font-size="{FS}" font-style="italic" '
                f'fill="{TERM["hint"]}"><tspan x="{mono_x(hx, hint_text)}">{esc(hint_text)}</tspan></text>')

    # command output
    for i, line in enumerate(["On branch main", "nothing to commit, working tree clean"]):
        cls = tl.add([(0, "opacity:0"), (t_out + i * 0.1, "opacity:1")], "step-end")
        body.append(f'<text class="mono {cls}" y="{line_y[1 + i]}" font-size="{FS}" fill="{TERM["out"]}">'
                    f'<tspan x="{mono_x(x0, line)}">{esc(line)}</tspan></text>')

    # caret: jumps along as characters appear
    pos = [(0, P, 0)]
    pos += [(at, P + i + 1, 0) for i, at in enumerate(type1)]
    pos += [(t_enter, 0, 1), (t_prompt2, P, 3)]
    pos += [(at, P + i + 1, 3) for i, at in enumerate(type2)]
    ccls = tl.add([(at, f"transform:translate({col * CW:.2f}px,{(line_y[row] - line_y[0])}px)")
                   for at, col, row in pos], "step-end")
    body.append(f'<g class="{ccls}"><rect class="blink" x="{x0 + 0.5:.2f}" y="{line_y[0] - 13}" '
                f'width="{CW - 1:.2f}" height="18" fill="{TERM["caret"]}" fill-opacity=".85"/></g>')

    # Enter key, pressed at t_enter
    kx, ky = win_x + win_w - 24 - 76, win_y + win_h - 22 - 28
    kr = tl.add([(0, f"fill:{TERM['key']};stroke:{TERM['border']}"),
                 (t_enter - 0.3, f"fill:{t['a2']};stroke:{t['a2']}"),
                 (t_enter + 0.05, f"fill:{TERM['key']};stroke:{TERM['border']}")], "step-end")
    kt = tl.add([(0, f"fill:{TERM['keytext']}"), (t_enter - 0.3, "fill:#ffffff"),
                 (t_enter + 0.05, f"fill:{TERM['keytext']}")], "step-end")
    body.append(f'<rect class="{kr}" x="{kx}" y="{ky}" width="76" height="28" rx="6" stroke-width="1"/>')
    body.append(f'<text class="sans {kt}" x="{kx + 38}" y="{ky + 18.5}" text-anchor="middle" '
                f'font-size="12" font-weight="600">Enter</text>')

    # whole terminal content fades out and back in at the loop point
    fade = tl.add([(0, "opacity:0"), (0.25, "opacity:1"), (10.4, "opacity:1"), (10.8, "opacity:0")])

    # captions + progress segments under the terminal
    scenes = [
        (0.0, 2.2, "Type a command you already have an alias for."),
        (2.2, 4.7, "A quiet hint appears. Enter still runs exactly what you typed."),
        (4.7, 10.4, "Once you've run it, the hint retires for the rest of the session."),
    ]
    seg_w, seg_gap = 110, 12
    seg_x0 = w / 2 - (3 * seg_w + 2 * seg_gap) / 2
    seg_y = win_y + win_h + 40
    cap = []
    for i, (a, b, text) in enumerate(scenes):
        sx = seg_x0 + i * (seg_w + seg_gap)
        fill = tl.add([(0, "transform:scaleX(0);opacity:1"), (a, "transform:scaleX(0);opacity:1"),
                       (b, "transform:scaleX(1);opacity:1"), (10.4, "transform:scaleX(1);opacity:1"),
                       (10.8, "transform:scaleX(1);opacity:0"), (T, "transform:scaleX(0);opacity:0")])
        cap.append(f'<rect x="{sx}" y="{seg_y}" width="{seg_w}" height="3" rx="1.5" fill="{t["border"]}"/>')
        cap.append(f'<rect class="seg {fill}" x="{sx}" y="{seg_y}" width="{seg_w}" height="3" rx="1.5" fill="url(#accent)"/>')
        fa, fb = max(a, 0.0), b
        stops = [(0, "opacity:0")]
        if fa == 0:
            stops = [(0, "opacity:0"), (0.3, "opacity:1")]
        else:
            stops += [(fa, "opacity:0"), (fa + 0.3, "opacity:1")]
        stops += [(fb - 0.15, "opacity:1"), (fb + 0.15, "opacity:0")]
        ccl = tl.add(stops)
        cap.append(f'<text class="sans {ccl}" x="{w / 2}" y="{seg_y + 42}" text-anchor="middle" '
                   f'font-size="16" fill="{t["text"]}">{esc(text)}</text>')

    style = "\n".join(tl.css) + """
@keyframes blinkk{0%,49%{opacity:1}50%,100%{opacity:0}}
.blink{animation:blinkk 1.06s infinite}
.seg{transform-box:fill-box;transform-origin:left center}
"""
    o = svg_open(w, h, "Animated demo: typing git status shows the hint '-> alias: gst'; "
                 "after running the command, the hint no longer appears", style)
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
}

FEATURES = [
    ("eye", "Purely visual",
     ["The hint is drawn, never typed. Enter runs", "exactly the command you wrote."]),
    ("check", "Retires itself",
     ["Run the command and the hint stays quiet", "for the rest of the session. Limit is yours."]),
    ("sliders", "Stays out of your way",
     ["Set how far right it sits, its text and colour.", "It hides the moment you keep typing."]),
    ("bolt", "No cost per keystroke",
     ["Aliases are indexed once. Each check is a", "hash lookup, with no subshells or tools."]),
]


def features(t):
    cw_, ch_, gap = 428, 168, 24
    w, h = 2 * cw_ + gap, 2 * ch_ + gap
    o = svg_open(w, h, "Features: purely visual, retires itself, stays out of your way, "
                 "no cost per keystroke", "")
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
    ("zsh", "Zsh", "Coming in a later release", False),
    ("fish", "Fish", "Coming in a later release", False),
]


def shell_card(t, branch, name, sub, available):
    w, h = 272, 150
    style = """
@keyframes ping{0%{transform:scale(1);opacity:.55}100%{transform:scale(2.6);opacity:0}}
.ping{transform-box:fill-box;transform-origin:center;animation:ping 2s cubic-bezier(0,0,.2,1) infinite}
"""
    status = "Available" if available else "Planned"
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
            f'<rect x="22" y="112" width="98" height="24" rx="12" fill="{t["okbg"]}" fill-opacity="{t["okbg_op"]}"/>',
            f'<circle class="ping" cx="36" cy="124" r="3.5" fill="{t["ok"]}"/>',
            f'<circle cx="36" cy="124" r="3.5" fill="{t["ok"]}"/>',
            f'<text class="sans" x="47" y="128.5" font-size="12.5" font-weight="600" fill="{t["ok"]}">Available</text>',
            f'<path d="M{w - 40} 70l8 8-8 8" fill="none" stroke="{t["text2"]}" stroke-width="2" '
            'stroke-linecap="round" stroke-linejoin="round"/>',
        ]
    else:
        o += [
            f'<rect x="22.5" y="112.5" width="86" height="23" rx="11.5" fill="none" stroke="{t["border"]}"/>',
            f'<circle cx="36" cy="124" r="3.5" fill="none" stroke="{t["text3"]}" stroke-width="1.5"/>',
            f'<text class="sans" x="47" y="128.5" font-size="12.5" font-weight="600" fill="{t["text3"]}">Planned</text>',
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
@keyframes wait{{0%,100%{{opacity:.25}}40%{{opacity:1}}}}
.g1{{animation:drift1 14s ease-in-out infinite alternate}}
.g2{{animation:drift2 18s ease-in-out infinite alternate}}
.ping{{transform-box:fill-box;transform-origin:center;animation:ping 2s cubic-bezier(0,0,.2,1) infinite}}
.w1{{animation:wait 1.4s ease-in-out infinite}}
.w2{{animation:wait 1.4s ease-in-out .2s infinite}}
.w3{{animation:wait 1.4s ease-in-out .4s infinite}}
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
        pw = 104
        px = cx - pw / 2
        o += [
            f'<rect x="{px}" y="172" width="{pw}" height="26" rx="13" fill="{t["okbg"]}" fill-opacity="{t["okbg_op"]}"/>',
            f'<circle class="ping" cx="{px + 16}" cy="185" r="3.5" fill="{t["ok"]}"/>',
            f'<circle cx="{px + 16}" cy="185" r="3.5" fill="{t["ok"]}"/>',
            f'<text class="sans" x="{px + 27}" y="189.5" font-size="13" font-weight="600" fill="{t["ok"]}">Available</text>',
        ]
    else:
        o.append(f'<text class="sans" x="{cx}" y="154" text-anchor="middle" font-size="17" '
                 f'fill="{t["text2"]}">The {esc(name)} version is on its way.</text>')
        pw = 146
        px = cx - pw / 2
        o += [
            f'<rect x="{px + .5}" y="172.5" width="{pw - 1}" height="25" rx="12.5" fill="none" stroke="{t["border"]}"/>',
            f'<text class="sans" x="{px + 16}" y="189.5" font-size="13" font-weight="600" fill="{t["text2"]}">Coming soon</text>',
        ]
        for i in range(3):
            o.append(f'<circle class="w{i + 1}" cx="{px + 113 + i * 8}" cy="185" r="2.2" fill="{t["a1"]}"/>')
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
