"""Builds the external TileSet .tres, the DemoLevel layout (ASCII) and baked TileMapLayer data."""
import struct, base64, os, sys
ROOT = sys.argv[1]
T = 32
H = T // 2

FULL = [(-H, -H), (H, -H), (H, H), (-H, H)]
SIDE_NAMES = ['top_side', 'right_side', 'bottom_side', 'left_side']  # mask bit order

def cd(hazard=False, surface='grass', speed=1.0, dmg=0):
    return dict(is_hazard=hazard, surface_type=surface, speed_multiplier=speed, damage=dmg)

TILES = {}  # (x,y) -> dict(name, solid=[(poly, one_way)], hazard=[poly], terrain=(t, mask) or None, data)
def add(xy, name, solid=None, hazard=None, terrain=None, data=None):
    TILES[xy] = dict(name=name, solid=solid or [], hazard=hazard or [], terrain=terrain, data=data or cd(surface='none'))

for terr, surf in [(0, 'grass'), (1, 'stone')]:
    for mask in range(16):
        add((mask % 8, terr * 2 + mask // 8), f'{surf}_terrain_{mask}', solid=[(FULL, False)], terrain=(terr, mask), data=cd(surface=surf))

oneway = [(-H, -H), (H, -H), (H, -4), (-H, -4)]
add((0, 4), 'platform_left', solid=[(oneway, True)], data=cd(surface='wood'))
add((1, 4), 'platform_mid', solid=[(oneway, True)], data=cd(surface='wood'))
add((2, 4), 'platform_right', solid=[(oneway, True)], data=cd(surface='wood'))
add((3, 4), 'metal_block', solid=[(FULL, False)], data=cd(surface='metal', speed=1.1))
add((4, 4), 'boost_pad', solid=[(FULL, False)], data=cd(surface='boost', speed=1.6))
add((5, 4), 'grass_block_single', solid=[(FULL, False)], data=cd(surface='grass'))
add((6, 4), 'platform_single', solid=[(oneway, True)], data=cd(surface='wood'))
add((7, 4), 'checkpoint_post', data=cd(surface='checkpoint'))
add((0, 5), 'slope_45_up_right', solid=[([(-H, H), (H, -H), (H, H)], False)], data=cd(surface='grass'))
add((1, 5), 'slope_45_up_left', solid=[([(-H, -H), (H, H), (-H, H)], False)], data=cd(surface='grass'))
add((2, 5), 'slope_22_up_right_low', solid=[([(-H, H), (H, 0), (H, H)], False)], data=cd(surface='grass'))
add((3, 5), 'slope_22_up_right_high', solid=[([(-H, 0), (H, -H), (H, H), (-H, H)], False)], data=cd(surface='grass'))
add((4, 5), 'slope_22_up_left_high', solid=[([(-H, -H), (H, 0), (H, H), (-H, H)], False)], data=cd(surface='grass'))
add((5, 5), 'slope_22_up_left_low', solid=[([(-H, 0), (H, H), (-H, H)], False)], data=cd(surface='grass'))
add((6, 5), 'dirt_fill', solid=[(FULL, False)], data=cd(surface='dirt'))
add((7, 5), 'grass_ledge_alt', solid=[(FULL, False)], data=cd(surface='grass'))
add((0, 6), 'spikes_up', solid=[([(-H, -2), (H, -2), (H, H), (-H, H)], False)],
    hazard=[[(-15, -8), (15, -8), (15, H), (-15, H)]], data=cd(True, 'spikes', 1.0, 1))
add((1, 6), 'spikes_down', solid=[([(-H, -H), (H, -H), (H, 2), (-H, 2)], False)],
    hazard=[[(-15, -H), (15, -H), (15, 8), (-15, 8)]], data=cd(True, 'spikes', 1.0, 1))
add((2, 6), 'lava_surface', hazard=[[(-H, -6), (H, -6), (H, H), (-H, H)]], data=cd(True, 'lava', 0.5, 3))
add((3, 6), 'lava_fill', hazard=[FULL], data=cd(True, 'lava', 0.5, 3))
for i, k in enumerate(['flower_red', 'flower_yellow', 'bush', 'rock', 'tall_grass', 'sign_arrow', 'totem', 'crystal']):
    add((i, 7), 'deco_' + k, data=cd(surface='none'))
add((0, 8), 'deco_palm_top', data=cd(surface='none'))
add((1, 8), 'deco_palm_trunk', data=cd(surface='none'))

def fmt(v):
    if isinstance(v, bool): return 'true' if v else 'false'
    if isinstance(v, float): return repr(v)
    if isinstance(v, int): return str(v)
    return '"%s"' % v

def polystr(p):
    return 'PackedVector2Array(' + ', '.join(f'{x}, {y}' for x, y in p) + ')'

def write_tileset():
    L = ['[gd_resource type="TileSet" load_steps=3 format=3]', '',
         '[ext_resource type="Texture2D" path="res://assets/tiles/velocity_tiles.png" id="1_atlas"]', '',
         '[sub_resource type="TileSetAtlasSource" id="TileSetAtlasSource_velocity"]',
         'resource_name = "VelocityTiles"',
         'texture = ExtResource("1_atlas")',
         f'texture_region_size = Vector2i({T}, {T})']
    for (x, y) in sorted(TILES, key=lambda k: (k[1], k[0])):
        t = TILES[(x, y)]; p = f'{x}:{y}/0'
        L.append(f'{p} = 0')
        if t['terrain']:
            terr, mask = t['terrain']
            L.append(f'{p}/terrain_set = 0')
            L.append(f'{p}/terrain = {terr}')
            for bit, side in enumerate(SIDE_NAMES):
                if (mask >> bit) & 1:
                    L.append(f'{p}/terrains_peering_bit/{side} = {terr}')
        for i, (poly, ow) in enumerate(t['solid']):
            L.append(f'{p}/physics_layer_0/polygon_{i}/points = {polystr(poly)}')
            if ow: L.append(f'{p}/physics_layer_0/polygon_{i}/one_way = true')
        for i, poly in enumerate(t['hazard']):
            L.append(f'{p}/physics_layer_1/polygon_{i}/points = {polystr(poly)}')
        d = t['data']
        for i, k in enumerate(['is_hazard', 'surface_type', 'speed_multiplier', 'damage']):
            L.append(f'{p}/custom_data_{i} = {fmt(d[k])}')
    L += ['', '[resource]', 'resource_name = "VelocityRushTileSet"', f'tile_size = Vector2i({T}, {T})',
          'physics_layer_0/collision_layer = 1', 'physics_layer_0/collision_mask = 0',
          'physics_layer_1/collision_layer = 4', 'physics_layer_1/collision_mask = 0',
          'terrain_set_0/mode = 2',
          'terrain_set_0/terrain_0/name = "Grass Ground"', 'terrain_set_0/terrain_0/color = Color(0.239, 0.863, 0.42, 1)',
          'terrain_set_0/terrain_1/name = "Stone Ground"', 'terrain_set_0/terrain_1/color = Color(0.435, 0.498, 0.702, 1)',
          'custom_data_layer_0/name = "is_hazard"', 'custom_data_layer_0/type = 1',
          'custom_data_layer_1/name = "surface_type"', 'custom_data_layer_1/type = 4',
          'custom_data_layer_2/name = "speed_multiplier"', 'custom_data_layer_2/type = 3',
          'custom_data_layer_3/name = "damage"', 'custom_data_layer_3/type = 2',
          'sources/0 = SubResource("TileSetAtlasSource_velocity")', '']
    open(os.path.join(ROOT, 'assets/tiles/velocity_tileset.tres'), 'w').write('\n'.join(L))

# ---------------- level layout ----------------
W, HH = 160, 24
ground = [['.'] * W for _ in range(HH)]
deco = [['.'] * W for _ in range(HH)]
haz = [['.'] * W for _ in range(HH)]
SLOPES = set('/\\abcd')
tops = {}

def col(x, top, ch='G'):
    for y in range(top, HH): ground[y][x] = ch
    tops[x] = top

x = 0; cur = 17
def flat(n, ch='G'):
    global x
    for _ in range(n): col(x, cur, ch); x += 1
def gentle_up():
    global x, cur
    col(x, cur); ground[cur - 1][x] = 'a'; tops[x] = cur - 1; x += 1
    col(x, cur); ground[cur - 1][x] = 'b'; tops[x] = cur - 1; x += 1; cur -= 1
def gentle_down():
    global x, cur
    col(x, cur + 1); ground[cur][x] = 'c'; tops[x] = cur; x += 1
    col(x, cur + 1); ground[cur][x] = 'd'; tops[x] = cur; x += 1; cur += 1
def steep_up(n):
    global x, cur
    for _ in range(n): col(x, cur); ground[cur - 1][x] = '/'; tops[x] = cur - 1; x += 1; cur -= 1
def steep_down(n):
    global x, cur
    for _ in range(n): col(x, cur + 1); ground[cur][x] = '\\'; tops[x] = cur; x += 1; cur += 1
def pit(n):
    global x
    for _ in range(n):
        haz[HH - 2][x] = '~'; haz[HH - 1][x] = 'L'; x += 1

flat(14); gentle_up(); gentle_up(); flat(8); steep_up(2); flat(6); steep_down(2); flat(4)
pit(5); flat(10); gentle_down(); flat(6)
stone_start = x; flat(18, 'S'); stone_end = x
flat(6); steep_up(3); flat(5); gentle_down(); gentle_down(); flat(6); pit(6); flat(12); gentle_up(); flat(W - x - 2 if W - x - 2 > 0 else 0)
while x < W: flat(1)

# stone ruins ceiling with hanging spikes
for xx in range(stone_start + 4, stone_start + 14):
    ground[tops[stone_start] - 5][xx] = 'S'
    haz[tops[stone_start] - 4][xx] = 'v' if xx % 2 == 0 else '.'
# spikes on ground in stone section
for xx in (stone_start + 15, stone_start + 16):
    haz[tops[xx] - 1][xx] = '^'
for xx in (60, 61, 110, 111):
    if xx in tops and ground[tops[xx]][xx] == 'G': haz[tops[xx] - 1][xx] = '^'

# floating platforms
def plat(x0, y, n):
    ground[y][x0] = '['
    for i in range(1, n - 1): ground[y][x0 + i] = '='
    ground[y][x0 + n - 1] = ']'
plat(8, 13, 4); plat(40, 11, 5); plat(51, 13, 3); ground[12][56] = '-'; plat(88, 12, 4)
plat(118, 12, 6); ground[10][128] = '-'; ground[9][131] = '-'
for xx in range(44, 47): ground[7][xx] = 'M'
ground[8][100] = 'B'; ground[8][101] = 'B'
# boost pads embedded into ground top
for xx in (30, 31, 136, 137):
    if xx in tops and ground[tops[xx]][xx] == 'G': ground[tops[xx]][xx] = '>'

# decorations on flat tops
import random
rng = random.Random(9)
decos = 'frutoT'
for xx in range(W):
    top = tops.get(xx)
    if top is None or ground[top][xx] in SLOPES or ground[top][xx] in '>': continue
    if haz[top - 1][xx] != '.' or ground[top - 1][xx] != '.': continue
    if ground[top][xx] == 'S':
        if rng.random() < 0.12: deco[top - 1][xx] = 'C'
        continue
    r = rng.random()
    if xx in (3, 70, 140): deco[top - 1][xx] = 's'
    elif xx in (50, 120): deco[top - 1][xx] = 'k'
    elif r < 0.10 and top - 2 >= 0 and xx % 7 == 0: deco[top - 1][xx] = 'I'; deco[top - 2][xx] = 'P'
    elif r < 0.38: deco[top - 1][xx] = rng.choice(decos)

ATLAS = {'a': (2, 5), 'b': (3, 5), 'c': (4, 5), 'd': (5, 5), '/': (0, 5), '\\': (1, 5),
         '[': (0, 4), '=': (1, 4), ']': (2, 4), 'M': (3, 4), '>': (4, 4), 'B': (5, 4), '-': (6, 4),
         '^': (0, 6), 'v': (1, 6), '~': (2, 6), 'L': (3, 6),
         'f': (0, 7), 'y': (1, 7), 'u': (2, 7), 'o': (3, 7), 't': (4, 7), 's': (5, 7), 'T': (6, 7), 'C': (7, 7),
         'k': (7, 4), 'P': (0, 8), 'I': (1, 8), 'r': (1, 7)}

def terrain_mask(grid, x, y, ch):
    def conn(nx, ny):
        if nx < 0 or nx >= W or ny >= HH: return True
        if ny < 0: return False
        n = grid[ny][nx]
        return n == ch or (ch == 'G' and n in SLOPES | {'>'})
    m = 0
    for bit, (dx, dy) in enumerate([(0, -1), (1, 0), (0, 1), (-1, 0)]):
        if conn(x + dx, y + dy): m |= 1 << bit
    return m

def cells(grid):
    out = []
    for y in range(HH):
        for x in range(W):
            ch = grid[y][x]
            if ch == '.': continue
            if ch in 'GS':
                m = terrain_mask(grid, x, y, ch)
                t = 0 if ch == 'G' else 1
                out.append((x, y, m % 8, t * 2 + m // 8))
            else:
                ax, ay = ATLAS[ch]; out.append((x, y, ax, ay))
    return out

def encode(cs):
    b = struct.pack('<H', 0)
    for (x, y, ax, ay) in cs:
        b += struct.pack('<hhHHHH', x, y, 0, ax, ay, 0)
    return b

def packed(b):
    return 'PackedByteArray(' + ', '.join(str(v) for v in b) + ')'

def write_layout_gd(layers):
    L = ['## Auto-generated ASCII layout of the demo level (Role 1 - Rua\'a Saleh).',
         '## Used only as a FALLBACK: DemoLevel.tscn already contains the painted tiles.',
         '## Legend is documented in docs/TILESET_GUIDE.md.',
         'class_name DemoLevelLayout', 'extends RefCounted', '']
    for name, g in layers:
        L.append(f'const {name}: Array[String] = [')
        for row in g:
            L.append('\t"' + ''.join(row).replace('\\', '\\\\') + '",')
        L.append(']'); L.append('')
    open(os.path.join(ROOT, 'scripts/levels/demo_level_layout.gd'), 'w').write('\n'.join(L))

if __name__ == '__main__':
    write_tileset()
    data = {n: cells(g) for n, g in [('GROUND', ground), ('DECORATION', deco), ('HAZARDS', haz)]}
    write_layout_gd([('GROUND', ground), ('DECORATION', deco), ('HAZARDS', haz)])
    import json
    json.dump({k: packed(encode(v)) for k, v in data.items()}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tilemap_data.json'), 'w'))
    json.dump({k: v for k, v in data.items()}, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'tilemap_cells.json'), 'w'))
    for k, v in data.items(): print(k, len(v), 'cells')
    print('\n'.join(''.join(r) for r in ground))
