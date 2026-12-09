"""Generates ALL original pixel art for Velocity Rush Role 1 (tiles, backgrounds, logo, icons, avatars).
Everything here is drawn procedurally -> original work, CC0 for the team."""
import math, random, os, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from pixelfont import G as FONT

ROOT = sys.argv[1]
T = 32  # tile size (px)

def hx(h, a=255):
    h = h.lstrip('#'); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)

PAL = dict(navy='#0B1030', indigo='#1A1F4D', panel='#2A3170', blue='#2E8BFF', cyan='#3FE0FF',
           gold='#FFC93C', orange='#FF7A1A', magenta='#FF3E8A', green='#3DDC6B', red='#FF4B4B',
           white='#F4F6FF', muted='#9AA3D6')
C = {k: hx(v) for k, v in PAL.items()}

# ---------- tile colours ----------
GRASS_L, GRASS, GRASS_D = hx('#7CF27A'), hx('#3DDC6B'), hx('#1E9E4A')
DIRT_L, DIRT, DIRT_D, DIRT_DD = hx('#D98A45'), hx('#B5652E'), hx('#8A4421'), hx('#5E2B14')
STONE_L, STONE, STONE_D, STONE_DD = hx('#9FB0D9'), hx('#6F7FB3'), hx('#4A5687'), hx('#2C3461')
WOOD_L, WOOD, WOOD_D = hx('#E8B370'), hx('#C27F3A'), hx('#7A4A1E')

def px(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)

def rect(img, x0, y0, x1, y1, c):  # inclusive
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px(img, x, y, c)

def dirt_fill(img, ox, oy, rng):
    rect(img, ox, oy, ox + T - 1, oy + T - 1, DIRT)
    # original diagonal stripe band pattern (not a checkerboard)
    for y in range(T):
        for x in range(T):
            if ((x + y) // 8) % 2 == 0:
                px(img, ox + x, oy + y, DIRT_L if (x + y) % 8 < 2 else DIRT)
            else:
                px(img, ox + x, oy + y, DIRT_D if (x + y) % 8 < 2 else DIRT)
    for _ in range(5):  # pebbles
        x, y = rng.randrange(2, T - 3), rng.randrange(2, T - 3)
        rect(img, ox + x, oy + y, ox + x + 1, oy + y + 1, DIRT_DD)
        px(img, ox + x, oy + y, DIRT_L)

def stone_fill(img, ox, oy, rng):
    rect(img, ox, oy, ox + T - 1, oy + T - 1, STONE)
    for row in range(4):
        y0 = row * 8
        off = 0 if row % 2 == 0 else 8
        for y in range(y0, y0 + 8):
            for x in range(T):
                if y == y0 + 7 or (x + off) % 16 == 15:
                    px(img, ox + x, oy + y, STONE_DD)
                elif y == y0 or (x + off) % 16 == 0:
                    px(img, ox + x, oy + y, STONE_L)
    for _ in range(3):
        x, y = rng.randrange(2, T - 2), rng.randrange(2, T - 2)
        px(img, ox + x, oy + y, STONE_D)

def grass_cap(img, ox, oy, left_open, right_open, rng):
    for x in range(T):
        h = 7 + (1 if (x * 7) % 5 == 0 else 0)
        for y in range(h):
            col = GRASS
            if y == 0: col = GRASS_L
            elif y >= h - 2: col = GRASS_D
            px(img, ox + x, oy + y, col)
        # blades
        if x % 4 == 1:
            px(img, ox + x, oy + h, GRASS_D)
    for x in range(1, T, 6):
        px(img, ox + x, oy + 2, GRASS_L)

def build_terrain_tile(img, ox, oy, mask, kind, rng):
    top, right, bottom, left = [(mask >> i) & 1 for i in range(4)]
    if kind == 'grass':
        dirt_fill(img, ox, oy, rng)
        edge_d = DIRT_DD
    else:
        stone_fill(img, ox, oy, rng)
        edge_d = STONE_DD
    if not bottom:
        rect(img, ox, oy + T - 3, ox + T - 1, oy + T - 1, edge_d)
    if not left:
        rect(img, ox, oy, ox + 2, oy + T - 1, edge_d)
    if not right:
        rect(img, ox + T - 3, oy, ox + T - 1, oy + T - 1, edge_d)
    if not top:
        if kind == 'grass':
            grass_cap(img, ox, oy, not left, not right, rng)
            if not left: rect(img, ox, oy, ox + 1, oy + 9, GRASS_D)
            if not right: rect(img, ox + T - 2, oy, ox + T - 1, oy + 9, GRASS_D)
        else:
            rect(img, ox, oy, ox + T - 1, oy + 3, STONE_L)
            rect(img, ox, oy + 4, ox + T - 1, oy + 4, STONE_DD)

def slope_tile(img, ox, oy, poly_fn, rng):
    """poly_fn(x) -> surface y (0..32) for column x. Fill dirt below, grass on surface."""
    tmp = Image.new('RGBA', (T, T), (0, 0, 0, 0))
    dirt_fill(tmp, 0, 0, rng)
    for x in range(T):
        s = int(round(poly_fn(x + 0.5)))
        for y in range(T):
            if y < s:
                tmp.putpixel((x, y), (0, 0, 0, 0))
            elif y < s + 7:
                d = y - s
                tmp.putpixel((x, y), GRASS_L if d == 0 else (GRASS_D if d >= 5 else GRASS))
    img.alpha_composite(tmp, (ox, oy))

def platform(img, ox, oy, part):
    rect(img, ox, oy + 2, ox + T - 1, oy + 13, WOOD)
    rect(img, ox, oy + 2, ox + T - 1, oy + 3, WOOD_L)
    rect(img, ox, oy + 12, ox + T - 1, oy + 13, WOOD_D)
    for x in range(0, T, 8):
        rect(img, ox + x, oy + 4, ox + x, oy + 11, WOOD_D)
    rect(img, ox, oy, ox + T - 1, oy + 1, GRASS)
    if part == 'L': rect(img, ox, oy, ox + 2, oy + 13, WOOD_D)
    if part == 'R': rect(img, ox + T - 3, oy, ox + T - 1, oy + 13, WOOD_D)
    # support post in the middle piece
    if part == 'M':
        rect(img, ox + 14, oy + 14, ox + 17, oy + 21, WOOD_D)

def metal_block(img, ox, oy):
    rect(img, ox, oy, ox + T - 1, oy + T - 1, hx('#8FA3C7'))
    rect(img, ox, oy, ox + T - 1, oy + 1, hx('#DDE6FF'))
    rect(img, ox, oy + T - 2, ox + T - 1, oy + T - 1, hx('#4A5A80'))
    rect(img, ox, oy, ox + 1, oy + T - 1, hx('#C4D2F0'))
    rect(img, ox + T - 2, oy, ox + T - 1, oy + T - 1, hx('#4A5A80'))
    for (x, y) in [(5, 5), (26, 5), (5, 26), (26, 26)]:
        rect(img, ox + x - 1, oy + y - 1, ox + x, oy + y, hx('#4A5A80'))

def boost_pad(img, ox, oy, t=0):
    rect(img, ox, oy, ox + T - 1, oy + T - 1, hx('#2A3170'))
    rect(img, ox, oy, ox + T - 1, oy + 2, C['cyan'])
    for i in range(3):
        bx = ox + 4 + i * 9
        for k in range(6):
            px(img, bx + k, oy + 10 + k, C['gold']); px(img, bx + k, oy + 22 - k, C['gold'])
            px(img, bx + k + 1, oy + 10 + k, C['orange']); px(img, bx + k + 1, oy + 22 - k, C['orange'])
    rect(img, ox, oy + T - 2, ox + T - 1, oy + T - 1, C['navy'])

def spikes(img, ox, oy, up=True):
    base = hx('#5B6378'); hi = hx('#E4E9F5'); mid = hx('#A9B3CC')
    if up:
        rect(img, ox, oy + T - 6, ox + T - 1, oy + T - 1, base)
        for s in range(4):
            cx = ox + 4 + s * 8
            for k in range(14):
                w = (14 - k) * 4 // 14
                for d in range(-w, w + 1):
                    px(img, cx + d, oy + T - 7 - k + 1, hi if d < 0 else mid)
    else:
        rect(img, ox, oy, ox + T - 1, oy + 5, base)
        for s in range(4):
            cx = ox + 4 + s * 8
            for k in range(14):
                w = (14 - k) * 4 // 14
                for d in range(-w, w + 1):
                    px(img, cx + d, oy + 6 + k, hi if d < 0 else mid)

def lava(img, ox, oy, surface, rng):
    for y in range(T):
        for x in range(T):
            v = 0.5 + 0.5 * math.sin((x * 0.4) + (y * 0.25)) * math.cos(y * 0.3 - x * 0.1)
            col = hx('#FF7A1A') if v > 0.55 else hx('#E0401A')
            if v > 0.85: col = hx('#FFC93C')
            px(img, ox + x, oy + y, col)
    if surface:
        for x in range(T):
            h = 8 + int(2 * math.sin(x * 0.5))
            for y in range(h):
                px(img, ox + x, oy + y, (0, 0, 0, 0))
            px(img, ox + x, oy + h, hx('#FFE08A')); px(img, ox + x, oy + h + 1, hx('#FFC93C'))

def deco(img, ox, oy, kind, rng):
    d = ImageDraw.Draw(img)
    if kind in ('flower_r', 'flower_y'):
        petal = C['magenta'] if kind == 'flower_r' else C['gold']
        rect(img, ox + 15, oy + 18, ox + 16, oy + 31, GRASS_D)
        rect(img, ox + 17, oy + 24, ox + 20, oy + 25, GRASS)
        for (dx, dy) in [(-3, 0), (3, 0), (0, -3), (0, 3)]:
            rect(img, ox + 15 + dx - 1, oy + 14 + dy - 1, ox + 16 + dx + 1, oy + 15 + dy + 1, petal)
        rect(img, ox + 14, oy + 13, ox + 17, oy + 16, C['white'])
    elif kind == 'bush':
        for (cx, cy, r) in [(9, 22, 8), (22, 21, 9), (16, 15, 9)]:
            d.ellipse([ox + cx - r, oy + cy - r, ox + cx + r, oy + cy + r], fill=GRASS_D)
        for (cx, cy, r) in [(9, 21, 6), (22, 20, 7), (16, 14, 7)]:
            d.ellipse([ox + cx - r, oy + cy - r, ox + cx + r, oy + cy + r], fill=GRASS)
        for (cx, cy) in [(13, 10), (20, 15), (7, 18)]:
            rect(img, ox + cx, oy + cy, ox + cx + 2, oy + cy + 1, GRASS_L)
        rect(img, ox + 1, oy + 29, ox + 30, oy + 31, GRASS_D)
    elif kind == 'rock':
        d.polygon([(ox + 4, oy + 31), (ox + 8, oy + 18), (ox + 16, oy + 13), (ox + 25, oy + 17), (ox + 29, oy + 31)], fill=STONE_D)
        d.polygon([(ox + 8, oy + 29), (ox + 10, oy + 19), (ox + 16, oy + 15), (ox + 23, oy + 19), (ox + 22, oy + 29)], fill=STONE)
        rect(img, ox + 12, oy + 18, ox + 15, oy + 19, STONE_L)
    elif kind == 'tallgrass':
        for i, x in enumerate(range(3, 30, 4)):
            hgt = 10 + (i * 5) % 9
            for k in range(hgt):
                px(img, ox + x + (k // 6 if i % 2 else -(k // 6)), oy + 31 - k, GRASS if k < hgt - 2 else GRASS_L)
                px(img, ox + x + 1, oy + 31 - k // 2, GRASS_D)
    elif kind == 'sign':
        rect(img, ox + 14, oy + 16, ox + 17, oy + 31, WOOD_D)
        d.polygon([(ox + 4, oy + 6), (ox + 22, oy + 6), (ox + 29, oy + 12), (ox + 22, oy + 18), (ox + 4, oy + 18)], fill=WOOD)
        d.polygon([(ox + 8, oy + 10), (ox + 18, oy + 10), (ox + 22, oy + 12), (ox + 18, oy + 14), (ox + 8, oy + 14)], fill=C['white'])
    elif kind == 'totem':
        cols = [C['orange'], C['blue'], C['magenta']]
        for i in range(3):
            y0 = oy + 2 + i * 10
            rect(img, ox + 9, y0, ox + 22, y0 + 9, cols[i])
            rect(img, ox + 9, y0, ox + 22, y0, C['white'])
            rect(img, ox + 12, y0 + 3, ox + 13, y0 + 4, C['navy']); rect(img, ox + 18, y0 + 3, ox + 19, y0 + 4, C['navy'])
            rect(img, ox + 13, y0 + 7, ox + 18, y0 + 7, C['navy'])
    elif kind == 'crystal':
        d.polygon([(ox + 16, oy + 4), (ox + 23, oy + 16), (ox + 16, oy + 31), (ox + 9, oy + 16)], fill=C['cyan'])
        d.polygon([(ox + 16, oy + 4), (ox + 16, oy + 31), (ox + 9, oy + 16)], fill=hx('#9AF3FF'))
        d.polygon([(ox + 24, oy + 18), (ox + 28, oy + 24), (ox + 24, oy + 31), (ox + 20, oy + 24)], fill=C['blue'])
    elif kind == 'palm_top':
        rect(img, ox + 14, oy + 16, ox + 17, oy + 31, WOOD)
        for ang in [-160, -120, -60, -20, 200]:
            a = math.radians(ang)
            for k in range(16):
                x = ox + 16 + int(math.cos(a) * k); y = oy + 14 + int(math.sin(a) * k * 0.7) + (k * k) // 40
                rect(img, x - 1, y - 1, x + 1, y + 1, GRASS if k % 3 else GRASS_D)
        rect(img, ox + 13, oy + 13, ox + 18, oy + 17, hx('#7A4A1E'))
    elif kind == 'palm_trunk':
        for y in range(T):
            w = 2
            rect(img, ox + 14 - w, oy + y, ox + 17 + w - 2, oy + y, WOOD if (y // 4) % 2 else WOOD_D)
            px(img, ox + 13, oy + y, WOOD_L)
    elif kind == 'cloud_post':  # checkpoint post
        rect(img, ox + 15, oy + 8, ox + 16, oy + 31, hx('#C4D2F0'))
        d.ellipse([ox + 11, oy + 1, ox + 20, oy + 10], fill=C['blue'])
        d.ellipse([ox + 13, oy + 3, ox + 17, oy + 7], fill=C['cyan'])

def tileset_atlas():
    rng = random.Random(4)
    W, H = 8, 9
    img = Image.new('RGBA', (W * T, H * T), (0, 0, 0, 0))
    for terrain, kind in enumerate(['grass', 'stone']):
        for mask in range(16):
            col, row = mask % 8, terrain * 2 + mask // 8
            build_terrain_tile(img, col * T, row * T, mask, kind, rng)
    # row 4 platforms & special blocks
    platform(img, 0 * T, 4 * T, 'L'); platform(img, 1 * T, 4 * T, 'M'); platform(img, 2 * T, 4 * T, 'R')
    metal_block(img, 3 * T, 4 * T); boost_pad(img, 4 * T, 4 * T)
    # single floating grass block
    build_terrain_tile(img, 5 * T, 4 * T, 0, 'grass', rng)
    platform(img, 6 * T, 4 * T, 'S')
    deco(img, 7 * T, 4 * T, 'cloud_post', rng)
    # row 5 slopes (surface y as function of x)
    slope_tile(img, 0 * T, 5 * T, lambda x: T - x, rng)                 # 45 up-right
    slope_tile(img, 1 * T, 5 * T, lambda x: x, rng)                     # 45 up-left
    slope_tile(img, 2 * T, 5 * T, lambda x: T - x / 2, rng)             # 22.5 up-right low
    slope_tile(img, 3 * T, 5 * T, lambda x: T / 2 - x / 2, rng)         # 22.5 up-right high
    slope_tile(img, 4 * T, 5 * T, lambda x: x / 2, rng)                 # 22.5 up-left high
    slope_tile(img, 5 * T, 5 * T, lambda x: T / 2 + x / 2, rng)         # 22.5 up-left low
    # stone-ish slope fill blocks (dirt under slopes)
    dirt_fill(img, 6 * T, 5 * T, rng)
    build_terrain_tile(img, 7 * T, 5 * T, 0b1110, 'grass', rng)
    # row 6 hazards
    spikes(img, 0 * T, 6 * T, True); spikes(img, 1 * T, 6 * T, False)
    lava(img, 2 * T, 6 * T, True, rng); lava(img, 3 * T, 6 * T, False, rng)
    # row 7 decorations
    for i, k in enumerate(['flower_r', 'flower_y', 'bush', 'rock', 'tallgrass', 'sign', 'totem', 'crystal']):
        deco(img, i * T, 7 * T, k, rng)
    deco(img, 0, 8 * T, 'palm_top', rng); deco(img, T, 8 * T, 'palm_trunk', rng)
    img.save(os.path.join(ROOT, 'assets/tiles/velocity_tiles.png'))
    return img

# ---------- backgrounds (640x360, shown at 2x) ----------
def lerp(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(4))

def bg_sky():
    W, H = 640, 360
    img = Image.new('RGBA', (W, H))
    top, mid, bot = hx('#1A1F6B'), hx('#4A3FB0'), hx('#FF8A5C')
    bands = 14
    for y in range(H):
        t = y / H
        q = int(t * bands) / bands  # banded = retro look
        c = lerp(top, mid, q / 0.6) if q < 0.6 else lerp(mid, bot, (q - 0.6) / 0.4)
        for x in range(W):
            img.putpixel((x, y), c)
    d = ImageDraw.Draw(img)
    # sun with stripes
    cx, cy, r = 470, 200, 70
    for y in range(cy - r, cy + r):
        if y > cy + 10 and (y - cy) % 9 < 3:
            continue
        w = int(math.sqrt(max(0, r * r - (y - cy) ** 2)))
        col = lerp(hx('#FFE08A'), hx('#FF3E8A'), (y - (cy - r)) / (2 * r))
        d.line([(cx - w, y), (cx + w, y)], fill=col)
    rng = random.Random(7)
    for _ in range(70):
        x, y = rng.randrange(W), rng.randrange(150)
        img.putpixel((x, y), hx('#F4F6FF', rng.choice([120, 200, 255])))
    for (x, y, s) in [(80, 70, 1.0), (260, 40, 0.7), (560, 90, 0.8), (380, 120, 0.6)]:
        for (dx, dy, r) in [(0, 0, 14), (16, -6, 18), (36, 0, 14), (18, 6, 14)]:
            rr = int(r * s)
            d.ellipse([x + dx * s - rr, y + dy * s - rr // 2, x + dx * s + rr, y + dy * s + rr // 2], fill=hx('#F4F6FF', 220))
    img.save(os.path.join(ROOT, 'assets/art/backgrounds/bg_sky.png'))

def ridge(W, H, base, amp, freq, seed, col, col_hi):
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    rng = random.Random(seed)
    ph = [rng.random() * 6.28 for _ in range(3)]
    for x in range(W):
        # periodic over W so it tiles horizontally
        t = x / W * 2 * math.pi
        y = base + amp * (0.6 * math.sin(t * freq + ph[0]) + 0.3 * math.sin(t * freq * 2 + ph[1]) + 0.1 * math.sin(t * freq * 5 + ph[2]))
        y = int(y)
        for yy in range(max(0, y), H):
            img.putpixel((x, yy), col_hi if yy - y < 2 else col)
    return img

def bg_layers():
    m = ridge(640, 360, 200, 50, 3, 11, hx('#3A2F8A'), hx('#6C5CE0'))
    m.save(os.path.join(ROOT, 'assets/art/backgrounds/bg_mountains.png'))
    h = ridge(640, 360, 270, 25, 4, 5, hx('#1E7A4A'), hx('#3DDC6B'))
    # little palm silhouettes on hills
    d = ImageDraw.Draw(h)
    for x in range(30, 640, 110):
        ys = next(y for y in range(360) if h.getpixel((x, y))[3] > 0)
        d.line([(x, ys), (x + 3, ys - 30)], fill=hx('#145A36'), width=3)
        for a in [-150, -110, -60, -30]:
            r = math.radians(a)
            d.line([(x + 3, ys - 30), (x + 3 + 16 * math.cos(r), ys - 30 + 10 * math.sin(r) + 6)], fill=hx('#145A36'), width=3)
    h.save(os.path.join(ROOT, 'assets/art/backgrounds/bg_hills.png'))
    # menu speed-lines overlay
    s = Image.new('RGBA', (640, 360), (0, 0, 0, 0))
    d = ImageDraw.Draw(s); rng = random.Random(3)
    for _ in range(40):
        y = rng.randrange(360); x = rng.randrange(640); L = rng.randrange(30, 140)
        d.line([(x, y), (x + L, y)], fill=hx('#F4F6FF', rng.choice([40, 70, 110])), width=1)
    s.save(os.path.join(ROOT, 'assets/art/backgrounds/speed_lines.png'))

# ---------- text rendering with pixel font ----------
def text_bitmap(s, scale=1, spacing=1):
    w = sum(6 for _ in s) * scale
    img = Image.new('L', (max(1, w), 7 * scale), 0)
    x = 0
    for ch in s.upper():
        rows = FONT.get(ch, FONT['?'])
        for r, row in enumerate(rows):
            for c, b in enumerate(row):
                if b == '1':
                    for yy in range(scale):
                        for xx in range(scale):
                            img.putpixel((x + c * scale + xx, r * scale + yy), 255)
        x += 6 * scale
    return img

def logo():
    scale = 8
    t1 = text_bitmap('VELOCITY', scale)
    t2 = text_bitmap('RUSH', scale + 4)
    W = max(t1.width, t2.width) + 120
    H = t1.height + t2.height + 140
    img = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # slanted speed stripes behind
    for i, col in enumerate([C['magenta'], C['orange'], C['gold']]):
        y = 40 + i * 26
        d.polygon([(0, y + 110), (W - 40, y), (W, y), (60, y + 110)], fill=(col[0], col[1], col[2], 90))
    def stamp(bmp, ox, oy, grad):
        # outline (navy) 6px, drop shadow, gradient fill, highlight line
        mask = bmp
        for dx in range(-6, 7, 2):
            for dy in range(-6, 9, 2):
                img.paste(C['navy'], (ox + dx, oy + dy), mask)
        fill = Image.new('RGBA', bmp.size)
        for y in range(bmp.height):
            col = lerp(grad[0], grad[1], y / bmp.height)
            for x in range(bmp.width):
                fill.putpixel((x, y), col)
        img.paste(fill, (ox, oy), mask)
        hl = Image.new('RGBA', bmp.size, (255, 255, 255, 0))
        for y in range(scale // 2):
            for x in range(bmp.width):
                if bmp.getpixel((x, y)) or (y < bmp.height and False):
                    pass
        # top-row highlight per glyph pixel row 0
        hlmask = Image.new('L', bmp.size, 0)
        for y in range(bmp.height):
            if (y % (bmp.height // 7)) < 2:
                for x in range(bmp.width):
                    if bmp.getpixel((x, y)):
                        hlmask.putpixel((x, y), 140)
        img.paste((255, 255, 255, 255), (ox, oy), hlmask)
    ox1 = (W - t1.width) // 2
    stamp(t1, ox1, 20, (C['cyan'], C['blue']))
    ox2 = (W - t2.width) // 2
    stamp(t2, ox2, 20 + t1.height + 24, (C['gold'], C['orange']))
    # subtitle ribbon
    sub = text_bitmap('MULTIPLAYER', 3)
    rw, rh = sub.width + 40, sub.height + 16
    rx, ry = (W - rw) // 2, H - rh - 4
    d.rectangle([rx, ry, rx + rw, ry + rh], fill=C['magenta'], outline=C['navy'], width=4)
    img.paste(C['white'], (rx + 20, ry + 8), sub)
    # speed lines left
    for i in range(5):
        y = 60 + i * 30
        d.rectangle([4, y, 4 + 30 + (i % 3) * 14, y + 5], fill=C['white'])
    img.save(os.path.join(ROOT, 'assets/art/logo/velocity_rush_logo.png'))
    # small app-icon style mark (VR monogram)
    ic = Image.new('RGBA', (128, 128), (0, 0, 0, 0)); di = ImageDraw.Draw(ic)
    di.rounded_rectangle([4, 4, 123, 123], radius=24, fill=C['indigo'], outline=C['cyan'], width=6)
    vr = text_bitmap('VR', 6)
    ic.paste(C['gold'], ((128 - vr.width) // 2 + 3, (128 - vr.height) // 2 + 3), vr)
    ic.paste(C['white'], ((128 - vr.width) // 2, (128 - vr.height) // 2), vr)
    ic.save(os.path.join(ROOT, 'assets/art/logo/velocity_rush_icon.png'))

# ---------- icons (16x16 ascii -> 32x32) ----------
ICON_PAL = {'.': None, 'k': C['navy'], 'w': C['white'], 'y': C['gold'], 'o': C['orange'], 'b': C['blue'],
            'c': C['cyan'], 'm': C['magenta'], 'g': C['green'], 'r': C['red'], 'u': C['muted'], 'p': C['panel']}
ICONS = {
'ring': ["......kkkk......", "....kkyyyykk....", "...kyyoooowyk...", "..kyok....kwyk..", ".kyok......kyyk.",
         ".kyk........kyk.", "kyok........kyok", "kyok........kyok", "kyok........kyok", "kyok........kyok",
         ".kyk........kyk.", ".kyyk......koyk.", "..kyyk....koyk..", "...kyyyyyyyyk...", "....kkyyyykk....", "......kkkk......"],
'life': ["................", "..kkkk....kkkk..", ".kmmmmk..kmmmmk.", "kmwwmmmkkmmmmmmk", "kmwmmmmmmmmmmmmk", "kmmmmmmmmmmmmmmk",
         "kmmmmmmmmmmmmmmk", ".kmmmmmmmmmmmmk.", "..kmmmmmmmmmmk..", "...kmmmmmmmmk...", "....kmmmmmmk....", ".....kmmmmk.....",
         "......kmmk......", ".......kk.......", "................", "................"],
'speed': [".........kkkk...", "........kyyyk...", ".......kyyyk....", "......kyyyk.....", ".....kyyyk......", "....kyyyykkkk...",
          "...kyyyyyyyyk...", "..kkkkkyyyyk....", "......kyyyk.....", ".....kyyyk......", "....kyyok.......", "...kyook........",
          "..kyok..........", "..kok...........", "..kk............", "................"],
'timer': ["......kkkk......", ".....kwwwwk.....", "....kkkkkkkk....", "...kwwwwwwwwk...", "..kwwwwkwwwwwk..", ".kwwwwwkwwwwwwk.",
          ".kwwwwwkwwwwwwk.", ".kwwwwwkwwwwwwk.", ".kwwwwwkkkkwwwk.", ".kwwwwwwwwwwwwk.", ".kwwwwwwwwwwwwk.", "..kwwwwwwwwwwk..",
          "...kwwwwwwwwk...", "....kkkkkkkk....", "................", "................"],
'chat': ["................", ".kkkkkkkkkkkkkk.", "kccccccccccccccck"[:16], "kcwwwwwwwwwwwwck", "kcwkkwwkkwwkkwck", "kcwkkwwkkwwkkwck",
         "kcwwwwwwwwwwwwck", "kccccccccccccck.", ".kkkkcckkkkkkkk.", "....kcck........", "....kck.........", "....kk..........",
         "................", "................", "................", "................"],
'wifi': ["................", "....kkkkkkkk....", "..kkggggggggkk..", ".kgggkkkkkkgggk.", "kggkk......kkggk", ".kk..kkkkkk..kk.",
         "....kggggggk....", "...kggkkkkggk...", "....kk....kk....", "......kkkk......", ".....kggggk.....", "......kggk......",
         ".......kk.......", "................", "................", "................"],
'crown': ["................", "................", ".k.....kk.....k.", "kyk...kyyk...kyk", "kyyk.kyyyyk.kyyk", "kyyykyyyyyykyyyk",
          "kyyyyyyyyyyyyyyk", "kyyyyyymmyyyyyyk", "kyyyyyymmyyyyyyk", "kyyyyyyyyyyyyyyk", "kooooooooooooook", ".kkkkkkkkkkkkkk.",
          "................", "................", "................", "................"],
'check': ["................", "............kkk.", "...........kgggk", "..........kgggk.", ".........kgggk..", ".kkk....kgggk...",
          "kgggk..kgggk....", ".kgggkkgggk.....", "..kgggggggk.....", "...kgggggk......", "....kgggk.......", ".....kkk........",
          "................", "................", "................", "................"],
'cross': ["................", ".kkk.......kkk..", "krrrk.....krrrk.", ".krrrk...krrrk..", "..krrrk.krrrk...", "...krrrkrrrk....",
          "....krrrrrk.....", "...krrrkrrrk....", "..krrrk.krrrk...", ".krrrk...krrrk..", "krrrk.....krrrk.", ".kkk.......kkk..",
          "................", "................", "................", "................"],
'pause': ["................", "..kkkkk..kkkkk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..",
          "..kwwwk..kwwwk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..", "..kwwwk..kwwwk..",
          "..kkkkk..kkkkk..", "................", "................", "................"],
'gear': ["......kkkk......", "..kk..kwwk..kk..", ".kwwkkkwwkkkwwk.", ".kwwwwwwwwwwwwk.", "..kwwwkkkkwwwk..", "kkkwwk....kwwkkk",
         "kwwwk......kwwwk", "kwwwk......kwwwk", "kkkwwk....kwwkkk", "..kwwwkkkkwwwk..", ".kwwwwwwwwwwwwk.", ".kwwkkkwwkkkwwk.",
         "..kk..kwwk..kk..", "......kkkk......", "................", "................"],
'trophy': ["..kkkkkkkkkkkk..", "kkkyyyyyyyyyykkk", "kyky ywyyyyyykyk".replace(' ', 'y'), "kykyywyyyyyyykyk", ".kkyywyyyyyyykk.", "...kyyyyyyyyk...",
           "....kyyyyyyk....", ".....kyyyyk.....", "......kyyk......", "......kook......", ".....kooook.....", "....kkkkkkkk....",
           "....kmmmmmmk....", "....kkkkkkkk....", "................", "................"],
'flag': [".kk.............", ".kwkkkkkkkkkk...", ".kwkwkkwwkkwk...", ".kwkkwwkkwwkk...", ".kwkwkkwwkkwk...", ".kwkkwwkkwwkk...",
         ".kwkkkkkkkkkk...", ".kwk............", ".kwk............", ".kwk............", ".kwk............", ".kwk............",
         ".kwk............", ".kkk............", "................", "................"],
'user': ["......kkkk......", ".....kccccck....."[:16], "....kccccccck..."[:16], "....kccccccck...", "....kccccccck...", ".....kccccck....",
         "......kkkkk.....", "....kkbbbbbkk...", "...kbbbbbbbbbk..", "..kbbbbbbbbbbbk.", "..kbbbbbbbbbbbk.", "..kkkkkkkkkkkkk.",
         "................", "................", "................", "................"],
'play': ["................", "...kk...........", "...kwkk.........", "...kwwwkk.......", "...kwwwwwkk.....", "...kwwwwwwwkk...",
         "...kwwwwwwwwwk..", "...kwwwwwwwkk...", "...kwwwwwkk.....", "...kwwwkk.......", "...kwkk.........", "...kk...........",
         "................", "................", "................", "................"],
'exit': ["kkkkkkkkk.......", "kwwwwwwwk.......", "kwk....wk...k...", "kwk....wk...kk..", "kwk..kkkkkkkwkk.", "kwk..kwwwwwwwwwk",
         "kwk..kkkkkkkwkk.", "kwk....wk...kk..", "kwk....wk...k...", "kwwwwwwwk.......", "kkkkkkkkk.......", "................",
         "................", "................", "................", "................"],
'back': ["................", "......k.........", ".....kk.........", "....kwkkkkkkkk..", "...kwwwwwwwwwwk.", "..kwwwwwwwwwwwk.",
         "...kwwwwwwwwwwk.", "....kwkkkkkkkk..", ".....kk.........", "......k.........", "................", "................",
         "................", "................", "................", "................"],
'volume': ["................", ".......kk.......", "......kwk...k...", ".....kwwk....k..", "kkkkkwwwk.k...k.", "kwwwwwwwk..k..k.",
           "kwwwwwwwk..k..k.", "kwwwwwwwk..k..k.", "kkkkkwwwk.k...k.", ".....kwwk....k..", "......kwk...k...", ".......kk.......",
           "................", "................", "................", "................"],
'star': [".......kk.......", "......kyyk......", "......kyyk......", ".....kyyyyk.....", "kkkkkkyyyykkkkkk", "kyyyyyyyyyyyyyyk",
         ".kyyyyyyyyyyyyk.", "..kyyyyyyyyyyk..", "...kyyyyyyyyk...", "...kyyyykyyyk...", "..kyyyk..kyyyk..", "..kyyk....kyyk..",
         ".kkk........kkk.", "................", "................", "................"],
'host': ["................", ".kkkkkkkkkkkkkk.", ".kbbbbbbbbbbbbk.", ".kbkkkkkkkkkkbk.", ".kbkcccccccckbk.", ".kbkcccccccckbk.",
         ".kbkcccccccckbk.", ".kbkkkkkkkkkkbk.", ".kbbbbbbbbbbbbk.", ".kkkkkkkkkkkkkk.", "......kbbk......", "....kkkkkkkk....",
         "....kbbbbbbk....", "....kkkkkkkk....", "................", "................"],
'join': ["................", "......kkkk......", "....kkggggkk....", "...kggggggggk...", "..kgggwggwgggk..", "..kggggwwggggk..",
         "..kggwwwwwwggk..", "..kggggwwggggk..", "..kgggwggwgggk..", "...kggggggggk...", "....kkggggkk....", "......kkkk......",
         "................", "................", "................", "................"],
'robot': [".......kk.......", ".......kck......", "...kkkkkkkkkk...", "..kccccccccccck."[:16], "..kcwwkcckwwck..", "..kcwkkcckkwck..",
          "..kccccccccccck."[:16], "kkkccckkkkccckkk", "kckcccccccccckck", "kkkcckmmmmkcckkk", "..kccccccccccck."[:16], "...kkkkkkkkkk...",
          "................", "................", "................", "................"],
}

def icons():
    out = os.path.join(ROOT, 'assets/art/icons')
    for name, rows in ICONS.items():
        img = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
        for y, row in enumerate(rows[:16]):
            for x, ch in enumerate(row[:16].ljust(16, '.')):
                c = ICON_PAL.get(ch)
                if c: img.putpixel((x, y), c)
        img.resize((32, 32), Image.NEAREST).save(os.path.join(out, f'icon_{name}.png'))

# ---------- avatars: original racer helmet heads, one per player colour ----------
AVATAR = [
"................",
".....kkkkkk.....",
"...kkHHHHHHkk...",
"..kHHHHHHHHHHk..",
".kHHLHHHHHHHHHk.",
".kHLHHHHHHHHHHk.",
"kHHHHkkkkkkkkHHk",
"kHHHkvvvvvvvvkHk",
"kHHHkvwvvvvvvkHk",
"kHHHkvvvvvvvvkHk",
".kHHHkkkkkkkkHk.",
".kHHHHHHHHHHHHk.",
"..kDDDDHHDDDDk..",
"...kkDDDDDDkk...",
"....kkkkkkkk....",
"................"]
PLAYER_COLORS = [('blue', '#2E8BFF', '#1B5BB8', '#9CCBFF'), ('magenta', '#FF3E8A', '#B8215C', '#FFA3C8'),
                 ('green', '#3DDC6B', '#1E9E4A', '#A8F5BD'), ('gold', '#FFC93C', '#C98A10', '#FFE8A3')]

def avatars():
    for i, (name, base, dark, light) in enumerate(PLAYER_COLORS):
        img = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
        pal = {'k': C['navy'], 'H': hx(base), 'D': hx(dark), 'L': hx(light), 'v': C['cyan'], 'w': C['white']}
        for y, row in enumerate(AVATAR):
            for x, ch in enumerate(row):
                if ch in pal: img.putpixel((x, y), pal[ch])
        # speed stripe on helmet
        for x in range(4, 12):
            img.putpixel((x, 4), C['white'] if i != 3 else C['navy'])
        img.resize((64, 64), Image.NEAREST).save(os.path.join(ROOT, f'assets/art/avatars/avatar_{i + 1}_{name}.png'))

# ---------- UI textures: ring sprite for HUD pop & checker for focus ----------
def ui_bits():
    out = os.path.join(ROOT, 'assets/art')
    # vignette panel texture is done with StyleBoxFlat; we generate a small 'noise' for menu backdrop
    img = Image.new('RGBA', (64, 64), (0, 0, 0, 0))
    rng = random.Random(1)
    for _ in range(90):
        img.putpixel((rng.randrange(64), rng.randrange(64)), hx('#F4F6FF', rng.choice([18, 30, 45])))
    img.save(os.path.join(out, 'backgrounds/sparkle_tile.png'))

def palette_swatch():
    W, H = 960, 220
    img = Image.new('RGBA', (W, H), C['navy'])
    d = ImageDraw.Draw(img)
    keys = list(PAL.keys())
    w = W // len(keys)
    for i, k in enumerate(keys):
        d.rectangle([i * w + 6, 20, (i + 1) * w - 6, 140], fill=C[k], outline=C['white'] if k == 'navy' else None)
        lbl = text_bitmap(k.upper()[:7], 1)
        img.paste(C['white'], (i * w + 8, 152), lbl)
        lbl2 = text_bitmap(PAL[k][1:], 1)
        img.paste(C['muted'], (i * w + 8, 168), lbl2)
    img = img.resize((W * 2, H * 2), Image.NEAREST)
    img.save(os.path.join(ROOT, 'docs/design/color_palette.png'))

if __name__ == '__main__':
    tileset_atlas(); bg_sky(); bg_layers(); logo(); icons(); avatars(); ui_bits(); palette_swatch()
    print('art ok')
