"""Cuts the painted portal out of the Beginning background.

Writes godot/assets/portal/portal.png (the portal as a sprite for the arrival sequence) and
godot/assets/portal/beginning_no_portal.png (the background with the portal painted over: sky rows
taken DX pixels further right, the cliff top reflected leftwards). Run from the repo root:

    python3 tools/make_portal_art.py [src out_bg out_portal debug_png DX]
"""
import colorsys, sys
from PIL import Image
args = sys.argv[1:] or ['public/assets/Beginning_back_ground.png', 'godot/assets/portal/beginning_no_portal.png',
                        'godot/assets/portal/portal.png', '']
src, out_bg, out_portal, out_dbg = args[:4]
# Portal ellipse in the 344x192 art (centre, radii incl. the lightning around it).
im = Image.open(src).convert('RGBA'); W, H = im.size; px = im.load()
CX, CY, RX, RY = 57, 88, 36, 42
def portalish(p):
    r, g, b = [c / 255 for c in p[:3]]
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    hue = h * 360
    if v > 0.6 and s > 0.4 and (hue < 60 or hue > 250): return True   # yellow/orange/violet glow
    if 255 <= hue <= 300 and s > 0.55 and v > 0.4: return True        # violet swirl
    return False
PORTAL_BOTTOM = 125
mask = set()
for y in range(H):
    for x in range(W):
        if ((x - CX) / RX) ** 2 + ((y - CY) / RY) ** 2 <= 1 and portalish(px[x, y]):
            mask.add((x, y))
# fill holes inside the swirl ring (dark violet centre): everything inside a tighter ellipse
for y in range(H):
    for x in range(W):
        if ((x - CX) / 19) ** 2 + ((y - CY) / 31) ** 2 <= 1:
            mask.add((x, y))
for y in range(112, 132):
    for x in range(30, 86):
        r, g, b = [c / 255 for c in px[x, y][:3]]
        h, s_, v = colorsys.rgb_to_hsv(r, g, b)
        if 250 <= h * 360 <= 310 and s_ > 0.45 and v > 0.35:
            mask.add((x, y))
# dilate 1
mask |= {(x + dx, y + dy) for (x, y) in mask for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
mask = {(x, y) for (x, y) in mask if 0 <= x < W and 0 <= y < H}
# portal sprite = masked pixels
xs = [m[0] for m in mask]; ys = [m[1] for m in mask]
x0, y0, x1, y1 = min(xs), min(ys), max(xs) + 1, max(ys) + 1
portal = Image.new('RGBA', (x1 - x0, y1 - y0))
pp = portal.load()
for (x, y) in mask:
    if y < PORTAL_BOTTOM:
        pp[x - x0, y - y0] = px[x, y]
portal = portal.crop(portal.getbbox())
portal.save(out_portal)
print('portal bbox', (x0, y0, x1, y1))
# inpaint: sky/horizon transplanted from the same rows further right (DX); cliff top reflected leftwards
bg = im.copy(); bp = bg.load()
FLOOR_Y = 117
DX = int(args[4]) if len(args) > 4 else 95
for (x, y) in mask:
    if y < FLOOR_Y:
        bp[x, y] = px[x + DX, y]
for y in range(FLOOR_Y, H):
    row = [x for x in range(W) if (x, y) in mask]
    if not row: continue
    left = min(row); avail = max(1, left - 4)
    for x in row:
        bp[x, y] = px[left - 1 - ((x - left) % avail), y]
bg.save(out_bg)
if out_dbg:
    dbg = Image.new('RGBA', (W * 2 + 4, H), (255, 0, 255, 255)); dbg.paste(im, (0, 0)); dbg.paste(bg, (W + 4, 0))
    dbg.crop((0, 0, 2 * W + 4, H)).resize(((2 * W + 4) * 2, H * 2), Image.NEAREST).save(out_dbg)
