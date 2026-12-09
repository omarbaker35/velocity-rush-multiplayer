"""Tiny .tscn writer used to generate the Role 1 scenes (format=3, Godot 4.3+)."""

class Raw(str):
    pass

def v(val):
    if isinstance(val, Raw): return str(val)
    if isinstance(val, bool): return 'true' if val else 'false'
    if isinstance(val, int): return str(val)
    if isinstance(val, float): return repr(val)
    if isinstance(val, str): return '"' + val.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'
    if isinstance(val, (list, tuple)): return '[' + ', '.join(v(x) for x in val) + ']'
    raise TypeError(val)

def V2(x, y): return Raw(f'Vector2({x}, {y})')
def C(h, a=1.0):
    h = h.lstrip('#'); r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return Raw(f'Color({r:.3f}, {g:.3f}, {b:.3f}, {a})')
def SN(s): return Raw(f'&"{s}"')
def NP(s): return Raw(f'NodePath("{s}")')

THEME = 'res://assets/art/theme/velocity_rush_theme.tres'

class Scene:
    def __init__(self):
        self.ext = []; self.ext_map = {}; self.subs = []; self.nodes = []; self.conns = []
    def res(self, typ, path):
        if path in self.ext_map: return self.ext_map[path]
        rid = f'{len(self.ext) + 1}_{path.split("/")[-1].split(".")[0][:12]}'
        self.ext.append(f'[ext_resource type="{typ}" path="{path}" id="{rid}"]')
        self.ext_map[path] = Raw(f'ExtResource("{rid}")'); return self.ext_map[path]
    def sub(self, typ, sid, props):
        lines = [f'[sub_resource type="{typ}" id="{sid}"]'] + [f'{k} = {v(val)}' for k, val in props.items()]
        self.subs.append('\n'.join(lines)); return Raw(f'SubResource("{sid}")')
    def raw_sub(self, text):
        self.subs.append(text)
    def node(self, name, typ=None, parent=None, props=None, instance=None, unique=False):
        hdr = f'[node name="{name}"'
        if typ: hdr += f' type="{typ}"'
        if parent is not None: hdr += f' parent="{parent}"'
        if instance: hdr += f' instance={instance}'
        hdr += ']'
        lines = [hdr]
        if unique: lines.append('unique_name_in_owner = true')
        for k, val in (props or {}).items():
            lines.append(f'{k} = {v(val)}')
        self.nodes.append('\n'.join(lines))
        if parent is None: return '.'
        return name if parent == '.' else f'{parent}/{name}'
    def write(self, path):
        out = ['[gd_scene format=3]', '']
        if self.ext: out += self.ext + ['']
        for s in self.subs: out += [s, '']
        for n in self.nodes: out += [n, '']
        out += self.conns
        open(path, 'w').write('\n'.join(out).rstrip() + '\n')

# ---------- layout helpers ----------
def full(**extra):
    d = dict(layout_mode=3, anchors_preset=15, anchor_right=1.0, anchor_bottom=1.0, grow_horizontal=2, grow_vertical=2)
    d.update(extra); return d

def fill(**extra):  # anchored child covering the parent
    d = dict(layout_mode=1, anchors_preset=15, anchor_right=1.0, anchor_bottom=1.0, grow_horizontal=2, grow_vertical=2)
    d.update(extra); return d

def anchored(al, at, ar, ab, ol, ot, orr, ob, gh=2, gv=2, **extra):
    d = dict(layout_mode=1, anchor_left=al, anchor_top=at, anchor_right=ar, anchor_bottom=ab,
             offset_left=float(ol), offset_top=float(ot), offset_right=float(orr), offset_bottom=float(ob),
             grow_horizontal=gh, grow_vertical=gv)
    d.update(extra); return d

def centered(w, h, dx=0, dy=0, **extra):
    return anchored(0.5, 0.5, 0.5, 0.5, -w / 2 + dx, -h / 2 + dy, w / 2 + dx, h / 2 + dy, **extra)

def c(**extra):  # container child
    d = dict(layout_mode=2); d.update(extra); return d

EXPAND = 3      # SIZE_EXPAND_FILL
CENTER = 4      # SIZE_SHRINK_CENTER
END = 8
