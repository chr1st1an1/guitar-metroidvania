#!/usr/bin/env python3
"""Comic-style combat words for Riff Abyss -> godot/assets/fx_text/<name>.png.

Each word is pixel lettering (Inter Black rendered without anti-aliasing), sheared to lean
forward, every letter bounced a little up/down and tilted, filled with a vertical gradient,
given a highlight, a thick dark outline and a drop shadow; the big ones sit on a jagged burst.
Art is drawn at 2x like the hero (the game shows it at scale 0.5).

    python3 tools/make_fx_text.py            # writes the PNGs and a preview sheet
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'godot', 'assets', 'fx_text')
FONT = '/usr/share/fonts/opentype/inter/Inter-Black.otf'

INK = (11, 10, 16, 255)        # outline
SHADOW = (40, 14, 22, 255)     # drop shadow

# Gradient stops top -> bottom per colour scheme.
SCHEMES = {
    'fire':   [(255, 236, 140), (255, 176, 46), (255, 122, 26), (196, 58, 18)],
    'purple': [(240, 214, 255), (197, 140, 240), (166, 91, 214), (98, 44, 150)],
    'blood':  [(255, 170, 150), (230, 70, 60), (170, 24, 40), (110, 12, 28)],
    'steel':  [(240, 244, 250), (182, 190, 206), (138, 147, 166), (82, 88, 104)],
    'gold':   [(255, 246, 190), (240, 206, 110), (181, 143, 69), (120, 86, 36)],
}
BURST = {'fire': (90, 22, 10), 'purple': (52, 20, 78), 'blood': (70, 8, 18), 'steel': (40, 44, 56), 'gold': (70, 48, 18)}

# name: (text, scheme, letter height in art px, burst behind?, style)
WORDS = {
    'on_beat':           ('ON-BEAT!', 'fire', 13, True, 'bounce'),
    'power_chord':       ('POWER CHORD!', 'purple', 14, True, 'bounce'),
    'miss':              ('MISS!', 'blood', 14, False, 'broken'),
    'too_fast':          ('TOO FAST!', 'blood', 13, False, 'smear'),
    'jammed':            ('JAMMED!', 'blood', 14, False, 'broken'),
    'blocked':           ('BLOCKED', 'steel', 13, False, 'flat'),
    'shield_broken':     ('SHIELD BROKEN!', 'purple', 13, True, 'broken'),
    'knight_down':       ('KNIGHT DOWN!', 'fire', 13, True, 'bounce'),
    'squashed':          ('SQUASHED!', 'fire', 13, False, 'bounce'),
    'wrecked':           ('WRECKED!', 'fire', 13, False, 'broken'),
    'slashed':           ('SLASHED!', 'blood', 14, False, 'slash'),
    'clang':             ('CLANG!', 'steel', 14, False, 'bounce'),
    'bitten':            ('BITTEN!', 'blood', 13, False, 'bounce'),
    'wiped_out':         ('WIPED OUT!', 'blood', 24, True, 'broken'),
    'barrier_shattered': ('BARRIER SHATTERED!', 'purple', 21, True, 'broken'),
    'checkpoint':        ('CHECKPOINT', 'purple', 13, False, 'flat'),
}

# HUD labels in the same style, smaller (shown at scale 0.5 like the combat words).
HUD_HEIGHT = 11
HUD_WORDS = {
    'hud_hp':          ('HP', 'blood', HUD_HEIGHT, False, 'flat'),
    'hud_gain':        ('GAIN', 'fire', HUD_HEIGHT, False, 'flat'),
    'hud_max':         ('MAX!', 'gold', HUD_HEIGHT, False, 'bounce'),
    'hud_combo':       ('COMBO', 'steel', HUD_HEIGHT, False, 'flat'),
    'hud_combo_gold':  ('COMBO', 'gold', HUD_HEIGHT, False, 'flat'),
    'hud_bpm':         ('BPM', 'steel', HUD_HEIGHT, False, 'flat'),
    'hud_world_1':     ('W1 FORGE OF STEEL', 'purple', HUD_HEIGHT, False, 'flat'),
    'hud_on_beat':     ('ON-BEAT!', 'fire', HUD_HEIGHT, False, 'bounce'),
    'hud_power_chord': ('POWER CHORD!', 'purple', HUD_HEIGHT, False, 'bounce'),
    'hud_early':       ('EARLY!', 'blood', HUD_HEIGHT, False, 'broken'),
    'hud_late':        ('LATE!', 'blood', HUD_HEIGHT, False, 'broken'),
}
# Single characters for numbers (combo count, BPM): hud_glyph_<scheme>_<char>.
HUD_GLYPHS = {'steel': '0123456789X', 'gold': '0123456789X'}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(stops, t):
    t = min(max(t, 0.0), 1.0) * (len(stops) - 1)
    i = min(int(t), len(stops) - 2)
    return lerp(stops[i], stops[i + 1], t - i)


def letter_mask(ch, height):
    """1-bit glyph of capital height `height`, cropped to its ink."""
    font = ImageFont.truetype(FONT, int(height * 1.38))
    img = Image.new('1', (height * 3, height * 3), 0)
    d = ImageDraw.Draw(img)
    d.fontmode = '1'
    d.text((height // 2, 0), ch, font=font, fill=1)
    box = img.getbbox()
    return img.crop(box) if box else Image.new('1', (max(2, height // 3), height), 0)


def word_mask(text, height, style, rng):
    """Letters placed one by one with comic jitter -> 'L' mask (255 = ink)."""
    pad = height
    glyphs = []
    for ch in text:
        if ch == ' ':
            glyphs.append(None)
            continue
        g = letter_mask(ch, height).convert('L')
        if style in ('bounce', 'broken', 'slash'):
            ang = rng.uniform(-9, 9) if style != 'slash' else rng.uniform(-4, 4)
            g = g.rotate(ang, resample=Image.NEAREST, expand=True)
        glyphs.append(g)
    w = sum((g.width if g else height // 2) + 1 for g in glyphs) + pad * 2
    h = height * 2 + pad * 2
    out = Image.new('L', (w, h), 0)
    x = pad
    for i, g in enumerate(glyphs):
        if g is None:
            x += height // 2
            continue
        dy = 0
        if style == 'bounce':
            dy = int(round(math.sin(i * 1.3) * height * 0.12))
        elif style == 'broken':
            dy = rng.choice((-2, -1, 0, 1, 2))
        out.paste(255, (x, pad + height // 2 + dy - g.height // 2 + height // 2 - height // 2), g)
        x += g.width + (0 if style == 'smear' else 1)
    # Forward lean: shift each row right the higher it is.
    lean = 0.22 if style != 'flat' else 0.12
    sheared = Image.new('L', (w + int(h * lean) + 2, h), 0)
    src, dst = out.load(), sheared.load()
    for y in range(h):
        s = int((h - y) * lean)
        for xx in range(w):
            if src[xx, y]:
                dst[xx + s, y] = 255
    box = sheared.getbbox()
    return sheared.crop(box)


def dilate(mask, r):
    m = mask.load()
    w, h = mask.size
    out = Image.new('L', (w + 2 * r, h + 2 * r), 0)
    o = out.load()
    pts = [(dx, dy) for dx in range(-r, r + 1) for dy in range(-r, r + 1) if dx * dx + dy * dy <= r * r + r]
    for y in range(h):
        for x in range(w):
            if m[x, y]:
                for dx, dy in pts:
                    o[x + r + dx, y + r + dy] = 255
    return out


def burst(w, h, color, rng):
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = w / 2, h / 2
    pts = []
    n = 18
    for i in range(n * 2):
        a = math.pi * 2 * i / (n * 2) + rng.uniform(-0.05, 0.05)
        k = (1.0 if i % 2 == 0 else 0.72) * rng.uniform(0.9, 1.05)
        pts.append((cx + math.cos(a) * (w / 2 - 1) * k, cy + math.sin(a) * (h / 2 - 1) * k))
    d.polygon(pts, fill=INK)
    inner = [(cx + (x - cx) * 0.9, cy + (y - cy) * 0.86) for x, y in pts]
    d.polygon(inner, fill=color + (255,))
    return img


def render(text, scheme, height, with_burst, style, seed):
    rng = random.Random(seed)
    stops = SCHEMES[scheme]
    mask = word_mask(text, height, style, rng)
    w, h = mask.size
    OUTLINE, SHADE, MARGIN = 2, 3, 2
    outline = dilate(mask, OUTLINE)
    W = outline.width + SHADE + MARGIN * 2
    H = outline.height + SHADE + MARGIN * 2
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ox, oy = MARGIN, MARGIN
    img.paste(SHADOW, (ox + SHADE, oy + SHADE), outline)
    img.paste(INK, (ox, oy), outline)
    # Gradient fill with a 1 px highlight on the top edge of every stroke.
    fill = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    fp, mp = fill.load(), mask.load()
    for y in range(h):
        base = gradient(stops, y / max(1, h - 1))
        for x in range(w):
            if not mp[x, y]:
                continue
            c = base
            if y == 0 or not mp[x, y - 1]:
                c = lerp(c, (255, 255, 255), 0.55)
            elif y + 1 < h and not mp[x, y + 1]:
                c = lerp(c, (0, 0, 0), 0.25)
            fp[x, y] = c + (255,)
    if style == 'slash':      # a dark diagonal cut through the letters
        for x in range(w):
            y = int(h * 0.75 - x * (h * 0.5) / w)
            for t in (0, 1):
                if 0 <= y + t < h and mp[x, y + t]:
                    fp[x, y + t] = INK
    if style == 'broken':     # a few chipped pixels
        for _ in range(w * h // 90):
            x, y = rng.randrange(w), rng.randrange(h)
            if mp[x, y]:
                fp[x, y] = lerp(stops[-1], (0, 0, 0), 0.4) + (255,)
    img.alpha_composite(fill, (ox + OUTLINE, oy + OUTLINE))
    if style == 'smear':      # speed lines trailing to the left
        lines = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        lp = lines.load()
        for k in range(5):
            y = MARGIN + OUTLINE + int(h * (0.15 + 0.17 * k))
            for x in range(0, int(W * 0.22) - k * 3):
                if y < H:
                    lp[x, y] = gradient(stops, 0.6) + (160,)
        lines.alpha_composite(img)
        img = lines
    if not with_burst:
        return img
    bw, bh = int(W * 1.12), int(H * 1.6)
    canvas = burst(bw, bh, BURST[scheme], rng)
    canvas.alpha_composite(img, ((bw - W) // 2, (bh - H) // 2))
    return canvas


def main():
    os.makedirs(OUT, exist_ok=True)
    made = []
    words = dict(WORDS)
    words.update(HUD_WORDS)
    for scheme, chars in HUD_GLYPHS.items():
        for ch in chars:
            words['hud_glyph_%s_%s' % (scheme, ch.lower())] = (ch, scheme, HUD_HEIGHT, False, 'flat')
    for i, (name, spec) in enumerate(words.items()):
        img = render(*spec, seed=100 + i)
        img.save(os.path.join(OUT, name + '.png'))
        made.append((name, img))
        print('%-18s %dx%d' % (name, img.width, img.height))
    # Preview sheet on the game's dark background, at 2x for viewing.
    cols, gap = 2, 10
    cw = max(m.width for _, m in made) + gap
    rows = (len(made) + cols - 1) // cols
    rh = [max(m.height for _, m in made[r * cols:(r + 1) * cols]) + gap for r in range(rows)]
    sheet = Image.new('RGBA', (cw * cols + gap, sum(rh) + gap), (24, 16, 24, 255))
    y = gap
    for r in range(rows):
        for c in range(cols):
            k = r * cols + c
            if k < len(made):
                m = made[k][1]
                sheet.alpha_composite(m, (gap + c * cw, y + (rh[r] - gap - m.height) // 2))
        y += rh[r]
    preview = os.environ.get('FX_PREVIEW')
    if preview:
        sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(preview)


if __name__ == '__main__':
    main()
