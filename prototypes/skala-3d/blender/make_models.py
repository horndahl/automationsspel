# Genererar spelets modeller som .glb. Kör:
#   blender --background --python blender/make_models.py
# 1 ruta = 1 meter. Framåt är Blenders +Y (blir norr, -Z, i Godot).
# Modellerna är centrerade på sin fotyta och står på z = 0.
import bpy
import bmesh
import math
import os
import random
from mathutils import Matrix

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'models')
os.makedirs(OUT, exist_ok=True)

_mats = {}


def mat(name, color, rough=0.6, metal=0.0, emit=None, emit_strength=2.0):
    if name in _mats:
        return _mats[name]
    m = bpy.data.materials.new(name)
    try:
        m.use_nodes = True
    except Exception:
        pass
    bsdf = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if bsdf:
        bsdf.inputs['Base Color'].default_value = (*color, 1.0)
        bsdf.inputs['Roughness'].default_value = rough
        bsdf.inputs['Metallic'].default_value = metal
        if emit:
            for key in ('Emission Color', 'Emission'):
                if key in bsdf.inputs:
                    bsdf.inputs[key].default_value = (*emit, 1.0)
                    break
            if 'Emission Strength' in bsdf.inputs:
                bsdf.inputs['Emission Strength'].default_value = emit_strength
    m.diffuse_color = (*color, 1.0)
    _mats[name] = m
    return m


def hexc(h):
    h = h.lstrip('#')
    # sRGB -> linjärt, så att färgerna blir som i webbversionen
    def lin(c):
        c = c / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(lin(int(h[i:i + 2], 16)) for i in (0, 2, 4))


def clear():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete()
    for block in (bpy.data.meshes, bpy.data.curves):
        for b in list(block):
            if b.users == 0:
                block.remove(b)


def _finish(o, name, m, bevel):
    o.name = name
    o.data.name = name
    if m:
        o.data.materials.append(m)
    if bevel:
        mod = o.modifiers.new('bevel', 'BEVEL')
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = 'ANGLE'
    return o


def box(name, size, loc, m, bevel=0.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(o, name, m, bevel)


def cyl(name, r, depth, loc, m, verts=20, rot=(0, 0, 0), bevel=0.0, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.active_object
    return _finish(o, name, m, bevel)


def sphere(name, r, loc, m, sub=2, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=r, location=loc)
    o = bpy.context.active_object
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bpy.ops.object.shade_smooth()
    return _finish(o, name, m, 0)


def join(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    # modifierare appliceras vid export; join tar bort dem, så applicera först
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for mod in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    return o


def parent(child, par):
    child.parent = par
    child.matrix_parent_inverse = par.matrix_world.inverted()


def export(name):
    bpy.ops.object.select_all(action='SELECT')
    path = os.path.join(OUT, name + '.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=True)
    print('exporterade', path)


# ---------- material ----------
M = {
    'steel': mat('steel', hexc('8a919c'), 0.45, 0.7),
    'dark': mat('dark', hexc('2b3038'), 0.7, 0.3),
    'rubber': mat('rubber', hexc('1c1f24'), 0.9),
    'yellow': mat('yellow', hexc('e0b32e'), 0.5, 0.2),
    'orange': mat('orange', hexc('e8742a'), 0.6),
    'skin': mat('skin', hexc('e0b48c'), 0.7),
    'helmet': mat('helmet', hexc('f2f2ee'), 0.35),
    'visor': mat('visor', hexc('2a3d55'), 0.15, 0.4),
    'lamp': mat('lamp', hexc('fff2c0'), 0.3, 0, hexc('fff2c0'), 6.0),
    'wood': mat('wood', hexc('9a6b3f'), 0.8),
    'wood_dark': mat('wood_dark', hexc('6e4a2b'), 0.85),
    'paper': mat('paper', hexc('cfe0f0'), 0.9),
    'container': mat('container', hexc('3f6f8f'), 0.55, 0.35),
    'container_trim': mat('container_trim', hexc('d9dde3'), 0.4, 0.6),
    'green_lamp': mat('green_lamp', hexc('5cff98'), 0.3, 0, hexc('5cff98'), 5.0),
    'truck': mat('truck', hexc('c94a3a'), 0.5, 0.2),
    'glass': mat('glass', hexc('9cc4e8'), 0.1, 0.3),
    'concrete': mat('concrete', hexc('8d8a84'), 0.95),
    'pine': mat('pine', hexc('2f5e3a'), 0.85),
    'trunk': mat('trunk', hexc('5a3d26'), 0.9),
    'rock': mat('rock', hexc('6e6a64'), 0.9),
    'ore_metall': mat('ore_metall', hexc('b9c2cf'), 0.35, 0.8),
    'ore_koppar': mat('ore_koppar', hexc('d07a3c'), 0.4, 0.7),
    'ore_kisel': mat('ore_kisel', hexc('7f95d6'), 0.25, 0.2),
    'belt_surface': mat('belt_surface', hexc('3a3f47'), 0.85),
}


# ---------- gubben (delarna hålls separata så att Godot kan svänga armar och ben) ----------
def pivot_box(name, size, pivot, offset, m, bevel=0.04):
    """Låda vars origo (led) ligger i `pivot`; lådans mitt ligger `offset` från leden."""
    o = box(name, size, (0, 0, 0), m, bevel)
    o.data.transform(Matrix.Translation(offset))
    o.location = pivot
    return o


def attach(child, par):
    bpy.context.view_layer.update()
    child.parent = par
    child.matrix_parent_inverse = par.matrix_world.inverted()


def empty(name, loc):
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.location = loc
    return o


def player():
    # Leder: Hips -> LegX (höft) -> ShinX (knä); Hips -> Torso (midja) -> ArmX (axel) -> ForeX (armbåge), Torso -> Head (nacke).
    clear()
    root = empty('Player', (0, 0, 0))
    hips = empty('Hips', (0, 0, 0.52))
    attach(hips, root)
    belt = box('Belt', (0.44, 0.27, 0.08), (0, 0, 0.52), M['dark'], 0.02)
    attach(belt, hips)
    for side, x in (('L', -0.12), ('R', 0.12)):
        thigh = pivot_box('Leg' + side, (0.16, 0.18, 0.27), (x, 0, 0.52), (0, 0, -0.13), M['orange'])
        attach(thigh, hips)
        shin = pivot_box('Shin' + side, (0.15, 0.17, 0.25), (x, 0, 0.27), (0, 0, -0.12), M['orange'])
        attach(shin, thigh)
        knee = box('Knee' + side, (0.17, 0.05, 0.08), (x, 0.09, 0.28), M['dark'], 0.02)
        attach(knee, shin)
        boot = box('Boot' + side, (0.18, 0.27, 0.12), (x, 0.03, 0.06), M['rubber'], 0.03)
        attach(boot, shin)
    torso = pivot_box('Torso', (0.46, 0.28, 0.46), (0, 0, 0.54), (0, 0, 0.23), M['orange'], 0.06)
    attach(torso, hips)
    for o in (box('Pack', (0.36, 0.16, 0.38), (0, -0.21, 0.79), M['steel'], 0.04),
              box('PackLid', (0.38, 0.18, 0.06), (0, -0.21, 0.99), M['dark'], 0.02),
              box('Stripe', (0.47, 0.29, 0.05), (0, 0, 0.64), M['yellow'], 0.01),
              box('Collar', (0.3, 0.24, 0.06), (0, 0, 1.0), M['dark'], 0.02)):
        attach(o, torso)
    for side, x in (('L', -0.3), ('R', 0.3)):
        upper = pivot_box('Arm' + side, (0.13, 0.14, 0.24), (x, 0, 0.97), (0, 0, -0.11), M['orange'])
        attach(upper, torso)
        pad = sphere('Shoulder' + side, 0.085, (x, 0, 0.96), M['yellow'], 1, (1, 1, 0.8))
        attach(pad, upper)
        fore = pivot_box('Fore' + side, (0.12, 0.13, 0.22), (x, 0, 0.74), (0, 0, -0.1), M['orange'])
        attach(fore, upper)
        glove = sphere('Hand' + side, 0.075, (x, 0, 0.5), M['rubber'], 1)
        attach(glove, fore)
    head = sphere('Head', 0.17, (0, 0, 1.17), M['skin'], 2)
    attach(head, torso)
    for o in (sphere('Helmet', 0.2, (0, -0.01, 1.22), M['helmet'], 2, (1, 1.05, 0.8)),
              box('Visor', (0.26, 0.05, 0.1), (0, 0.16, 1.17), M['visor'], 0.02),
              cyl('HeadLamp', 0.045, 0.06, (0, 0.19, 1.3), M['lamp'], 12, (math.pi / 2, 0, 0))):
        attach(o, head)
    export('player')


# ---------- borr 2x2 ----------
def drill():
    clear()
    base = box('Base', (1.8, 1.8, 0.35), (0, 0, 0.175), M['dark'], 0.05)
    frame = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            frame.append(box('Leg', (0.18, 0.18, 1.1), (sx * 0.72, sy * 0.72, 0.85), M['yellow'], 0.03))
    top = box('Top', (1.7, 1.7, 0.22), (0, 0, 1.45), M['yellow'], 0.05)
    stripes = []
    for i in range(5):
        stripes.append(box('Hazard', (0.14, 1.72, 0.23), (-0.6 + i * 0.3, 0, 1.45), M['rubber'], 0.0, (0, 0, math.radians(35))))
    motor = box('Motor', (0.7, 0.6, 0.45), (0, -0.35, 1.78), M['steel'], 0.06)
    chute = box('Chute', (0.4, 0.5, 0.3), (0, 0.95, 0.4), M['steel'], 0.03)
    body = join([base, top, motor, chute] + frame + stripes, 'Body')
    head = cyl('Head', 0.32, 0.9, (0, 0, 0.75), M['steel'], 8, bevel=0.02)
    bit = cyl('Bit', 0.32, 0.45, (0, 0, 0.1), M['dark'], 8, r2=0.02)
    hj = join([head, bit], 'Head')
    export('drill')


# ---------- rullband 1x1 ----------
def belt():
    clear()
    rails = [box('Rail', (0.1, 1.0, 0.2), (x, 0, 0.1), M['steel'], 0.02) for x in (-0.45, 0.45)]
    legs = [box('Foot', (0.9, 0.08, 0.06), (0, y, 0.03), M['dark'], 0.0) for y in (-0.3, 0.3)]
    join(rails + legs, 'Frame')
    s = box('Surface', (0.8, 1.0, 0.04), (0, 0, 0.16), M['belt_surface'], 0.0)
    export('belt')


# ---------- bandbro 1x1 ----------
def bridge():
    clear()
    under = box('Under', (0.8, 1.0, 0.04), (0, 0, 0.16), M['belt_surface'], 0.0)
    rails = [box('Rail', (0.1, 1.0, 0.2), (x, 0, 0.1), M['steel'], 0.02) for x in (-0.45, 0.45)]
    pillars = [box('Pillar', (0.1, 0.1, 0.55), (sx * 0.45, sy * 0.45, 0.28), M['yellow'], 0.02) for sx in (-1, 1) for sy in (-1, 1)]
    deck_rails = [box('DeckRail', (1.0, 0.1, 0.12), (0, y, 0.6), M['yellow'], 0.02) for y in (-0.45, 0.45)]
    join(rails + pillars + deck_rails, 'Frame')
    deck = box('Surface', (1.0, 0.8, 0.04), (0, 0, 0.56), M['belt_surface'], 0.0)
    export('bridge')


# ---------- container 5x4 (förseglad modul) ----------
def container():
    clear()
    w, d, h = 4.8, 3.8, 2.2
    shell = box('Shell', (w, d, h), (0, 0, h / 2), M['container'], 0.08)
    ribs = [box('Rib', (0.08, d + 0.04, h - 0.3), (-w / 2 + 0.4 + i * 0.5, 0, h / 2), M['container'], 0.02) for i in range(9)]
    trim = [box('Trim', (w + 0.06, 0.12, 0.12), (0, y, z), M['container_trim'], 0.02)
            for y in (-d / 2, d / 2) for z in (0.06, h - 0.06)]
    trim += [box('Trim', (0.12, d + 0.06, 0.12), (x, 0, z), M['container_trim'], 0.02)
             for x in (-w / 2, w / 2) for z in (0.06, h - 0.06)]
    trim += [box('Post', (0.14, 0.14, h), (x, y, h / 2), M['container_trim'], 0.02) for x in (-w / 2, w / 2) for y in (-d / 2, d / 2)]
    roof = box('Roof', (w - 0.6, d - 0.6, 0.12), (0, 0, h + 0.06), M['dark'], 0.03)
    vent = cyl('Vent', 0.35, 0.3, (1.2, 0.5, h + 0.25), M['steel'], 16, bevel=0.02)
    join([shell, roof, vent] + ribs + trim, 'Body')
    cyl('Lamp', 0.16, 0.2, (-1.6, -1.1, h + 0.2), M['green_lamp'], 16)
    export('container')


# ---------- arbetsbänk 5x4 ----------
def workbench():
    clear()
    top = box('Top', (4.6, 3.4, 0.16), (0, 0, 0.95), M['wood'], 0.03)
    legs = [box('Leg', (0.18, 0.18, 0.9), (sx * 2.1, sy * 1.5, 0.45), M['wood_dark'], 0.02) for sx in (-1, 1) for sy in (-1, 1)]
    shelf = box('Shelf', (4.2, 3.0, 0.08), (0, 0, 0.3), M['wood_dark'], 0.02)
    paper = box('Blueprint', (1.6, 1.1, 0.01), (-0.6, 0.2, 1.04), M['paper'], 0.0, (0, 0, math.radians(-8)))
    vise = box('Vise', (0.5, 0.35, 0.3), (1.7, -1.2, 1.18), M['steel'], 0.04)
    lampa = cyl('LampPole', 0.04, 0.9, (1.9, 1.3, 1.48), M['steel'], 8)
    lamph = cyl('LampHead', 0.22, 0.2, (1.75, 1.15, 1.9), M['yellow'], 12, (math.radians(30), 0, 0), r2=0.12)
    boxes = [box('Crate', (0.5, 0.5, 0.45), (-1.6 + i * 0.6, -1.1, 0.57), M['wood_dark'], 0.03) for i in range(2)]
    join([top, shelf, paper, vise, lampa, lamph] + legs + boxes, 'Body')
    export('workbench')


# ---------- lastkaj 2x4 med lastbil ----------
def dock():
    clear()
    plat = box('Platform', (2.0, 4.0, 0.5), (0, 0, 0.25), M['concrete'], 0.04)
    bump = [box('Bumper', (0.12, 0.3, 0.3), (0.98, y, 0.35), M['rubber'], 0.02) for y in (-1.2, 1.2)]
    stripe = box('Edge', (0.1, 4.0, 0.02), (-0.95, 0, 0.51), M['yellow'], 0.0)
    cab = box('Cab', (1.6, 1.7, 1.6), (2.0, 1.4, 1.1), M['truck'], 0.1)
    win = box('Window', (0.05, 1.4, 0.6), (2.81, 1.4, 1.45), M['glass'], 0.0)
    trailer = box('Trailer', (1.9, 2.6, 2.0), (2.05, -0.8, 1.3), M['container_trim'], 0.06)
    wheels = [cyl('Wheel', 0.35, 0.25, (2.0 + sx * 0.85, y, 0.35), M['rubber'], 16, (0, math.pi / 2, 0)) for sx in (-1, 1) for y in (-1.5, 1.6)]
    sign = box('Sign', (0.1, 1.6, 0.5), (0.9, 0, 2.4), M['dark'], 0.02)
    signpole = [box('SignPole', (0.08, 0.08, 1.9), (0.9, y, 1.45), M['steel'], 0.0) for y in (-0.7, 0.7)]
    join([plat, stripe, cab, win, trailer, sign] + bump + wheels + signpole, 'Body')
    export('dock')


# ---------- malmklumpar, sten och träd ----------
def rock_mesh(name, r, seed, m, vein=None, loc=(0, 0, 0)):
    random.seed(seed)
    o = sphere(name, r, loc, m, 1, (1.0, 0.9, 0.6))
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for v in bm.verts:
        v.co *= 0.8 + random.random() * 0.4
        if v.co.z < -r * 0.1:
            v.co.z = -r * 0.1
    bm.to_mesh(o.data)
    bm.free()
    bpy.ops.object.shade_flat()
    objs = [o]
    if vein:
        for i in range(3):
            a = random.random() * math.tau
            c = sphere('Vein', r * 0.28, (loc[0] + math.cos(a) * r * 0.55, loc[1] + math.sin(a) * r * 0.5, loc[2] + r * 0.25), vein, 1)
            bpy.ops.object.shade_flat()
            objs.append(c)
    return objs


def ores():
    for item in ('metall', 'koppar', 'kisel'):
        clear()
        objs = []
        objs += rock_mesh('A', 0.32, 1, M['rock'], M['ore_' + item], (-0.12, 0.05, 0.1))
        objs += rock_mesh('B', 0.2, 2, M['rock'], M['ore_' + item], (0.22, -0.18, 0.06))
        objs += rock_mesh('C', 0.13, 3, M['ore_' + item], None, (0.15, 0.25, 0.04))
        join(objs, 'Ore')
        export('ore_' + item)
    clear()
    join(rock_mesh('A', 0.45, 7, M['rock'], None, (0, 0, 0.12)) + rock_mesh('B', 0.25, 8, M['rock'], None, (0.4, 0.2, 0.05)), 'Rock')
    export('rock')


def tree():
    clear()
    t = cyl('Trunk', 0.12, 0.6, (0, 0, 0.3), M['trunk'], 8)
    cones = [cyl('Needles', 0.75 - i * 0.18, 0.8, (0, 0, 0.75 + i * 0.5), M['pine'], 8, r2=0.05) for i in range(3)]
    join([t] + cones, 'Tree')
    export('tree')


def item():
    # Varor: en liten låda; Godot färgar den per vara.
    clear()
    box('Item', (0.26, 0.26, 0.2), (0, 0, 0.1), mat('item', (1, 1, 1), 0.5, 0.2), 0.03)
    export('item')


if os.environ.get('SKALA_ONLY'):  # t.ex. SKALA_ONLY=player: bara den modellen
    globals()[os.environ['SKALA_ONLY']]()
    print('KLART (bara %s)' % os.environ['SKALA_ONLY'])
    raise SystemExit(0)

SKIP = os.environ.get('SKALA_SKIP')  # t.ex. SKALA_SKIP=kol: bygg bara kolgrenens modeller
for f in (() if SKIP else (player, drill, belt, bridge, container, workbench, dock, ores, tree, item)):
    f()
print('KLART')

# ---------- maskiner inne i bänken (framåt = utgång) ----------
M['blue'] = mat('blue', hexc('4f6a8f'), 0.5, 0.3)
M['purple'] = mat('purple', hexc('7a5f9a'), 0.5, 0.3)
M['green'] = mat('green', hexc('3f8f5a'), 0.5, 0.3)
M['red'] = mat('red', hexc('b04a3a'), 0.55, 0.2)
M['glow'] = mat('glow', hexc('ff8a3a'), 0.4, 0, hexc('ff8a3a'), 4.0)
M['white'] = mat('white', hexc('f4f4f0'), 0.5, 0, hexc('f4f4f0'), 1.0)


def chute(y, w=0.4):
    return box('Chute', (w, 0.22, 0.18), (0, y, 0.3), M['steel'], 0.02)


def press():
    clear()
    base = box('Base', (0.9, 0.9, 0.3), (0, 0, 0.15), M['dark'], 0.04)
    cols = [box('Col', (0.12, 0.12, 0.8), (sx * 0.33, -0.2, 0.6), M['blue'], 0.02) for sx in (-1, 1)]
    top = box('Top', (0.85, 0.4, 0.2), (0, -0.2, 1.0), M['blue'], 0.04)
    anvil = box('Anvil', (0.5, 0.5, 0.12), (0, 0.05, 0.36), M['steel'], 0.02)
    join([base, top, anvil, chute(0.48)] + cols, 'Body')
    box('Ram', (0.4, 0.4, 0.25), (0, 0.05, 0.75), M['steel'], 0.03)
    export('press')


def dragverk():
    clear()
    base = box('Base', (0.9, 0.9, 0.3), (0, 0, 0.15), M['dark'], 0.04)
    housing = box('Housing', (0.8, 0.5, 0.45), (0, -0.15, 0.52), M['green'], 0.05)
    join([base, housing, chute(0.48)], 'Body')
    reel = cyl('Reel', 0.28, 0.5, (0, 0.2, 0.62), M['ore_koppar'], 16, (0, math.pi / 2, 0), 0.02)
    reel.name = 'Spin'
    export('dragverk')


def ugn():
    clear()
    base = box('Base', (0.9, 1.9, 0.3), (0, 0, 0.15), M['dark'], 0.04)
    oven = box('Oven', (0.85, 1.6, 0.9), (0, -0.1, 0.75), M['red'], 0.06)
    stack = cyl('Stack', 0.14, 0.6, (0.2, -0.6, 1.5), M['steel'], 12)
    join([base, oven, stack, chute(0.96)], 'Body')
    box('Glow', (0.5, 0.04, 0.3), (0, 0.71, 0.65), M['glow'], 0.0)
    export('ugn')


def montering():
    clear()
    base = box('Base', (1.9, 1.9, 0.3), (0, 0, 0.15), M['dark'], 0.05)
    table = box('Table', (1.4, 1.4, 0.15), (0, 0, 0.55), M['steel'], 0.03)
    legs = [box('Leg', (0.12, 0.12, 0.3), (sx * 0.6, sy * 0.6, 0.38), M['steel'], 0.0) for sx in (-1, 1) for sy in (-1, 1)]
    pillar = box('Pillar', (0.25, 0.25, 1.0), (-0.75, -0.75, 0.8), M['yellow'], 0.03)
    join([base, table, pillar, chute(0.96, 0.5)] + legs, 'Body')
    arm = pivot_box('Spin', (1.0, 0.16, 0.14), (-0.75, -0.75, 1.25), (0.45, 0, 0), M['yellow'])
    tool_ = box('Tool', (0.12, 0.12, 0.4), (-0.75 + 0.9, -0.75, 1.05), M['steel'], 0.02)
    attach(tool_, arm)
    export('montering')


def splitter():
    clear()
    base = box('Base', (0.9, 0.9, 0.3), (0, 0, 0.15), M['dark'], 0.04)
    top = box('Top', (0.8, 0.8, 0.2), (0, 0, 0.38), M['blue'], 0.05)
    outs = [box('Out', (0.22, 0.22, 0.12), (x, y, 0.42), M['white'], 0.02) for x, y in ((0, 0.4), (-0.4, 0), (0.4, 0))]
    join([base, top] + outs, 'Body')
    export('splitter')


def sorter():
    clear()
    base = box('Base', (0.9, 0.9, 0.3), (0, 0, 0.15), M['dark'], 0.04)
    top = box('Top', (0.8, 0.8, 0.2), (0, 0, 0.38), M['purple'], 0.05)
    outs = [box('Out', (0.22, 0.22, 0.12), (x, y, 0.42), M['white'], 0.02) for x, y in ((0, 0.4), (-0.4, 0))]
    join([base, top] + outs, 'Body')
    box('Filter', (0.3, 0.3, 0.1), (0.2, -0.2, 0.5), mat('filter', (1, 1, 1), 0.4), 0.02)
    export('sorter')


def hatch():
    clear()
    rim = box('Rim', (0.92, 0.92, 0.25), (0, 0, 0.125), M['wood_dark'], 0.03)
    inner = box('Inner', (0.7, 0.7, 0.05), (0, 0, 0.24), M['dark'], 0.0)
    join([rim, inner, chute(0.48)], 'Body')
    box('Fill', (0.6, 0.6, 0.3), (0, 0, 0.12), mat('fill', (1, 1, 1), 0.6), 0.03)
    export('hatch')


def store():
    clear()
    b = box('Bin', (0.92, 0.92, 0.6), (0, 0, 0.3), M['yellow'], 0.05)
    lid = box('Lid', (0.96, 0.96, 0.06), (0, 0, 0.63), M['dark'], 0.02)
    join([b, lid], 'Body')
    export('store')


def arc_band(name, r0, r1, z0, z1, corner, a0, a1, m, segs=14):
    bm = bmesh.new()
    cx, cy = corner
    rings = []
    for i in range(segs + 1):
        a = a0 + (a1 - a0) * i / segs
        ca, sa = math.cos(a), math.sin(a)
        ring = [bm.verts.new((cx + r * ca, cy + r * sa, z)) for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1))]
        rings.append(ring)
    for i in range(segs):
        a, b = rings[i], rings[i + 1]
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(m)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    return o


def belt_curves():
    # Höger: varan kommer från öster och svänger norrut (framåt). Hörnet ligger i nordost.
    for name, corner, a0, a1 in (('belt_curve_r', (0.5, 0.5), math.pi, 1.5 * math.pi),
                                 ('belt_curve_l', (-0.5, 0.5), 1.5 * math.pi, 2 * math.pi)):
        clear()
        inner = arc_band('RailIn', 0.0, 0.1, 0.0, 0.2, corner, a0, a1, M['steel'])
        outer = arc_band('RailOut', 0.9, 1.0, 0.0, 0.2, corner, a0, a1, M['steel'])
        join([inner, outer], 'Frame')
        arc_band('Surface', 0.1, 0.9, 0.14, 0.18, corner, a0, a1, M['belt_surface'])
        export(name)


def arrow():
    clear()
    bm = bmesh.new()
    pts = [(-0.28, -0.2), (0.0, 0.08), (0.28, -0.2), (0.28, 0.02), (0.0, 0.3), (-0.28, 0.02)]
    top = [bm.verts.new((x, y, 0.03)) for x, y in pts]
    bot = [bm.verts.new((x, y, 0.0)) for x, y in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    me = bpy.data.meshes.new('Arrow')
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('Arrow', me)
    bpy.context.collection.objects.link(o)
    me.materials.append(mat('arrow', (1, 1, 1), 0.4))
    export('arrow')


for f in (() if SKIP else (press, dragverk, ugn, montering, splitter, sorter, hatch, store, belt_curves, arrow)):
    f()
print('KLART2')


exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "models_v3.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "models_kol.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "models_v4.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "models_bil.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "models_el.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "models_v5.py"), encoding="utf-8").read())
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "landmarks.py"), encoding="utf-8").read())

if not SKIP or SKIP == 'detaljer':
    for f in (truck, launch_site, dish, turbine):
        f()
    if SKIP:  # Snabbbygge av de modeller som annars ingår i v4, v5 och el.
        for f in (forklift4, dock4, workbench4, power_kolkraft, smaltverk4, ugn4, hall5):
            f()
