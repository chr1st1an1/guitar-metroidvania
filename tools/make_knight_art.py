"""Prepares the Metronome Knight art (PixelLab) for Godot.

Source: godot/assets/knight_src/ (ignored by Godot, .gdignore)
  idle_east.png, idle_west.png         static idle poses
  blocking/{east,west}/*.png           the shield coming up when it blocks a hit
  walking/{east,west}/*.png            walk cycle
  attack/{east,west}/*.png             wind-up, then the sword swing from the "strike" frame on
  down/{east,west}/*.png               without the shield: stagger, then falling over (death) — old model
  down_walking/, down_attack/ {east,west}/*.png   walk and attack without the shield
  (optional, not in use: jumping/, down_jumping/ — the leap at the hero)

The strike frame of an attack set is the one that adds the most pixels to its first frame (the swing arc).

The helmet's metronome (a rod with a red bulb) is drawn into every frame. The game swings its own
rod on the beat instead, so this script cuts the drawn one out of each frame and records where it
was attached and at what angle it stood. Frames where the rod cannot be told apart from the
sword's flames keep the drawn rod and get no swinging one.

Writes:
  godot/assets/knight/<set>/<dir>/frame_NNN.png   frames without the drawn metronome
  godot/assets/knight/metronome.png               the rod (cut from the first walk frame), base at the bottom centre
  godot/scripts/data/knight_art.gd                KnightArt: per set and direction the frame paths,
                                                  centre x, foot line and metronome anchors

    python3 tools/make_knight_art.py
"""
import glob
import math
import os
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'godot/assets/knight_src')
OUT = os.path.join(ROOT, 'godot/assets/knight')
DATA = os.path.join(ROOT, 'godot/scripts/data/knight_art.gd')
DIRS = ('east', 'west')


def opaque(im):
    px = im.load()
    w, h = im.size
    return {(x, y) for x in range(w) for y in range(h) if px[x, y][3] > 100}


def erode(m, r):
    return {(x, y) for (x, y) in m
            if all((x + dx, y + dy) in m for dx in range(-r, r + 1) for dy in range(-r, r + 1))}


def dilate(m, r):
    return {(x + dx, y + dy) for (x, y) in m for dx in range(-r, r + 1) for dy in range(-r, r + 1)}


def components(s):
    s = set(s)
    out = []
    while s:
        p = s.pop()
        stack, comp = [p], {p}
        while stack:
            x, y = stack.pop()
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    q = (x + dx, y + dy)
                    if q in s:
                        s.remove(q)
                        comp.add(q)
                        stack.append(q)
        out.append(comp)
    return out


def is_bulb_red(p):
    return p[0] > 200 and p[1] < 90 and p[2] < 40


def is_tip_ember(p):
    """The glowing orange tip of the new model's helmet needle (idle and walking)."""
    return p[3] > 100 and p[0] > 180 and 60 < p[1] < 200 and p[2] < 110


def is_flame_yellow(p):
    return p[0] > 240 and p[1] > 150


def find_metronome(im, bulb=is_bulb_red):
    """(pixels of the drawn rod and bulb, anchor (x, y, angle)) or (empty set, None).

    The rod and bulb are a thin protrusion of the silhouette: what a 7x7 morphological opening
    removes. Of those protrusions the metronome is the one with the red bulb, high on the figure,
    and not part of the flaming sword (little yellow)."""
    px = im.load()
    a = opaque(im)
    body = dilate(erode(a, 3), 3) & a
    top = min(y for _, y in a)
    bottom = max(y for _, y in a)
    best = None
    for comp in components(a - body):
        reds = [p for p in comp if bulb(px[p])]
        if not reds or len(comp) > 90:
            continue
        if bulb is is_bulb_red and sum(1 for p in comp if is_flame_yellow(px[p])) > 0.15 * len(comp):
            continue
        cy = sum(y for _, y in comp) / len(comp)
        if cy > top + 0.35 * (bottom - top):
            continue
        # The rod grows out of the helmet: it must touch the body (flying embers do not).
        near = dilate(body, 1)
        if not any(p in near for p in comp):
            continue
        if max(y for p in comp if p in near for y in [p[1]]) > top + 0.3 * (bottom - top):
            continue
        if best is None or cy < best[0]:
            best = (cy, comp, reds)
    if best is None:
        return set(), None
    _, comp, reds = best
    near = dilate(body, 1)
    base = [p for p in comp if p in near]
    bx = sum(x for x, _ in base) / len(base)
    by = sum(y for _, y in base) / len(base)
    rx = sum(x for x, _ in reds) / len(reds)
    ry = sum(y for _, y in reds) / len(reds)
    # Angle from straight up, clockwise (Godot rotation).
    angle = math.atan2(rx - bx, by - ry)
    return comp, (round(bx, 1), round(by + 0.5, 1), round(angle, 3))


def foot_line(images):
    """The first frame stands on the floor: its lowest pixel is the foot line of the whole set
    (later frames may dip lower, e.g. the sword of the knight lying down)."""
    return max(y for _, y in opaque(images[0])) + 1


# Sets drawn with the new knight model (needle with a glowing orange tip); the rest still use the
# old model (rod with a red bulb) and its rod, kept as knight_src/legacy_metronome.png.
NEW_MODEL_SETS = ('idle', 'walking', 'blocking', 'attack', 'down_walking', 'down_attack')


def bulb_for(name):
    return is_tip_ember if name.split('/')[0] in NEW_MODEL_SETS else is_bulb_red


def process(name, files):
    """Cuts the metronome out of each frame; returns the set's data for KnightArt."""
    images = [Image.open(f).convert('RGBA') for f in files]
    w, h = images[0].size
    out_dir = os.path.join(OUT, name)
    os.makedirs(out_dir, exist_ok=True)
    for old in glob.glob(os.path.join(out_dir, '*.png')):
        os.remove(old)
    paths, anchors = [], []
    for i, im in enumerate(images):
        comp, anchor = find_metronome(im, bulb_for(name))
        clean = im.copy()
        px = clean.load()
        for p in comp:
            px[p] = (0, 0, 0, 0)
        file = 'frame_%03d.png' % i
        clean.save(os.path.join(out_dir, file))
        paths.append('res://assets/knight/%s/%s' % (name, file))
        anchors.append(anchor)
    # Strike frame: the one that adds the most pixels to the first frame (the swing arc / sword out).
    first = opaque(images[0])
    added = [len(opaque(im) - first) for im in images]
    strike = max(range(len(added)), key=lambda i: added[i])
    return {'paths': paths, 'size': (w, h), 'centre_x': w / 2, 'foot': foot_line(images), 'anchors': anchors,
            'strike': strike}


def gd_value(v):
    if v is None:
        return 'null'
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, (tuple, list)) and len(v) == 3 and all(isinstance(n, (int, float)) for n in v):
        return 'Vector3(%s, %s, %s)' % v
    if isinstance(v, (tuple, list)):
        return '[%s]' % ', '.join(gd_value(x) for x in v)
    return repr(v)


def main():
    sets = {}
    for d in DIRS:
        for s in ('walking', 'blocking', 'jumping', 'attack', 'down', 'down_walking', 'down_attack', 'down_jumping'):
            files = sorted(glob.glob(os.path.join(SRC, s, d, '*.png')))
            if files:
                sets['%s/%s' % (s, d)] = process('%s/%s' % (s, d), files)
        for s in ('idle', 'blocking'):
            pose = os.path.join(SRC, '%s_%s.png' % (s, d))
            if os.path.exists(pose) and '%s/%s' % (s, d) not in sets:
                sets['%s/%s' % (s, d)] = process('%s/%s' % (s, d), [pose])

    # Line the static poses up with the walk cycle: same metronome base relative to the centre.
    for d in DIRS:
        walk = sets.get('walking/%s' % d)
        for s in ('idle',):
            pose = sets.get('%s/%s' % (s, d))
            if pose and walk and pose['anchors'][0] and walk['anchors'][0]:
                pose['centre_x'] = pose['anchors'][0][0] - (walk['anchors'][0][0] - walk['centre_x'])

    # The swinging rod: cut from the first walk frame (upright), base at the bottom centre.
    first = sorted(glob.glob(os.path.join(SRC, 'walking', 'east', '*.png')))[0]
    im = Image.open(first).convert('RGBA')
    comp, _ = find_metronome(im, is_tip_ember)
    xs = [x for x, _ in comp]
    ys = [y for _, y in comp]
    rod = Image.new('RGBA', (max(xs) - min(xs) + 1, max(ys) - min(ys) + 1))
    src, dst = im.load(), rod.load()
    for x, y in comp:
        dst[x - min(xs), y - min(ys)] = src[x, y]
    rod.save(os.path.join(OUT, 'metronome.png'))
    legacy = os.path.join(SRC, 'legacy_metronome.png')
    if os.path.exists(legacy):
        Image.open(legacy).save(os.path.join(OUT, 'metronome_legacy.png'))

    lines = [
        '@tool',
        'class_name KnightArt',
        '## Generated by tools/make_knight_art.py — do not edit by hand.',
        '## Per set ("idle" | "blocking" | "walking" | "jumping" | "attack" | "down" and "down_walking" |',
        '## "down_attack" | "down_jumping", the same without the shield) and direction ("east" | "west"):',
        '## paths of the frames, centre_x and foot (frame pixels the knight stands on), strike (first frame',
        '## of the sword swing in attack sets),',
        '## anchors[i] = Vector3(x, y, rest angle) of the metronome base in frame i, or null.',
        '',
        '## The swinging rod of the new model (sets in NEW_MODEL_SETS) and of the old one (all others).',
        'const METRONOME := "res://assets/knight/metronome.png"',
        'const METRONOME_LEGACY := "res://assets/knight/metronome_legacy.png"',
        'const NEW_MODEL_SETS := %s' % gd_value(list(NEW_MODEL_SETS)).replace("'", '"'),
        '',
        'const SETS := {',
    ]
    for key in sorted(sets):
        v = sets[key]
        lines.append('\t"%s": {' % key)
        lines.append('\t\t"centre_x": %s, "foot": %s, "strike": %s,' % (v['centre_x'], v['foot'], v['strike']))
        lines.append('\t\t"paths": %s,' % gd_value(v['paths']))
        lines.append('\t\t"anchors": %s,' % gd_value(v['anchors']))
        lines.append('\t},')
    lines.append('}')
    with open(DATA, 'w') as f:
        f.write('\n'.join(lines) + '\n')
    for key in sorted(sets):
        a = sets[key]['anchors']
        print('%-14s %d frames, metronome found in %d' % (key, len(a), sum(1 for x in a if x)))


if __name__ == '__main__':
    main()
