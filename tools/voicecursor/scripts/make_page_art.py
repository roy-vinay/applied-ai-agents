# Draws the VoiceCursor page art (masthead, buttons, cards, section headers, how-it-works) as light and dark SVGs.
# Usage: python3 tools/voicecursor/scripts/make_page_art.py .github/assets
import os, sys
OUT = sys.argv[1]
SANS = "-apple-system, BlinkMacSystemFont, 'Segoe UI', Helvetica, Arial, sans-serif"
SERIF = "Georgia, 'Times New Roman', serif"
T = {
 'light': dict(meta="#59636E", ink="#1F2328", accent="#C2410C", sep="#D0D7DE",
               card="#18202C", cardStroke="#18202C", mark="#222C3B", btnAccent="#FF8A3D", box="#F6F8FA"),
 'dark':  dict(meta="#9198A1", ink="#E6EDF3", accent="#FF8A3D", sep="#30363D",
               card="#1C2533", cardStroke="#30363D", mark="#2A3446", btnAccent="#FF8A3D", box="#161B22"),
}
def esc(s): return s.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;").replace('"',"&quot;")
def write(name, svg):
    open(os.path.join(OUT, name), "w").write(svg)

def masthead(mode, cols):
    c = T[mode]
    label = "VoiceCursor. Try the tools. " + " ".join(f"{k}: {' '.join(v)}." for k, v in cols)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="236" viewBox="0 0 1200 236" role="img" aria-label="{esc(label)}">',
      f'<text x="0" y="18" font-family="{SANS}" font-size="16" fill="{c["meta"]}">applied-ai-agents / tools / voicecursor</text>',
      f'<text x="600" y="18" text-anchor="middle" font-family="{SANS}" font-size="16" font-weight="600" fill="{c["ink"]}">Try the tools</text>',
      f'<text x="1200" y="18" text-anchor="end" font-family="{SANS}" font-size="16" fill="{c["meta"]}">By Vinay Roy</text>',
      f'<line x1="0" y1="32" x2="1200" y2="32" stroke="{c["ink"]}"/>',
      f'<text x="600" y="116" text-anchor="middle" font-family="{SERIF}" font-size="80" font-weight="700" letter-spacing="-1.5" fill="{c["ink"]}">VoiceCursor</text>',
      f'<line x1="0" y1="138" x2="1200" y2="138" stroke="{c["ink"]}"/>',
      f'<line x1="0" y1="142" x2="1200" y2="142" stroke="{c["ink"]}"/>']
    row = ""
    for i, (k, lines) in enumerate(cols):
        x = i * 306
        if i: row += f'<line x1="{x-20}" y1="160" x2="{x-20}" y2="228" stroke="{c["sep"]}"/>'
        row += f'<text x="{x}" y="174" font-family="{SANS}" font-size="14" font-weight="700" fill="{c["accent"]}">{esc(k)}</text>'
        for j, l in enumerate(lines):
            row += f'<text x="{x}" y="{199+24*j}" font-family="{SERIF}" font-size="19" font-weight="700" fill="{c["ink"]}">{esc(l)}</text>'
    parts += [row, '</svg>']
    return "\n".join(parts) + "\n"

def card(name, mode, letter, title, lines, footer, kicker=None, linkish=None, height=224, button=False):
    c = T[mode]
    fill = c["card"] if mode == 'light' else c["card"]
    stroke = (c["btnAccent"] if button else c["cardStroke"])
    sw = 3 if button else 1
    inset = 1.5 if button else 0.5
    w = 480 - 2*inset; h = height - 2*inset
    label = f"{title}: {' '.join(lines)} {footer}"
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="480" height="{height}" viewBox="0 0 480 {height}" role="img" aria-label="{esc(label)}">',
         f'<defs><clipPath id="c-{name}"><rect x="{inset}" y="{inset}" width="{w}" height="{h}" rx="14"/></clipPath></defs>',
         f'<rect x="{inset}" y="{inset}" width="{w}" height="{h}" rx="14" fill="{fill}" stroke="{stroke}"' + (f' stroke-width="{sw}"' if button else '') + '/>',
         f'<g clip-path="url(#c-{name})"><text x="486" y="{height+44}" text-anchor="end" font-family="{SERIF}" font-size="{220 if button else 230}" font-weight="700" fill="{c["mark"]}">{esc(letter)}</text></g>']
    y0 = 56
    if kicker:
        s.append(f'<text x="28" y="40" font-family="{SANS}" font-size="13" font-weight="700" letter-spacing="1.2" fill="#FF8A3D">{esc(kicker)}</text>')
        y0 = 82
    s.append(f'<text x="28" y="{y0}" font-family="{SERIF}" font-size="29" font-weight="700" fill="#F0F3F6">{esc(title)}</text>')
    body = "".join(f'<text x="28" y="{y0+44+25*i - (4 if kicker else 0)}" font-family="{SANS}" font-size="17" fill="#C9D1D9">{esc(l)}</text>' for i, l in enumerate(lines))
    s.append(body)
    s.append(f'<text x="28" y="{height-24}" font-family="{SANS}" font-size="15" font-weight="700" fill="#FF8A3D">{esc(footer)}</text>')
    s.append('</svg>')
    write(f"{name}.svg", "\n".join(s) + "\n")

def section(name, mode, kicker, title):
    c = T[mode]
    write(f"{name}-{mode}.svg", "\n".join([
      f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="96" viewBox="0 0 1200 96" role="img" aria-label="{esc(title)}">',
      f'<text x="0" y="22" font-family="{SANS}" font-size="14" font-weight="700" letter-spacing="1.4" fill="{c["accent"]}">{esc(kicker)}</text>',
      f'<text x="0" y="68" font-family="{SERIF}" font-size="40" font-weight="700" letter-spacing="-0.5" fill="{c["ink"]}">{esc(title)}</text>',
      f'<line x1="0" y1="86" x2="1200" y2="86" stroke="{c["ink"]}"/>',
      f'<line x1="0" y1="90" x2="1200" y2="90" stroke="{c["ink"]}"/>', '</svg>']) + "\n")

def flow(name, mode, steps, label):
    c = T[mode]
    W, H = 1200, 230
    bw, gap = 360, 60
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" role="img" aria-label="{esc(label)}">']
    for i, (circle, head, lines) in enumerate(steps):
        x = i * (bw + gap)
        s.append(f'<rect x="{x+0.5}" y="0.5" width="{bw-1}" height="{H-1}" rx="14" fill="{c["box"]}" stroke="{c["sep"]}"/>')
        col = "#D93025" if circle == "red" else "#6B6B6B"
        cx, cy = x + 52, 58
        s.append(f'<circle cx="{cx}" cy="{cy}" r="26" fill="{col}"/>')
        # simple mic glyph
        s.append(f'<rect x="{cx-6}" y="{cy-15}" width="12" height="20" rx="6" fill="#FFFFFF"/>')
        s.append(f'<path d="M{cx-11} {cy-1} a11 11 0 0 0 22 0" fill="none" stroke="#FFFFFF" stroke-width="2.5" stroke-linecap="round"/>')
        s.append(f'<line x1="{cx}" y1="{cy+10}" x2="{cx}" y2="{cy+15}" stroke="#FFFFFF" stroke-width="2.5" stroke-linecap="round"/>')
        s.append(f'<text x="{x+96}" y="52" font-family="{SANS}" font-size="14" font-weight="700" letter-spacing="1.2" fill="{c["accent"]}">STEP {i+1}</text>')
        s.append(f'<text x="{x+96}" y="76" font-family="{SERIF}" font-size="24" font-weight="700" fill="{c["ink"]}">{esc(head)}</text>')
        for j, l in enumerate(lines):
            s.append(f'<text x="{x+28}" y="{126+26*j}" font-family="{SANS}" font-size="17" fill="{c["ink"]}">{esc(l)}</text>')
        if i < len(steps) - 1:
            ax = x + bw + 12
            s.append(f'<path d="M{ax} {H/2} h{gap-24} m-10 -8 l10 8 l-10 8" fill="none" stroke="{c["accent"]}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>')
    s.append('</svg>')
    write(f"{name}-{mode}.svg", "\n".join(s) + "\n")

for m in ('light', 'dark'):
    write(f"voicecursor-masthead-{m}.svg", masthead(m, [
        ("What it is", ["Talk, and it types at", "your cursor, live"]),
        ("Private", ["Hidden from screenshots", "and screen sharing"]),
        ("Local", ["Speech and writing stay", "on your Mac"]),
        ("Get it", ["Free for macOS 14", "and later, MIT"]),
    ]))
    card(f"btn-voicecursor-download-{m}", m, "D", "Download for Mac",
         ["Free for macOS 14 and later, Apple silicon", "and Intel. Early build, MIT."],
         "Get VoiceCursor-macOS.zip  →", kicker="START HERE", height=210, button=True)
    card(f"btn-voicecursor-install-{m}", m, "O", "One-line install",
         ["Paste one command. It sets everything up,", "and updates keep your permissions."],
         "See the command  →", kicker="OR IN TERMINAL", height=210, button=True)
    card(f"card-voicecursor-{m}", m, "V", "VoiceCursor",
         ["Click a floating circle and talk. Your", "words appear at your cursor as you say", "them, in any app."],
         "Hidden from screenshots and screen share.")
    glances = [
        ("live", "L", "Types live", ["Your words appear at the cursor as you", "say them, in any app: Mail, Slack,", "Docs, your browser."], "No window, no buttons."),
        ("private", "H", "Hidden from capture", ["The circle stays out of screenshots,", "recordings and screen sharing.", "Only you see it."], "Checked in CI on every change."),
        ("local", "M", "On your Mac only", ["Apple's on-device speech and Apple", "Intelligence. Nothing you say or", "write leaves the Mac."], "No account, no subscription."),
        ("facts", "F", "Keeps your facts", ["Optional rewrite into what you meant.", "A check in code keeps every name,", "number, date and \"no\" you said."], "A changed fact is never typed."),
        ("language", "E", "English and Hindi", ["English (India) keeps Hindi words", "mixed into English sentences, or write", "Hindi in Devanagari."], "Pick it in Settings."),
        ("permissions", "P", "Permissions stay", ["The installer signs the app on your", "Mac, so updates keep Accessibility", "and the microphone."], "Turn them on once."),
    ]
    for key, letter, title, lines, footer in glances:
        card(f"voicecursor-glance-{key}-{m}", m, letter, title, lines, footer)
    for key, kicker, title in [
        ("glance", "AT A GLANCE", "What it does"),
        ("how", "HOW IT WORKS", "Click, talk, click"),
        ("private", "PRIVATE BY DESIGN", "Only you see the circle"),
        ("facts", "INTENT MODE", "Write what you meant, keep your facts"),
        ("language", "LANGUAGES", "English, Hindi, and both"),
        ("install", "GET IT", "Install and update"),
        ("status", "STATUS", "What works, and what's next"),
    ]:
        section(f"voicecursor-sec-{key}", m, kicker, title)
    flow("voicecursor-how", m, [
        ("grey", "Click the circle", ["Click where you want to write,", "then click the grey circle.", "It turns red when it's listening."]),
        ("red", "Talk", ["Your words appear at your", "cursor as you say them,", "in whatever app you're in."]),
        ("grey", "Click again", ["It goes grey at once. The last", "word is finished in a moment.", "⌘Z undoes it, like typing."]),
    ], "Step 1: click where you want to write, then click the grey circle; it turns red when listening. Step 2: talk; your words appear at your cursor as you say them. Step 3: click again; it goes grey at once.")
