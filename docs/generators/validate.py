"""Static checks for the Role 1 contribution (no Godot binary available).
- every res:// path referenced in .tscn/.tres/.gd exists
- ExtResource/SubResource ids are defined; node parents exist
- every %UniqueName / $Path used by a scene's script exists in that scene with a compatible type
- GDScript: tabs-only indentation, balanced brackets, class_name references resolve
- TileSet: terrain peering bits only on terrain tiles, custom data present on every tile
- TileMapLayer data decodes and only references tiles that exist in the atlas
"""
import os, re, sys, struct, glob
ROOT = sys.argv[1]
errors, warnings = [], []
def rel(p): return os.path.relpath(p, ROOT)
def res_exists(path): return os.path.exists(os.path.join(ROOT, path[len('res://'):]))

files = [p for p in glob.glob(ROOT + '/**/*', recursive=True) if os.path.isfile(p)]
text_files = [p for p in files if p.endswith(('.tscn', '.tres', '.gd'))]

# ---------- res:// references ----------
for p in text_files:
    for m in re.finditer(r'res://[A-Za-z0-9_./-]+', open(p).read()):
        path = m.group(0).rstrip('.')
        if not res_exists(path):
            errors.append(f'{rel(p)}: missing file {path}')

# ---------- scene parsing ----------
BASES = {  # minimal class inheritance for type compatibility checks
    'Control': ['Control'], 'Label': ['Label', 'Control'], 'Button': ['Button', 'BaseButton', 'Control'],
    'CheckButton': ['CheckButton', 'Button', 'BaseButton', 'Control'], 'OptionButton': ['OptionButton', 'Button', 'BaseButton', 'Control'],
    'TextureRect': ['TextureRect', 'Control'], 'ColorRect': ['ColorRect', 'Control'], 'PanelContainer': ['PanelContainer', 'Container', 'Control'],
    'Panel': ['Panel', 'Control'], 'VBoxContainer': ['VBoxContainer', 'BoxContainer', 'Container', 'Control'],
    'HBoxContainer': ['HBoxContainer', 'BoxContainer', 'Container', 'Control'], 'GridContainer': ['GridContainer', 'Container', 'Control'],
    'HFlowContainer': ['HFlowContainer', 'FlowContainer', 'Container', 'Control'], 'ScrollContainer': ['ScrollContainer', 'Container', 'Control'],
    'LineEdit': ['LineEdit', 'Control'], 'HSlider': ['HSlider', 'Slider', 'Range', 'Control'], 'ProgressBar': ['ProgressBar', 'Range', 'Control'],
    'AnimationPlayer': ['AnimationPlayer', 'AnimationMixer', 'Node'], 'TileMapLayer': ['TileMapLayer', 'Node2D'], 'Node2D': ['Node2D'],
    'Camera2D': ['Camera2D', 'Node2D'], 'CanvasLayer': ['CanvasLayer'], 'Node': ['Node'], 'Parallax2D': ['Parallax2D', 'Node2D'],
    'Sprite2D': ['Sprite2D', 'Node2D'],
}
SCRIPT_CLASS = {}  # class_name -> (script path, base)
for p in glob.glob(ROOT + '/scripts/**/*.gd', recursive=True):
    src = open(p).read()
    m = re.search(r'^class_name (\w+)', src, re.M)
    b = re.search(r'^extends (\w+)', src, re.M)
    if m: SCRIPT_CLASS[m.group(1)] = (p, b.group(1) if b else None)

def class_chain(name):
    chain = []
    while name:
        chain.append(name)
        if name in SCRIPT_CLASS: name = SCRIPT_CLASS[name][1]
        else:
            chain += BASES.get(name, [])[1:]; break
    return chain

def parse_scene(path, depth=0):
    """returns dict nodepath -> {type, unique, script, instance_root?}"""
    src = open(path).read()
    ext = dict(re.findall(r'\[ext_resource type="(?:\w+)" path="([^"]+)" id="([^"]+)"\]', src)[i][::-1] for i in range(len(re.findall(r'\[ext_resource', src))))
    ext_types = {i: t for t, pth, i in re.findall(r'\[ext_resource type="(\w+)" path="([^"]+)" id="([^"]+)"\]', src)}
    subs = set(re.findall(r'\[sub_resource type="\w+" id="([^"]+)"\]', src))
    for i in re.findall(r'ExtResource\("([^"]+)"\)', src):
        if i not in ext: errors.append(f'{rel(path)}: undefined ExtResource {i}')
    for i in re.findall(r'SubResource\("([^"]+)"\)', src):
        if i not in subs: errors.append(f'{rel(path)}: undefined SubResource {i}')
    nodes = {}
    blocks = re.split(r'\n(?=\[)', src)
    for blk in blocks:
        m = re.match(r'\[node name="([^"]+)"(?: type="(\w+)")?(?: parent="([^"]*)")?(?: instance=ExtResource\("([^"]+)"\))?\]', blk)
        if not m: continue
        name, typ, parent, inst = m.groups()
        if parent is None: npath = '.'
        elif parent == '.': npath = name
        else: npath = parent + '/' + name
        if parent is not None and parent != '.' and parent not in nodes:
            errors.append(f'{rel(path)}: node {name} has unknown parent {parent}')
        unique = 'unique_name_in_owner = true' in blk
        sm = re.search(r'^script = ExtResource\("([^"]+)"\)', blk, re.M)
        script = ext.get(sm.group(1)) if sm else None
        if inst:
            sub_path = os.path.join(ROOT, ext[inst][len('res://'):])
            sub_nodes = parse_scene(sub_path, depth + 1)
            typ = sub_nodes['.']['type']; script = script or sub_nodes['.']['script']
        nodes[npath] = dict(type=typ, unique=unique, script=script, name=name)
    return nodes

def script_class(script_path):
    if not script_path: return None
    src = open(os.path.join(ROOT, script_path[len('res://'):])).read()
    m = re.search(r'^class_name (\w+)', src, re.M)
    return m.group(1) if m else None

scene_scripts = {}
for p in glob.glob(ROOT + '/scenes/**/*.tscn', recursive=True):
    nodes = parse_scene(p)
    root = nodes['.']
    # check script extends matches node type
    for npath, n in nodes.items():
        if n['script']:
            src = open(os.path.join(ROOT, n['script'][len('res://'):])).read()
            ext = re.search(r'^extends (\w+)', src, re.M).group(1)
            chain = class_chain(ext)
            base_native = [c for c in chain if c not in SCRIPT_CLASS][0] if [c for c in chain if c not in SCRIPT_CLASS] else ext
            if base_native not in BASES.get(n['type'], [n['type']]):
                errors.append(f'{rel(p)}: node {npath} ({n["type"]}) cannot use script extending {base_native}')
    # check script node references
    if root['script']:
        sp = os.path.join(ROOT, root['script'][len('res://'):])
        src = open(sp).read()
        uniques = {n['name']: n for n in nodes.values() if n['unique']}
        for m in re.finditer(r'@onready var \w+(?:: (\w+))? = (%|\$)([\w/]+)', src):
            typ, kind, ref = m.groups()
            if kind == '%':
                n = uniques.get(ref)
                if not n: errors.append(f'{rel(sp)}: %{ref} not found (unique) in {rel(p)}'); continue
            else:
                n = nodes.get(ref)
                if not n: errors.append(f'{rel(sp)}: ${ref} not found in {rel(p)}'); continue
            if typ:
                node_chain = class_chain(script_class(n['script'])) if n['script'] and script_class(n['script']) else []
                node_chain += BASES.get(n['type'], [n['type']])
                if typ not in node_chain:
                    errors.append(f'{rel(sp)}: {ref} typed {typ} but node is {n["type"]} / {node_chain[:2]}')
        for m in re.finditer(r'get_node_or_null\("(\w+)"\)', src):
            if m.group(1) not in nodes: warnings.append(f'{rel(sp)}: optional node {m.group(1)} not in {rel(p)}')
    # animation track paths
    src = open(p).read()
    for path_ in re.findall(r'tracks/\d+/path = NodePath\("([^":]+):', src):
        if path_ not in nodes: errors.append(f'{rel(p)}: animation track path {path_} not found')

# ---------- GDScript lint ----------
for p in glob.glob(ROOT + '/scripts/**/*.gd', recursive=True):
    src = open(p).read()
    for i, line in enumerate(src.split('\n'), 1):
        lead = line[:len(line) - len(line.lstrip())]
        if ' ' in lead and line.strip():
            errors.append(f'{rel(p)}:{i}: space indentation')
    code = re.sub(r'"(?:\\.|[^"\\])*"', '""', re.sub(r'#.*', '', src))
    for a, b in ['()', '[]', '{}']:
        if code.count(a) != code.count(b): errors.append(f'{rel(p)}: unbalanced {a}{b} ({code.count(a)} vs {code.count(b)})')
    for cls in set(re.findall(r'\b([A-Z][A-Za-z0-9]+)\.(?:new|[a-z_]+\(|[A-Z_]+\b)', code)):
        known = cls in SCRIPT_CLASS or cls in BASES or cls in (
            'Vector2', 'Vector2i', 'Color', 'Input', 'Engine', 'AudioServer', 'DisplayServer', 'TileMapLayer', 'Tween', 'TextureRect', 'Control',
            'RigidBody2D', 'Node', 'Time', 'OS', 'RegEx', 'ConfigFile', 'ResourceLoader', 'CircleShape2D', 'CollisionShape2D', 'Area2D',
            'PhysicsMaterial', 'AudioStreamPlayer', 'ColorRect', 'Button', 'ChatBubble', 'HORIZONTAL_ALIGNMENT_LEFT')
        if not known: warnings.append(f'{rel(p)}: unknown class reference {cls}')
    # signal emits must be declared
    declared = set(re.findall(r'^signal (\w+)', src, re.M))
    for s_ in re.findall(r'\b(\w+)\.emit\(', code):
        if s_ not in declared and not s_.startswith('_'):
            warnings.append(f'{rel(p)}: emits undeclared signal {s_}')

# ---------- TileSet ----------
ts = open(ROOT + '/assets/tiles/velocity_tileset.tres').read()
tiles = set(re.findall(r'^(\d+):(\d+)/0 = 0$', ts, re.M))
for x, y in tiles:
    for k in range(4):
        if f'{x}:{y}/0/custom_data_{k} =' not in ts: errors.append(f'tileset: tile {x}:{y} missing custom_data_{k}')
    if f'{x}:{y}/0/terrains_peering_bit' in ts and f'{x}:{y}/0/terrain_set = 0' not in ts:
        errors.append(f'tileset: tile {x}:{y} has peering bits without terrain_set')
from PIL import Image
aw, ah = Image.open(ROOT + '/assets/tiles/velocity_tiles.png').size
for x, y in tiles:
    if (int(x) + 1) * 32 > aw or (int(y) + 1) * 32 > ah: errors.append(f'tileset: tile {x}:{y} outside atlas')
terrain_tiles = len(re.findall(r'/0/terrain = ', ts))
stats = dict(tiles=len(tiles), terrain_tiles=terrain_tiles,
             polygons=len(re.findall(r'polygon_\d+/points', ts)), one_way=len(re.findall(r'one_way = true', ts)),
             hazard_polys=len(re.findall(r'physics_layer_1/polygon', ts)), peering_bits=len(re.findall(r'terrains_peering_bit', ts)))

# ---------- TileMapLayer data ----------
lvl = open(ROOT + '/scenes/levels/DemoLevel.tscn').read()
for name, data in re.findall(r'\[node name="(\w+)" type="TileMapLayer"[^\]]*\]\ntile_map_data = PackedByteArray\(([^)]*)\)', lvl):
    b = bytes(int(x) for x in data.split(','))
    if struct.unpack('<H', b[:2])[0] != 0 or (len(b) - 2) % 12: errors.append(f'level: {name} bad data header/size')
    n = 0
    for i in range(2, len(b), 12):
        x, y, s, ax, ay, alt = struct.unpack('<hhHHHH', b[i:i + 12])
        if (str(ax), str(ay)) not in tiles: errors.append(f'level: {name} uses missing tile {ax}:{ay}')
        n += 1
    stats[f'{name}_cells'] = n

print('STATS', stats)
print(f'{len(errors)} errors, {len(warnings)} warnings')
for e in errors: print('ERROR', e)
for w in warnings: print('WARN ', w)
