# v4-modeller: samma maskiner och föremål som förut men med fler detaljer, plus nya föremål till världen.
# Körs sist i make_models.py och skriver över de enklare modellerna. Delar som spelet rör på har kvar sina
# namn: Body, Spin, Ram, Glow, Head, Surface, Frame, Under, Fill, Filter, Lamp.
from mathutils import Vector

M['chrome'] = mat('chrome', hexc('c9d0d8'), 0.2, 1.0)
M['iron'] = mat('iron', hexc('3d4148'), 0.55, 0.8)
M['copper'] = mat('copper', hexc('c8743a'), 0.35, 0.9)
M['cream'] = mat('cream', hexc('e6e0cf'), 0.6, 0.0)
M['brick'] = mat('brick', hexc('8f4a38'), 0.85, 0.0)
M['screen'] = mat('screen', hexc('2ad4c0'), 0.3, 0, hexc('2ad4c0'), 2.5)
M['lamp_red'] = mat('lamp_red', hexc('ff5040'), 0.3, 0, hexc('ff5040'), 3.0)
M['lamp_amber'] = mat('lamp_amber', hexc('ffb030'), 0.3, 0, hexc('ffb030'), 3.0)
M['lamp_white'] = mat('lamp_white', hexc('fff4d8'), 0.3, 0, hexc('fff4d8'), 4.0)
M['leaf'] = mat('leaf', hexc('4c7f34'), 0.9)
M['leaf_dark'] = mat('leaf_dark', hexc('38662c'), 0.9)
M['birch'] = mat('birch', hexc('e4e2d8'), 0.8)
M['asphalt'] = mat('asphalt', hexc('3a3c40'), 0.95)


def pipe(name, a, b, r, m, verts=8):
    a = Vector(a)
    b = Vector(b)
    d = b - a
    rot = Vector((0, 0, 1)).rotation_difference(d).to_euler()
    return cyl(name, r, d.length, tuple((a + b) / 2), m, verts, tuple(rot))


def bolts(pts, z, m=None, r=0.028, h=0.03):
    return [cyl('Bolt', r, h, (x, y, z), m or M['chrome'], 6) for x, y in pts]


def corners(hx, hy):
    return [(sx * hx, sy * hy) for sx in (-1, 1) for sy in (-1, 1)]


def hazard_edge(w, d, z, step=0.22):
    """Gul-svarta markeringar runt en fotplatta."""
    out = []
    n = int(w / step)
    for i in range(n):
        if i % 2:
            continue
        x = -w / 2 + (i + 0.5) * step
        for y in (-d / 2 + 0.03, d / 2 - 0.03):
            out.append(box('Hz', (step, 0.06, 0.012), (x, y, z), M['yellow'], 0.0))
    n = int(d / step)
    for i in range(n):
        if i % 2:
            continue
        y = -d / 2 + (i + 0.5) * step
        for x in (-w / 2 + 0.03, w / 2 - 0.03):
            out.append(box('Hz', (0.06, step, 0.012), (x, y, z), M['yellow'], 0.0))
    return out


def stack_light(x, y, z):
    return [cyl('Pole', 0.015, 0.2, (x, y, z + 0.1), M['iron'], 6),
            cyl('LR', 0.035, 0.05, (x, y, z + 0.22), M['lamp_red'], 8),
            cyl('LA', 0.035, 0.05, (x, y, z + 0.275), M['lamp_amber'], 8),
            cyl('LG', 0.035, 0.05, (x, y, z + 0.33), M['green_lamp'], 8)]


def cabinet(x, y, z, w=0.16, d=0.12, h=0.34):
    """Styrskåp med skärm och knappar. Skärmen sitter mot söder (-Y), där kameran oftast står."""
    return [box('Cab', (w, d, h), (x, y, z + h / 2), M['iron'], 0.012),
            box('Scr', (w * 0.7, 0.012, h * 0.3), (x, y - d / 2 - 0.004, z + h * 0.68), M['screen'], 0.0),
            box('Btn', (w * 0.2, 0.014, 0.03), (x - w * 0.2, y - d / 2 - 0.004, z + h * 0.3), M['lamp_red'], 0.0),
            box('Btn', (w * 0.2, 0.014, 0.03), (x + w * 0.2, y - d / 2 - 0.004, z + h * 0.3), M['green_lamp'], 0.0)]


def chute4(y, w=0.4):
    """Utlopp framåt med läpp och sidokanter."""
    return [box('Chute', (w, 0.22, 0.16), (0, y, 0.29), M['steel'], 0.02),
            box('Lip', (w + 0.06, 0.04, 0.05), (0, y + 0.1, 0.38), M['yellow'], 0.0),
            box('ChSide', (0.03, 0.22, 0.08), (-w / 2, y, 0.4), M['iron'], 0.0),
            box('ChSide', (0.03, 0.22, 0.08), (w / 2, y, 0.4), M['iron'], 0.0)]


# ---------- maskiner ----------
def press4():
    clear()
    p = [box('Base', (0.92, 0.92, 0.22), (0, 0, 0.11), M['dark'], 0.04),
         box('Plinth', (0.8, 0.8, 0.1), (0, 0, 0.27), M['steel'], 0.02),
         box('Bolster', (0.56, 0.56, 0.07), (0, 0.05, 0.355), M['chrome'], 0.01),
         box('Die', (0.36, 0.36, 0.05), (0, 0.05, 0.415), M['iron'], 0.01),
         box('Crown', (0.86, 0.62, 0.2), (0, 0.04, 1.12), M['blue'], 0.04),
         box('CrownCap', (0.7, 0.46, 0.05), (0, 0.04, 1.245), M['iron'], 0.01),
         cyl('Hyd', 0.14, 0.3, (0, 0.05, 1.4), M['steel'], 14, bevel=0.015),
         cyl('HydCap', 0.1, 0.05, (0, 0.05, 1.575), M['iron'], 12),
         pipe('Hose', (0.12, 0.05, 1.5), (0.36, -0.3, 1.2), 0.022, M['rubber']),
         pipe('Hose', (0.36, -0.3, 1.2), (0.36, -0.36, 0.7), 0.022, M['rubber']),
         box('Tank', (0.16, 0.2, 0.3), (0.36, -0.34, 0.47), M['blue'], 0.02),
         cyl('Gauge', 0.045, 0.02, (0.36, -0.445, 0.52), M['cream'], 12, (math.pi / 2, 0, 0)),
         box('Plate', (0.3, 0.012, 0.08), (0, -0.272, 1.12), M['yellow'], 0.0)]
    p += [cyl('Col', 0.05, 0.78, (sx * 0.34, y, 0.71), M['chrome'], 10) for sx in (-1, 1) for y in (-0.2, 0.3)]
    p += bolts(corners(0.4, 0.4), 0.235)
    p += cabinet(-0.36, -0.36, 0.32)
    p += chute4(0.48)
    join(p, 'Body')
    ram = box('Ram', (0.4, 0.4, 0.25), (0, 0.05, 0.75), M['steel'], 0.03)
    rod = cyl('Rod', 0.06, 0.5, (0, 0.05, 1.1), M['chrome'], 10)
    shoe = box('Shoe', (0.44, 0.44, 0.04), (0, 0.05, 0.615), M['iron'], 0.0)
    join([ram, rod, shoe], 'Ram')
    export('press')


def dragverk4():
    clear()
    p = [box('Base', (0.92, 0.92, 0.22), (0, 0, 0.11), M['dark'], 0.04),
         box('Housing', (0.8, 0.46, 0.42), (0, -0.17, 0.46), M['green'], 0.05),
         box('HousingTop', (0.66, 0.36, 0.06), (0, -0.17, 0.7), M['iron'], 0.02),
         cyl('Motor', 0.13, 0.32, (-0.2, -0.2, 0.86), M['steel'], 14, (0, math.pi / 2, 0), 0.01),
         box('Die', (0.14, 0.1, 0.16), (0, 0.06, 0.52), M['chrome'], 0.01),
         pipe('Wire', (0, 0.06, 0.55), (0, 0.2, 0.86), 0.012, M['copper'], 6),
         pipe('Wire', (0.3, -0.36, 0.3), (0, 0.02, 0.5), 0.012, M['copper'], 6),
         cyl('Guide', 0.05, 0.2, (0.3, -0.38, 0.33), M['chrome'], 10, (0, math.pi / 2, 0)),
         box('Arm', (0.05, 0.08, 0.5), (-0.33, 0.2, 0.47), M['green'], 0.01),
         box('Arm', (0.05, 0.08, 0.5), (0.33, 0.2, 0.47), M['green'], 0.01)]
    p += [cyl('Fin', 0.15, 0.015, (-0.32 + i * 0.06, -0.2, 0.86), M['iron'], 14, (0, math.pi / 2, 0)) for i in range(5)]
    p += bolts(corners(0.4, 0.4), 0.235)
    p += cabinet(0.3, -0.42, 0.22, 0.14, 0.06, 0.26)
    p += chute4(0.48)
    join(p, 'Body')
    reel = cyl('Spin', 0.26, 0.42, (0, 0.2, 0.62), M['copper'], 18, (0, math.pi / 2, 0), 0.02)
    flange = [cyl('Flange', 0.3, 0.03, (x, 0.2, 0.62), M['iron'], 18, (0, math.pi / 2, 0)) for x in (-0.23, 0.23)]
    spokes = [box('Spoke', (0.035, 0.5, 0.05), (x, 0.2, 0.62), M['chrome'], 0.0) for x in (-0.25, 0.25)]
    spokes += [box('Spoke', (0.035, 0.05, 0.5), (x, 0.2, 0.62), M['chrome'], 0.0) for x in (-0.25, 0.25)]
    join([reel] + flange + spokes, 'Spin')
    export('dragverk')


def ugn4():
    clear()
    p = [box('Base', (0.92, 1.92, 0.22), (0, 0, 0.11), M['dark'], 0.04),
         box('Oven', (0.84, 1.5, 0.86), (0, -0.14, 0.66), M['brick'], 0.05),
         box('Roof', (0.9, 1.56, 0.08), (0, -0.14, 1.13), M['iron'], 0.02),
         box('Door', (0.6, 0.06, 0.5), (0, 0.63, 0.6), M['iron'], 0.02),
         box('Hinge', (0.05, 0.08, 0.1), (-0.33, 0.63, 0.75), M['chrome'], 0.0),
         box('Hinge', (0.05, 0.08, 0.1), (-0.33, 0.63, 0.45), M['chrome'], 0.0),
         box('Handle', (0.04, 0.06, 0.2), (0.24, 0.67, 0.6), M['chrome'], 0.0),
         cyl('Stack', 0.13, 0.75, (0.2, -0.62, 1.52), M['steel'], 12),
         cyl('StackRing', 0.15, 0.05, (0.2, -0.62, 1.3), M['iron'], 12),
         cyl('StackCap', 0.19, 0.04, (0.2, -0.62, 1.96), M['iron'], 12, r2=0.06),
         cyl('CapLeg', 0.012, 0.08, (0.2, -0.62, 1.915), M['iron'], 4),
         cyl('Hopper', 0.106, 0.3, (-0.14, -0.6, 1.3), M['yellow'], 4, (0, 0, math.pi / 4), r2=0.25),
         box('Intake', (0.28, 0.28, 0.022), (-0.14, -0.6, 1.45), M['dark'], 0),
         box('HeatShield', (0.42, 0.43, 0.05), (0.035, 0.03, 1.18), M['dark'], 0.01),
         pipe('Gas', (-0.46, -0.8, 0.3), (-0.46, 0.5, 0.3), 0.03, M['copper']),
         pipe('Gas', (-0.46, 0.5, 0.3), (-0.46, 0.5, 0.6), 0.03, M['copper']),
         cyl('Valve', 0.05, 0.03, (-0.5, 0.1, 0.3), M['lamp_red'], 8, (0, math.pi / 2, 0)),
         cyl('Gauge', 0.05, 0.02, (0.3, 0.665, 0.92), M['cream'], 12, (math.pi / 2, 0, 0))]
    # stålband runt ugnen och rader av nitar
    for y in (-0.7, -0.14, 0.42):
        p.append(box('Strap', (0.87, 0.06, 0.89), (0, y, 0.66), M['iron'], 0.0))
        p += bolts([(-0.3, y), (0.0, y), (0.3, y)], 1.185, M['chrome'], 0.022)
    # ventilationsgaller på sidan mot kameran (väster/öster syns när ugnen vrids)
    p += [box('Louvre', (0.02, 0.36, 0.03), (0.43, -0.42, 0.42 + i * 0.07), M['iron'], 0.0) for i in range(5)]
    p += bolts(corners(0.4, 0.9), 0.235)
    p += chute4(0.96)
    for i in range(4):
        p.append(box('Slat', (0.33, 0.042, 0.036), (0.035, -0.1 + 0.088 * i, 1.211), M['steel'], 0))
    join(p, 'Body')
    box('Glow', (0.42, 0.03, 0.26), (0, 0.672, 0.62), M['glow'], 0.0)
    export('ugn')


def montering4():
    clear()
    p = [box('Base', (1.92, 1.92, 0.22), (0, 0, 0.11), M['dark'], 0.05),
         box('Table', (1.36, 1.36, 0.12), (0.1, 0.1, 0.56), M['steel'], 0.03),
         box('TablePlate', (0.9, 0.9, 0.02), (0.1, 0.1, 0.63), M['iron'], 0.0),
         cyl('PillarBase', 0.2, 0.12, (-0.72, -0.72, 0.28), M['iron'], 14),
         cyl('Pillar', 0.11, 0.95, (-0.72, -0.72, 0.8), M['yellow'], 12),
         cyl('Joint', 0.15, 0.16, (-0.72, -0.72, 1.3), M['iron'], 14),
         box('Bin', (0.3, 0.24, 0.2), (0.72, -0.76, 0.32), M['blue'], 0.02),
         box('Bin', (0.3, 0.24, 0.2), (0.38, -0.76, 0.32), M['red'], 0.02),
         box('BinParts', (0.24, 0.18, 0.03), (0.72, -0.76, 0.42), M['chrome'], 0.0),
         box('BinParts', (0.24, 0.18, 0.03), (0.38, -0.76, 0.42), M['copper'], 0.0),
         box('Tray', (0.08, 1.5, 0.05), (-0.86, 0.1, 0.25), M['iron'], 0.0),
         pipe('Cable', (-0.72, -0.72, 0.34), (-0.86, -0.5, 0.28), 0.02, M['rubber'], 6)]
    p += [box('Leg', (0.1, 0.1, 0.3), (0.1 + sx * 0.6, 0.1 + sy * 0.6, 0.36), M['iron'], 0.0) for sx in (-1, 1) for sy in (-1, 1)]
    p += [cyl('Roller', 0.035, 0.5, (0.1, 0.5 + i * 0.09, 0.63), M['chrome'], 8, (0, math.pi / 2, 0)) for i in range(4)]
    p += [box('Jig', (0.1, 0.1, 0.06), (0.1 + sx * 0.25, 0.1 + sy * 0.25, 0.66), M['chrome'], 0.0) for sx in (-1, 1) for sy in (-1, 1)]
    p += cabinet(-0.1, -0.86, 0.22, 0.34, 0.12, 0.5)
    p += stack_light(-0.24, -0.86, 0.72)
    p += hazard_edge(1.9, 1.9, 0.226)
    p += bolts(corners(0.86, 0.86), 0.235)
    p += chute4(0.96, 0.5)
    join(p, 'Body')
    arm = pivot_box('Spin', (0.95, 0.14, 0.12), (-0.72, -0.72, 1.3), (0.45, 0, 0), M['yellow'])
    parts = [box('Fore', (0.12, 0.12, 0.34), (-0.72 + 0.9, -0.72, 1.14), M['iron'], 0.02),
             box('Tool', (0.2, 0.06, 0.05), (-0.72 + 0.9, -0.72, 0.95), M['chrome'], 0.0),
             box('Claw', (0.03, 0.06, 0.12), (-0.72 + 0.82, -0.72, 0.88), M['chrome'], 0.0),
             box('Claw', (0.03, 0.06, 0.12), (-0.72 + 0.98, -0.72, 0.88), M['chrome'], 0.0),
             cyl('Elbow', 0.09, 0.16, (-0.72 + 0.9, -0.72, 1.3), M['iron'], 12, (math.pi / 2, 0, 0)),
             box('Stripe', (0.3, 0.145, 0.125), (-0.72 + 0.45, -0.72, 1.3), M['rubber'], 0.0)]
    for o in parts:
        attach(o, arm)
    export('montering')


def smaltverk4():
    clear()
    iron_red = cmat('smalt', '6a3b34', 0.6, 0.3)
    p = [box('Base', (1.92, 1.92, 0.22), (0, 0, 0.11), M['dark'], 0.05),
         cyl('Pot', 0.7, 0.9, (0, -0.1, 0.82), iron_red, 16, bevel=0.04),
         cyl('PotFoot', 0.5, 0.16, (0, -0.1, 0.3), M['iron'], 16),
         cyl('Rim', 0.76, 0.1, (0, -0.1, 1.29), M['steel'], 16, bevel=0.02),
         cyl('Stack', 0.15, 1.0, (-0.66, -0.7, 1.5), M['steel'], 12),
         cyl('StackRing', 0.17, 0.05, (-0.66, -0.7, 1.15), M['iron'], 12),
         cyl('StackCap', 0.22, 0.05, (-0.66, -0.7, 2.06), M['iron'], 12, r2=0.07),
         box('StackBase', (0.4, 0.4, 0.78), (-0.66, -0.7, 0.61), M['iron'], 0.03),
         cyl('Hopper', 0.16, 0.36, (0.62, -0.68, 1.38), M['yellow'], 4, (0, 0, math.pi / 4), r2=0.32),
         box('Intake', (0.36, 0.36, 0.023), (0.62, -0.68, 1.56), M['dark'], 0),
         box('Bracket', (0.45, 0.32, 0.087), (0.62, -0.748, 1.19), M['iron'], 0),
         cyl('Crucible', 0.634, 0.025, (0, -0.1, 1.341), M['rubber'], 16),
         box('HopperLeg', (0.06, 0.06, 0.98), (0.8, -0.86, 0.7), M['iron'], 0.0),
         box('HopperLeg', (0.06, 0.06, 0.98), (0.44, -0.86, 0.7), M['iron'], 0.0),
         pipe('Feed', (0.62, -0.68, 1.2), (0.3, -0.4, 1.36), 0.07, M['iron']),
         box('Spout', (0.26, 0.5, 0.1), (0, 0.72, 0.66), M['iron'], 0.02),
         box('SpoutIn', (0.16, 0.5, 0.03), (0, 0.72, 0.715), M['glow'], 0.0),
         pipe('Air', (-0.46, -0.7, 0.4), (-0.2, -0.6, 0.4), 0.05, M['copper']),
         cyl('Blower', 0.2, 0.18, (-0.66, -0.2, 0.42), M['blue'], 14, (0, math.pi / 2, 0), 0.01),
         cyl('Gauge', 0.06, 0.02, (0.4, -0.72, 0.9), M['cream'], 12, (math.pi / 2, 0, 0)),
         box('Bucket', (0.3, 0.3, 0.26), (0.72, 0.5, 0.35), M['iron'], 0.03),
         box('Slag', (0.24, 0.24, 0.03), (0.72, 0.5, 0.48), M['rock'], 0.0)]
    p += [cyl('Band', 0.715, 0.05, (0, -0.1, z), M['iron'], 16) for z in (0.55, 0.85, 1.1)]
    p += [box('Rib', (0.06, 0.06, 0.86), (math.cos(a) * 0.72, -0.1 + math.sin(a) * 0.72, 0.8), M['iron'], 0.0, (0, 0, a))
          for a in (0.6, 1.9, 3.3, 4.5, 5.6)]
    p += cabinet(-0.3, -0.88, 0.22, 0.3, 0.1, 0.44)
    p += stack_light(0.0, -0.9, 0.22)
    for j in range(12):
        a = j * math.tau / 12
        p.append(cyl('Rivet', 0.028, 0.024, (0.684 * math.cos(a), -0.1 + 0.684 * math.sin(a), 1.35), M['iron'], 6))
    p += hazard_edge(1.9, 1.9, 0.226)
    p += bolts(corners(0.86, 0.86), 0.235)
    p += chute4(0.96, 0.5)
    join(p, 'Body')
    cyl('Glow', 0.604, 0.025, (0, -0.1, 1.353), cmat('hot_melt', 'ff923e', 0.4, 0, 'ff5c12', 1.55), 16)
    export('smaltverk')


def drill4():
    clear()
    p = [box('Base', (1.84, 1.84, 0.3), (0, 0, 0.15), M['dark'], 0.05),
         box('Skid', (0.26, 1.9, 0.12), (-0.78, 0, 0.06), M['iron'], 0.03),
         box('Skid', (0.26, 1.9, 0.12), (0.78, 0, 0.06), M['iron'], 0.03),
         box('Top', (1.7, 1.7, 0.2), (0, 0, 1.46), M['yellow'], 0.05),
         box('Motor', (0.7, 0.56, 0.44), (0, -0.38, 1.78), M['steel'], 0.05),
         box('MotorCap', (0.5, 0.4, 0.06), (0, -0.38, 2.03), M['iron'], 0.01),
         cyl('Tank', 0.16, 0.6, (0.6, -0.4, 1.72), M['red'], 14, (math.pi / 2, 0, 0), 0.01),
         cyl('Exhaust', 0.05, 0.6, (-0.5, -0.5, 1.86), M['iron'], 8),
         cyl('ExhCap', 0.07, 0.05, (-0.5, -0.5, 2.18), M['iron'], 8),
         pipe('Fuel', (0.44, -0.4, 1.7), (0.34, -0.4, 1.7), 0.025, M['copper'], 6),
         cyl('Gearbox', 0.36, 0.2, (0, 0, 1.62), M['iron'], 14),
         cyl('Beacon', 0.06, 0.1, (0.68, 0.68, 1.62), M['lamp_amber'], 10),
         box('Plate', (0.5, 0.012, 0.14), (0, -0.856, 1.46), M['cream'], 0.0)]
    p += [box('Leg', (0.16, 0.16, 1.1), (sx * 0.74, sy * 0.74, 0.86), M['yellow'], 0.03) for sx in (-1, 1) for sy in (-1, 1)]
    # kryssstag mellan benen
    for sx in (-1, 1):
        p.append(pipe('Brace', (sx * 0.74, -0.7, 0.4), (sx * 0.74, 0.7, 1.3), 0.03, M['iron'], 6))
        p.append(pipe('Brace', (sx * 0.74, 0.7, 0.4), (sx * 0.74, -0.7, 1.3), 0.03, M['iron'], 6))
    p.append(pipe('Brace', (-0.7, -0.74, 0.4), (0.7, -0.74, 1.3), 0.03, M['iron'], 6))
    p.append(pipe('Brace', (0.7, -0.74, 0.4), (-0.7, -0.74, 1.3), 0.03, M['iron'], 6))
    p += [box('Hazard', (0.14, 1.72, 0.21), (-0.6 + i * 0.3, 0, 1.46), M['rubber'], 0.0, (0, 0, math.radians(35))) for i in range(5)]
    p += [box('Fin', (0.72, 0.02, 0.36), (0, -0.2 - i * 0.07, 1.78), M['iron'], 0.0) for i in range(6)]
    # stege
    p += [box('Rail', (0.03, 0.03, 1.3), (x, -0.86, 0.85), M['chrome'], 0.0) for x in (0.4, 0.62)]
    p += [box('Rung', (0.22, 0.03, 0.03), (0.51, -0.86, 0.4 + i * 0.2), M['chrome'], 0.0) for i in range(6)]
    p += chute4(0.96, 0.44)
    p += bolts(corners(0.8, 0.8), 0.31)
    join(p, 'Body')
    head = cyl('Head', 0.3, 0.9, (0, 0, 0.78), M['steel'], 10, bevel=0.02)
    bit = cyl('Bit', 0.32, 0.45, (0, 0, 0.1), M['iron'], 8, r2=0.02)
    flutes = [box('Flute', (0.1, 0.66, 0.08), (0, 0, 0.45 + i * 0.2), M['chrome'], 0.0, (0, 0.35, i * 1.05)) for i in range(4)]
    teeth = [box('Tooth', (0.08, 0.08, 0.12), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.3), M['yellow'], 0.0, (0, 0, a)) for a in (0, 1.57, 3.14, 4.71)]
    join([head, bit] + flutes + teeth, 'Head')
    export('drill')


# ---------- band och logistik ----------
def belt4():
    clear()
    parts = [box('Rail', (0.1, 1.0, 0.2), (x, 0, 0.1), M['steel'], 0.02) for x in (-0.45, 0.45)]
    parts += [box('Guard', (0.03, 1.0, 0.05), (x, 0, 0.225), M['yellow'], 0.0) for x in (-0.47, 0.47)]
    parts += [box('Foot', (0.96, 0.1, 0.06), (0, y, 0.03), M['dark'], 0.0) for y in (-0.3, 0.3)]
    parts += [cyl('Roller', 0.06, 0.8, (0, y, 0.12), M['iron'], 8, (0, math.pi / 2, 0)) for y in (-0.42, 0.0, 0.42)]
    parts += [cyl('Bolt', 0.025, 0.012, (x, y, 0.12), M['chrome'], 6, (0, math.pi / 2, 0)) for x in (-0.505, 0.505) for y in (-0.3, 0.3)]
    join(parts, 'Frame')
    box('Surface', (0.8, 1.0, 0.04), (0, 0, 0.16), M['belt_surface'], 0.0)
    export('belt')


def bridge4():
    clear()
    box('Under', (0.8, 1.0, 0.04), (0, 0, 0.16), M['belt_surface'], 0.0)
    parts = [box('Rail', (0.1, 1.0, 0.2), (x, 0, 0.1), M['steel'], 0.02) for x in (-0.45, 0.45)]
    parts += [box('Pillar', (0.1, 0.1, 0.58), (sx * 0.45, sy * 0.45, 0.29), M['yellow'], 0.02) for sx in (-1, 1) for sy in (-1, 1)]
    parts += [box('DeckRail', (1.0, 0.1, 0.12), (0, y, 0.6), M['yellow'], 0.02) for y in (-0.45, 0.45)]
    parts += [box('Guard', (1.0, 0.03, 0.05), (0, y, 0.685), M['rubber'], 0.0) for y in (-0.47, 0.47)]
    parts += [pipe('Brace', (sx * 0.45, -0.4, 0.22), (sx * 0.45, 0.4, 0.52), 0.02, M['iron'], 6) for sx in (-1, 1)]
    parts += [cyl('Bolt', 0.03, 0.02, (sx * 0.45, sy * 0.45, 0.59), M['chrome'], 6) for sx in (-1, 1) for sy in (-1, 1)]
    join(parts, 'Frame')
    box('Surface', (1.0, 0.8, 0.04), (0, 0, 0.56), M['belt_surface'], 0.0)
    export('bridge')


def splitter4():
    clear()
    p = [box('Base', (0.92, 0.92, 0.26), (0, 0, 0.13), M['dark'], 0.04),
         box('Top', (0.8, 0.8, 0.18), (0, 0, 0.35), M['yellow'], 0.05),
         cyl('Hub', 0.2, 0.08, (0, 0, 0.47), M['iron'], 14),
         cyl('HubCap', 0.1, 0.04, (0, 0, 0.52), M['lamp_amber'], 10)]
    p += [box('Out', (0.24, 0.2, 0.12), (x, y, 0.4), M['white'], 0.02) for x, y in ((0, 0.4), (-0.4, 0), (0.4, 0))]
    p += [box('Vane', (0.04, 0.3, 0.04), (0, 0.17, 0.47), M['chrome'], 0.0),
          box('Vane', (0.3, 0.04, 0.04), (-0.17, 0, 0.47), M['chrome'], 0.0),
          box('Vane', (0.3, 0.04, 0.04), (0.17, 0, 0.47), M['chrome'], 0.0)]
    p += bolts(corners(0.34, 0.34), 0.445, M['chrome'], 0.022, 0.02)
    join(p, 'Body')
    export('splitter')


def sorter4():
    clear()
    p = [box('Base', (0.92, 0.92, 0.26), (0, 0, 0.13), M['dark'], 0.04),
         box('Top', (0.8, 0.8, 0.18), (0, 0, 0.35), M['purple'], 0.05),
         box('Eye', (0.16, 0.1, 0.1), (-0.2, -0.25, 0.49), M['iron'], 0.01),
         box('EyeLens', (0.1, 0.012, 0.05), (-0.2, -0.305, 0.49), M['screen'], 0.0),
         cyl('Flap', 0.03, 0.34, (0.0, 0.1, 0.47), M['chrome'], 8, (0, math.pi / 2, math.radians(40)))]
    p += [box('Out', (0.24, 0.2, 0.12), (x, y, 0.4), M['white'], 0.02) for x, y in ((0, 0.4), (-0.4, 0))]
    p += bolts(corners(0.34, 0.34), 0.445, M['chrome'], 0.022, 0.02)
    join(p, 'Body')
    box('Filter', (0.3, 0.3, 0.1), (0.2, -0.2, 0.5), mat('filter', (1, 1, 1), 0.4), 0.02)
    export('sorter')


def hatch4():
    clear()
    p = [box('Rim', (0.94, 0.94, 0.25), (0, 0, 0.125), M['wood_dark'], 0.03),
         box('Inner', (0.7, 0.7, 0.05), (0, 0, 0.24), M['dark'], 0.0),
         box('Lid', (0.8, 0.06, 0.6), (0, -0.44, 0.52), M['wood'], 0.02, (math.radians(-12), 0, 0)),
         box('Brace', (0.7, 0.03, 0.06), (0, -0.4, 0.5), M['wood_dark'], 0.0, (math.radians(-12), 0, 0))]
    p += [box('Hinge', (0.1, 0.08, 0.06), (x, -0.44, 0.26), M['iron'], 0.0) for x in (-0.25, 0.25)]
    p += [box('Corner', (0.1, 0.1, 0.27), (sx * 0.43, sy * 0.43, 0.135), M['iron'], 0.0) for sx in (-1, 1) for sy in (-1, 1)]
    p += chute4(0.48)
    join(p, 'Body')
    box('Fill', (0.6, 0.6, 0.3), (0, 0, 0.12), mat('fill', (1, 1, 1), 0.6), 0.03)
    export('hatch')


def store4():
    clear()
    p = [box('Bin', (0.92, 0.92, 0.6), (0, 0, 0.3), M['yellow'], 0.05),
         box('Lid', (0.96, 0.96, 0.06), (0, 0, 0.63), M['dark'], 0.02),
         box('Slot', (0.5, 0.3, 0.02), (0, 0, 0.665), M['iron'], 0.0),
         box('Label', (0.4, 0.012, 0.2), (0, -0.466, 0.36), M['cream'], 0.0),
         box('Arrow', (0.1, 0.014, 0.1), (0, -0.47, 0.36), M['blue'], 0.0)]
    p += [box('Rib', (0.05, 0.94, 0.5), (x, 0, 0.3), M['yellow'], 0.01) for x in (-0.3, 0.3)]
    p += [box('Handle', (0.03, 0.2, 0.04), (x, 0, 0.5), M['iron'], 0.0) for x in (-0.48, 0.48)]
    p += [cyl('Wheel', 0.06, 0.05, (sx * 0.36, sy * 0.36, 0.03), M['rubber'], 8, (0, math.pi / 2, 0)) for sx in (-1, 1) for sy in (-1, 1)]
    join(p, 'Body')
    export('store')


# ---------- container, bänk, lastkaj ----------
def container4():
    clear()
    w, d, h = 4.8, 3.8, 2.2
    band = cmat('container_band', '6fa3c8', 0.5, 0.3)
    p = [box('Shell', (w, d, h), (0, 0, h / 2), M['container'], 0.08),
         box('Band', (w + 0.02, d + 0.02, 0.3), (0, 0, 1.55), band, 0.0),
         box('Roof', (w - 0.6, d - 0.6, 0.12), (0, 0, h + 0.06), M['dark'], 0.03),
         cyl('Vent', 0.35, 0.3, (1.2, 0.5, h + 0.25), M['steel'], 16, bevel=0.02),
         cyl('VentCap', 0.42, 0.05, (1.2, 0.5, h + 0.44), M['iron'], 16),
         box('AC', (0.9, 0.7, 0.36), (1.45, -1.0, h + 0.28), M['cream'], 0.04),
         cyl('ACFan', 0.26, 0.03, (1.45, -1.0, h + 0.47), M['iron'], 14),
         box('ACGrill', (0.6, 0.04, 0.04), (1.45, -1.0, h + 0.49), M['chrome'], 0.0),
         box('ACGrill', (0.04, 0.6, 0.04), (1.45, -1.0, h + 0.49), M['chrome'], 0.0),
         pipe('Duct', (1.45, -0.65, h + 0.25), (1.25, 0.2, h + 0.25), 0.07, M['steel']),
         pipe('Cable', (-1.6, -1.1, h + 0.14), (1.0, -1.1, h + 0.14), 0.03, M['rubber'], 6),
         box('Panel', (0.5, 0.06, 0.6), (-1.6, -d / 2 - 0.02, 1.0), M['iron'], 0.02),
         box('PanelScr', (0.34, 0.012, 0.2), (-1.6, -d / 2 - 0.056, 1.12), M['screen'], 0.0),
         box('Plate', (0.5, 0.012, 0.22), (0.4, -d / 2 - 0.012, 0.5), M['cream'], 0.0),
         box('Warn', (0.26, 0.012, 0.26), (1.5, -d / 2 - 0.012, 0.7), M['yellow'], 0.0),
         # dörrar på östra gaveln med låsstänger
         box('Door', (0.05, 1.7, 1.9), (w / 2 + 0.01, -0.88, 1.05), M['container'], 0.02),
         box('Door', (0.05, 1.7, 1.9), (w / 2 + 0.01, 0.88, 1.05), M['container'], 0.02)]
    p += [cyl('LockRod', 0.03, 1.9, (w / 2 + 0.06, y, 1.05), M['chrome'], 8) for y in (-1.3, -0.45, 0.45, 1.3)]
    p += [box('LockHandle', (0.04, 0.3, 0.05), (w / 2 + 0.08, y, 1.0), M['iron'], 0.0) for y in (-1.3, -0.45, 0.45, 1.3)]
    p += [box('Rib', (0.08, d + 0.04, h - 0.3), (-w / 2 + 0.4 + i * 0.5, 0, h / 2), M['container'], 0.02) for i in range(9)]
    p += [box('Trim', (w + 0.06, 0.12, 0.12), (0, y, z), M['container_trim'], 0.02) for y in (-d / 2, d / 2) for z in (0.06, h - 0.06)]
    p += [box('Trim', (0.12, d + 0.06, 0.12), (x, 0, z), M['container_trim'], 0.02) for x in (-w / 2, w / 2) for z in (0.06, h - 0.06)]
    p += [box('Post', (0.14, 0.14, h), (x, y, h / 2), M['container_trim'], 0.02) for x in (-w / 2, w / 2) for y in (-d / 2, d / 2)]
    p += [box('Casting', (0.22, 0.22, 0.18), (x, y, z), M['iron'], 0.02) for x in (-w / 2, w / 2) for y in (-d / 2, d / 2) for z in (0.09, h - 0.09)]
    # stege på västra gaveln
    p += [box('LRail', (0.04, 0.04, h), (-w / 2 - 0.06, y, h / 2), M['chrome'], 0.0) for y in (-0.25, 0.25)]
    p += [box('LRung', (0.04, 0.5, 0.04), (-w / 2 - 0.06, 0, 0.3 + i * 0.3), M['chrome'], 0.0) for i in range(7)]
    join(p, 'Body')
    cyl('Lamp', 0.16, 0.2, (-1.6, -1.1, h + 0.2), M['green_lamp'], 16)
    export('container')


def workbench4():
    clear()
    p = [box('Top', (4.6, 3.4, 0.16), (0, 0, 0.95), M['wood'], 0.03),
         box('Shelf', (4.2, 3.0, 0.08), (0, 0, 0.3), M['wood_dark'], 0.02),
         box('Blueprint', (1.6, 1.1, 0.01), (-0.6, 0.2, 1.04), cmat('plan', '225982'), 0.0, (0, 0, math.radians(-8))),
         box('Blueprint2', (0.9, 0.6, 0.01), (0.7, -0.6, 1.04), M['cream'], 0.0, (0, 0, math.radians(14))),
         box('Vise', (0.5, 0.35, 0.3), (1.7, -1.2, 1.18), M['steel'], 0.04),
         cyl('ViseScrew', 0.03, 0.5, (1.7, -1.5, 1.2), M['chrome'], 8, (math.pi / 2, 0, 0)),
         cyl('LampPole', 0.04, 0.9, (1.9, 1.3, 1.48), M['steel'], 8),
         cyl('LampHead', 0.22, 0.2, (1.75, 1.15, 1.9), M['yellow'], 12, (math.radians(30), 0, 0), r2=0.12),
         cyl('LampBulb', 0.1, 0.03, (1.72, 1.1, 1.82), M['lamp_white'], 10, (math.radians(30), 0, 0)),
         # verktygstavla längs norra kanten
         box('Board', (3.4, 0.06, 0.9), (-0.4, 1.66, 1.5), M['wood_dark'], 0.02),
         box('Hammer', (0.06, 0.03, 0.4), (-1.6, 1.62, 1.5), M['wood'], 0.0),
         box('HammerHead', (0.2, 0.05, 0.08), (-1.6, 1.62, 1.72), M['iron'], 0.0),
         box('Saw', (0.5, 0.02, 0.14), (-0.9, 1.62, 1.6), M['chrome'], 0.0),
         box('SawGrip', (0.14, 0.04, 0.16), (-1.2, 1.62, 1.6), M['red'], 0.0),
         box('Wrench', (0.05, 0.02, 0.44), (-0.3, 1.62, 1.5), M['chrome'], 0.0, (0, math.radians(20), 0)),
         box('Wrench', (0.05, 0.02, 0.36), (0.0, 1.62, 1.5), M['chrome'], 0.0, (0, math.radians(-15), 0)),
         cyl('Reel', 0.16, 0.06, (0.6, 1.62, 1.55), M['copper'], 12, (math.pi / 2, 0, 0)),
         box('Mug', (0.1, 0.1, 0.12), (-1.9, -1.2, 1.09), M['cream'], 0.02),
         box('Toolbox', (0.6, 0.3, 0.26), (-1.5, -0.9, 1.16), M['red'], 0.03),
         box('ToolboxGrip', (0.3, 0.04, 0.05), (-1.5, -0.9, 1.31), M['iron'], 0.0),
         cyl('Stool', 0.24, 0.06, (0.4, -2.1, 0.62), M['wood'], 12),
         box('Drawer', (1.0, 0.06, 0.3), (-1.2, -1.72, 0.7), M['wood_dark'], 0.01),
         box('Drawer', (1.0, 0.06, 0.3), (1.2, -1.72, 0.7), M['wood_dark'], 0.01)]
    p += [cyl('Knob', 0.03, 0.04, (x, -1.76, 0.7), M['chrome'], 8, (math.pi / 2, 0, 0)) for x in (-1.2, 1.2)]
    p += [cyl('StoolLeg', 0.025, 0.6, (0.4 + sx * 0.14, -2.1 + sy * 0.14, 0.3), M['iron'], 6) for sx in (-1, 1) for sy in (-1, 1)]
    p += [box('Leg', (0.18, 0.18, 0.9), (sx * 2.1, sy * 1.5, 0.45), M['wood_dark'], 0.02) for sx in (-1, 1) for sy in (-1, 1)]
    p += [box('Plank', (4.6, 0.015, 0.165), (0, -1.7 + i * 0.57, 0.951), M['wood_dark'], 0.0) for i in range(1, 6)]
    p += [box('Crate', (0.5, 0.5, 0.45), (-1.6 + i * 0.6, -1.1, 0.57), M['wood_dark'], 0.03) for i in range(2)]
    p += [box('Screw', (0.05, 0.05, 0.03), (0.2 + i * 0.12, 0.9 + (i % 2) * 0.1, 1.045), M['chrome'], 0.0) for i in range(5)]
    # Ritning av tre maskiner och deras band. Samma vridning som arket.
    plan = Matrix.Translation((-0.6, 0.2, 1.05)) @ Matrix.Rotation(math.radians(-8), 4, 'Z')
    for x, y, w, h in ((-0.45, 0.16, 0.36, 0.35), (-0.45, -0.23, 0.36, 0.26), (0.32, 0, 0.58, 0.62)):
        for s in (-1, 1):
            p.append(box('Line', (w, 0.032, 0.007), plan @ Vector((x, y + s * h/2, 0)), M['paper'], 0, plan.to_euler()))
            p.append(box('Line', (0.032, h, 0.007), plan @ Vector((x + s * w/2, y, 0)), M['paper'], 0, plan.to_euler()))
    for y in (-0.23, 0.16):
        p.append(box('Route', (0.29, 0.04, 0.008), plan @ Vector((-0.12, y, 0)), M['screen'], 0, plan.to_euler()))
    p += [box('Pencil', (0.048, 0.86, 0.043), (0.46, 0.32, 1.052), M['yellow'], 0, (0, 0, 0.31)),
          box('ViseJaw', (0.49, 0.089, 0.07), (1.7, -1.32, 1.352), M['dark'], 0.01),
          box('ViseJaw', (0.49, 0.089, 0.07), (1.7, -1.08, 1.352), M['dark'], 0.01),
          pipe('LampArm', (1.9, 1.3, 1.9), (1.75, 1.15, 1.9), 0.038, M['iron'])]
    join(p, 'Body')
    export('workbench')


def dock4():
    clear()
    sign = cmat('sign', '1e2c48', 0.4, 0.2, '3a6ad0', 0.5)
    p = [box('Platform', (2.0, 4.0, 0.5), (0, 0, 0.25), M['concrete'], 0.04),
         box('Edge', (0.1, 4.0, 0.02), (-0.95, 0, 0.51), M['yellow'], 0.0),
         box('Roof', (2.7, 4.5, 0.1), (0.3, 0, 3.0), M['steel'], 0.03),
         box('RoofTrim', (2.74, 4.54, 0.06), (0.3, 0, 2.93), M['iron'], 0.0),
         box('Sign', (0.1, 2.2, 0.6), (-0.95, 0, 2.5), sign, 0.02),
         box('SignStripe', (0.11, 2.2, 0.06), (-0.95, 0, 2.26), M['yellow'], 0.0),
         box('Step', (0.5, 0.8, 0.25), (-1.25, 1.5, 0.125), M['concrete'], 0.02),
         box('Scale', (0.9, 0.9, 0.04), (0.2, -1.2, 0.52), M['iron'], 0.0),
         box('ScalePost', (0.06, 0.06, 0.8), (0.72, -1.72, 0.9), M['iron'], 0.0),
         box('ScaleScr', (0.2, 0.03, 0.14), (0.72, -1.74, 1.3), M['screen'], 0.0)]
    p += [box('Bumper', (0.12, 0.3, 0.3), (0.98, y, 0.35), M['rubber'], 0.02) for y in (-1.2, 1.2)]
    p += [box('Post', (0.12, 0.12, 2.5), (x, y, 1.75), M['steel'], 0.01) for x in (-0.9, 1.5) for y in (-2.0, 2.0)]
    p += [box('Beam', (2.5, 0.08, 0.14), (0.3, y, 2.86), M['iron'], 0.0) for y in (-2.0, -0.7, 0.7, 2.0)]
    p += [box('Light', (0.5, 0.12, 0.05), (0.3, y, 2.78), M['lamp_white'], 0.0) for y in (-1.3, 0.0, 1.3)]
    p += [cyl('Roller', 0.05, 0.8, (-0.3, -1.6 + i * 0.14, 0.56), M['chrome'], 8, (0, math.pi / 2, 0)) for i in range(8)]
    p += [box('RollerRail', (0.04, 1.2, 0.08), (x, -1.1, 0.54), M['iron'], 0.0) for x in (-0.72, 0.12)]
    p += [cyl('Bollard', 0.07, 0.6, (-1.1, y, 0.3), M['yellow'], 8) for y in (-1.9, 1.9)]
    p += [box('Crate', (0.5, 0.5, 0.45), (0.5, 1.2 + i * 0.05, 0.73 + i * 0.46), M['wood_dark'], 0.02) for i in range(2)]
    p.append(box('Crate', (0.5, 0.5, 0.45), (-0.1, 1.5, 0.73), M['wood'], 0.02))
    # Räfflad baldakin, takljus och stoppklossar för bilen.
    for i in range(-4, 5):
        p.append(box('Seam', (2.65, 0.043, 0.032), (0.3, i * 0.5, 3.06), M['iron'], 0.008))
    for s in (-1, 1):
        p += [box('Skylight', (1.47, 0.72, 0.075), (0.28, s * 0.97, 3.094), M['dark'], 0.023),
              box('CanopyEdge', (2.76, 0.08, 0.14), (0.3, s * 2.25, 2.992), M['yellow'], 0.012),
              box('PostFoot', (0.24, 0.24, 0.58), (1.5, s * 2, 0.29), M['iron'], 0.01),
              box('Bollard', (0.18, 0.18, 0.28), (1.5, s * 2, 0.67), M['yellow'], 0.01)]
        for i in range(-2, 3):
            p.append(box('Pane', (0.247, 0.588, 0.036), (0.28 + i * 0.275, s * 0.97, 3.142),
                         cmat('daylight', '76bbd4', 0.27, 0.3), 0.01))
        for i in range(5):
            p.append(box('Bumper', (0.12, 0.18, 0.19), (1.037, s * (0.2 + i * 0.18), 0.47),
                         M['yellow'] if i % 2 else M['iron'], 0))
    join(p, 'Body')
    export('dock')


# ---------- natur och föremål till världen ----------
def trees4():
    clear()
    t = cyl('Trunk', 0.12, 0.7, (0, 0, 0.35), M['trunk'], 8)
    cones = [cyl('Needles', 0.8 - i * 0.17, 0.85, (0, 0, 0.8 + i * 0.48), M['pine'] if i % 2 == 0 else M['leaf_dark'], 9,
                 (0, 0, i * 0.5), r2=0.06) for i in range(4)]
    join([t] + cones, 'Tree')
    export('tree')
    clear()
    parts = [cyl('Trunk', 0.07, 1.6, (0, 0, 0.8), M['birch'], 8)]
    parts += [box('Mark', (0.15, 0.15, 0.03), (0, 0, z), M['dark'], 0.0) for z in (0.4, 0.75, 1.1)]
    random.seed(31)
    for i in range(5):
        a = i * 1.26
        o = sphere('Crown', 0.42 + random.random() * 0.14, (math.cos(a) * 0.3, math.sin(a) * 0.3, 1.75 + (i % 2) * 0.3),
                   M['leaf'] if i % 2 else M['leaf_dark'], 1, (1, 1, 0.85))
        bpy.ops.object.shade_flat()
        parts.append(o)
    top = sphere('Crown', 0.45, (0, 0, 2.3), M['leaf'], 1, (1, 1, 0.9))
    bpy.ops.object.shade_flat()
    join(parts + [top], 'Birch')
    export('birch')
    clear()
    parts = []
    random.seed(33)
    for i in range(4):
        a = i * 1.57 + 0.4
        o = sphere('Leafs', 0.22 + random.random() * 0.1, (math.cos(a) * 0.2, math.sin(a) * 0.2, 0.2 + random.random() * 0.08),
                   M['leaf_dark'] if i % 2 else M['leaf'], 1, (1, 1, 0.75))
        bpy.ops.object.shade_flat()
        parts.append(o)
    parts += [sphere('Berry', 0.03, (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.3), M['lamp_red'], 1) for a in (0.3, 2.2, 4.4)]
    join(parts, 'Bush')
    export('bush')
    clear()
    join([cyl('Stump', 0.2, 0.26, (0, 0, 0.13), M['trunk'], 10, r2=0.17),
          cyl('Rings', 0.15, 0.01, (0, 0, 0.265), M['wood'], 10),
          box('Root', (0.5, 0.1, 0.08), (0, 0, 0.04), M['trunk'], 0.0, (0, 0, 0.5)),
          box('Root', (0.1, 0.46, 0.08), (0, 0, 0.04), M['trunk'], 0.0, (0, 0, 0.3))], 'Stump')
    export('stump')
    clear()
    logs = [cyl('Log', 0.12, 1.3, (0, y, 0.12), M['trunk'], 8, (0, math.pi / 2, 0)) for y in (-0.13, 0.13)]
    logs.append(cyl('Log', 0.12, 1.3, (0, 0, 0.33), M['trunk'], 8, (0, math.pi / 2, 0)))
    logs += [cyl('End', 0.1, 0.01, (x, y, z), M['wood'], 8, (0, math.pi / 2, 0)) for x in (-0.655, 0.655) for y, z in ((-0.13, 0.12), (0.13, 0.12), (0, 0.33))]
    join(logs, 'Logs')
    export('logs')


def props4():
    clear()
    p = [box('Crate', (0.7, 0.7, 0.6), (0, 0, 0.3), M['wood'], 0.02)]
    p += [box('Slat', (0.74, 0.06, 0.06), (0, y, z), M['wood_dark'], 0.0) for y in (-0.33, 0.33) for z in (0.06, 0.54)]
    p += [box('Slat', (0.06, 0.74, 0.06), (x, 0, z), M['wood_dark'], 0.0) for x in (-0.33, 0.33) for z in (0.06, 0.54)]
    p += [box('Slat', (0.06, 0.06, 0.6), (x, y, 0.3), M['wood_dark'], 0.0) for x in (-0.33, 0.33) for y in (-0.33, 0.33)]
    join(p, 'Crate')
    export('crate')
    clear()
    p = [cyl('Barrel', 0.28, 0.8, (0, 0, 0.4), M['blue'], 14, bevel=0.02)]
    p += [cyl('Hoop', 0.295, 0.04, (0, 0, z), M['iron'], 14) for z in (0.12, 0.4, 0.68)]
    p.append(cyl('Plug', 0.04, 0.03, (0.12, 0, 0.81), M['chrome'], 8))
    join(p, 'Barrel')
    export('barrel')
    clear()
    p = [box('Board', (1.1, 0.14, 0.03), (0, -0.4 + i * 0.2, 0.135), M['wood'], 0.0) for i in range(5)]
    p += [box('Runner', (0.1, 0.9, 0.1), (x, 0, 0.05), M['wood_dark'], 0.0) for x in (-0.45, 0, 0.45)]
    p += [box('Sack', (0.5, 0.36, 0.2), (-0.2, 0, 0.25), M['cream'], 0.06),
          box('Sack', (0.5, 0.36, 0.2), (0.24, 0.1, 0.25), M['cream'], 0.06),
          box('Sack', (0.5, 0.36, 0.2), (0.0, 0.05, 0.44), M['cream'], 0.06)]
    join(p, 'Pallet')
    export('pallet')
    clear()
    p = [cyl('Pole', 0.05, 3.2, (0, 0, 1.6), M['iron'], 8),
         cyl('Foot', 0.14, 0.14, (0, 0, 0.07), M['concrete'], 10),
         box('Arm', (0.7, 0.06, 0.06), (0.32, 0, 3.17), M['iron'], 0.0),
         box('Head', (0.34, 0.16, 0.07), (0.6, 0, 3.12), M['iron'], 0.02)]
    join(p, 'Body')
    box('Lamp', (0.26, 0.11, 0.03), (0.6, 0, 3.075), M['lamp_white'], 0.0)
    export('lamp_post')
    clear()
    p = [box('Post', (0.08, 0.08, 1.1), (x, 0, 0.55), M['iron'], 0.0) for x in (-1.0, 1.0)]
    p += [box('Rail', (2.0, 0.04, 0.05), (0, 0, z), M['iron'], 0.0) for z in (0.25, 1.05)]
    p += [pipe('Wire', (-1.0 + i * 0.25, 0, 0.25), (-1.0 + i * 0.25 + 0.25, 0, 1.05), 0.008, M['chrome'], 4) for i in range(8)]
    p += [pipe('Wire', (-1.0 + i * 0.25 + 0.25, 0, 0.25), (-1.0 + i * 0.25, 0, 1.05), 0.008, M['chrome'], 4) for i in range(8)]
    join(p, 'Fence')
    export('fence')
    clear()
    p = [box('Upright', (0.06, 0.06, 1.9), (x, y, 0.95), M['iron'], 0.0) for x in (-0.95, 0.95) for y in (-0.25, 0.25)]
    p += [box('Shelf', (2.0, 0.6, 0.05), (0, 0, z), M['steel'], 0.0) for z in (0.25, 0.85, 1.45)]
    random.seed(41)
    cols = [M['wood'], M['blue'], M['red'], M['cream'], M['green'], M['yellow']]
    for z in (0.275, 0.875, 1.475):
        x = -0.85
        while x < 0.8:
            wdt = 0.2 + random.random() * 0.25
            hgt = 0.18 + random.random() * 0.3
            p.append(box('Item', (wdt, 0.4, hgt), (x + wdt / 2, 0, z + hgt / 2), cols[int(random.random() * 6) % 6], 0.01))
            x += wdt + 0.05
    join(p, 'Shelf')
    export('shelf')


def forklift4():
    clear()
    p = [box('Chassis', (0.9, 1.5, 0.45), (0, -0.1, 0.45), M['yellow'], 0.06),
         box('Counter', (0.9, 0.4, 0.5), (0, -0.75, 0.6), M['iron'], 0.05),
         box('Seat', (0.4, 0.4, 0.1), (0, -0.25, 0.75), M['rubber'], 0.03),
         box('SeatBack', (0.4, 0.08, 0.4), (0, -0.45, 0.95), M['rubber'], 0.03),
         cyl('Wheel', 0.06, 0.3, (0, 0.2, 1.0), M['iron'], 10, (math.radians(60), 0, 0)),
         box('RoofBar', (0.9, 0.9, 0.05), (0, -0.2, 1.75), M['iron'], 0.01),
         box('Mast', (0.08, 0.1, 1.9), (-0.3, 0.7, 1.0), M['iron'], 0.0),
         box('Mast', (0.08, 0.1, 1.9), (0.3, 0.7, 1.0), M['iron'], 0.0),
         box('Carriage', (0.8, 0.06, 0.5), (0, 0.78, 0.5), M['iron'], 0.0),
         box('Fork', (0.1, 0.9, 0.05), (-0.25, 1.25, 0.2), M['chrome'], 0.0),
         box('Fork', (0.1, 0.9, 0.05), (0.25, 1.25, 0.2), M['chrome'], 0.0),
         cyl('Beacon', 0.06, 0.1, (0.3, -0.5, 1.83), M['lamp_amber'], 10)]
    p += [box('RoofPost', (0.05, 0.05, 1.0), (sx * 0.42, y, 1.25), M['iron'], 0.0) for sx in (-1, 1) for y in (-0.62, 0.22)]
    p += [cyl('Tyre', 0.24, 0.2, (sx * 0.46, y, 0.24), M['rubber'], 14, (0, math.pi / 2, 0)) for sx in (-1, 1) for y in (-0.55, 0.45)]
    # Hydraulcylinder och ryggstöd sitter mellan de båda lyftskenorna.
    p += [box('Cross', (0.66, 0.1, 0.105), (0, 0.7, 1.87), M['yellow'], 0.01),
          cyl('Hydraulic', 0.078, 0.96, (0, 0.65, 0.75), M['dark'], 10),
          cyl('Rod', 0.04, 0.68, (0, 0.65, 1.53), M['steel'], 10),
          box('Guard', (0.81, 0.05, 0.07), (0, 0.805, 1.14), M['yellow'], 0),
          box('Dash', (0.63, 0.13, 0.25), (0, 0.37, 0.85), M['dark'], 0.03),
          cyl('Steering', 0.15, 0.036, (0, 0.066, 1.085), M['rubber'], 12, (math.radians(56), 0, 0)),
          box('Tail', (0.62, 0.025, 0.095), (0, -0.948, 0.71), M['yellow'], 0)]
    for i in range(-2, 3):
        p += [box('Rail', (0.033, 0.045, 0.48), (i * 0.19, 0.8, 0.91), M['iron'], 0),
              box('Rib', (0.044, 0.75, 0.022), (i * 0.16, -0.2, 1.78), M['steel'], 0)]
    for s in (-1, 1):
        p += [box('ForkHeel', (0.1, 0.06, 0.39), (s * 0.25, 0.813, 0.39), M['steel'], 0),
              box('Jack', (0.04, 0.043, 1.14), (s * 0.3, 0.76, 1.28), M['steel'], 0),
              box('Fender', (0.23, 0.64, 0.08), (s * 0.462, 0.38, 0.54), M['yellow'], 0.02),
              box('Light', (0.15, 0.08, 0.09), (s * 0.34, 0.26, 1.72), M['lamp_white'], 0),
              box('Rear', (0.12, 0.035, 0.085), (s * 0.344, -0.95, 0.71), M['lamp_red'], 0)]
        for y in (-0.55, 0.45):
            p += [cyl('Rim', 0.14, 0.035, (s * 0.56, y, 0.24), M['steel'], 12, (0, math.pi / 2, 0)),
                  cyl('Nut', 0.068, 0.044, (s * 0.577, y, 0.24), M['yellow'], 8, (0, math.pi / 2, 0))]
    join(p, 'Forklift')
    export('forklift')


# ---------- gubben och hackan ----------
def limb(name, parts):
    """Slå ihop en kroppsdel. Första delen bär leden (origo), resten är detaljer."""
    return join(parts, name)


def player4():
    # Leder som spelet rör på: Hips -> LegX -> ShinX; Hips -> Torso -> ArmX -> ForeX; Torso -> Head;
    # Torso -> Pack -> (PackLoad, Antenna).
    clear()
    suit = M['orange']
    suit_dark = cmat('suit_dark', 'c05a1c', 0.7, 0.0)
    reflex = cmat('reflex', 'f4f0c8', 0.3, 0.2, 'f4f0c8', 0.5)
    canvas = cmat('canvas', '55604e', 0.9, 0.0)
    canvas_dark = cmat('canvas_dark', '3d463a', 0.9, 0.0)
    leather = cmat('leather', '6b4a2e', 0.8, 0.0)
    hair = cmat('hair', '5a3a22', 0.9, 0.0)
    root = empty('Player', (0, 0, 0))
    hips = empty('Hips', (0, 0, 0.52))
    attach(hips, root)
    belt = [box('Belt', (0.45, 0.28, 0.08), (0, 0, 0.53), M['dark'], 0.02),
            box('Buckle', (0.09, 0.02, 0.06), (0, 0.145, 0.53), M['chrome'], 0.0),
            box('Pouch', (0.1, 0.07, 0.11), (-0.17, 0.15, 0.5), leather, 0.02),
            box('PouchFlap', (0.105, 0.075, 0.03), (-0.17, 0.155, 0.545), M['wood_dark'], 0.0),
            box('Pouch', (0.09, 0.07, 0.1), (0.2, 0.12, 0.5), leather, 0.02),
            box('HammerGrip', (0.03, 0.03, 0.2), (0.25, -0.02, 0.44), M['wood'], 0.0),
            box('HammerHead', (0.05, 0.1, 0.045), (0.25, -0.02, 0.55), M['iron'], 0.0),
            box('Seat', (0.42, 0.26, 0.1), (0, 0, 0.47), suit, 0.03)]
    attach(join(belt, 'Belt'), hips)
    for side, x in (('L', -0.12), ('R', 0.12)):
        sx = -1 if side == 'L' else 1
        thigh = limb('Leg' + side, [
            pivot_box('Thigh', (0.165, 0.185, 0.27), (x, 0, 0.52), (0, 0, -0.13), suit),
            box('Pocket', (0.03, 0.13, 0.13), (x + sx * 0.085, 0, 0.38), suit_dark, 0.01),
            box('PocketFlap', (0.035, 0.135, 0.03), (x + sx * 0.087, 0, 0.44), suit_dark, 0.0)])
        attach(thigh, hips)
        shin = limb('Shin' + side, [
            pivot_box('ShinB', (0.15, 0.17, 0.2), (x, 0, 0.27), (0, 0, -0.09), suit),
            box('Knee', (0.165, 0.06, 0.1), (x, 0.085, 0.27), M['dark'], 0.025),
            box('KneeCap', (0.11, 0.03, 0.06), (x, 0.115, 0.27), M['iron'], 0.01),
            box('Reflex', (0.155, 0.175, 0.025), (x, 0, 0.16), reflex, 0.0),
            box('Cuff', (0.17, 0.19, 0.04), (x, 0, 0.12), M['dark'], 0.01),
            box('Boot', (0.17, 0.2, 0.09), (x, 0.0, 0.075), leather, 0.03),
            box('Toe', (0.17, 0.12, 0.075), (x, 0.13, 0.065), leather, 0.03),
            box('ToeCap', (0.172, 0.06, 0.06), (x, 0.165, 0.06), M['iron'], 0.02),
            box('Sole', (0.185, 0.33, 0.035), (x, 0.045, 0.018), M['rubber'], 0.01),
            box('Lace', (0.08, 0.02, 0.012), (x, 0.1, 0.108), M['cream'], 0.0),
            box('Lace', (0.08, 0.02, 0.012), (x, 0.06, 0.122), M['cream'], 0.0)])
        attach(shin, thigh)
    torso = limb('Torso', [
        pivot_box('Chest', (0.46, 0.28, 0.46), (0, 0, 0.54), (0, 0, 0.23), suit, 0.06),
        box('Zip', (0.02, 0.012, 0.4), (0, 0.142, 0.78), M['chrome'], 0.0),
        box('PocketL', (0.13, 0.02, 0.11), (-0.12, 0.142, 0.86), suit_dark, 0.01),
        box('PocketR', (0.13, 0.02, 0.11), (0.12, 0.142, 0.86), suit_dark, 0.01),
        box('FlapL', (0.135, 0.025, 0.03), (-0.12, 0.144, 0.91), suit_dark, 0.0),
        box('FlapR', (0.135, 0.025, 0.03), (0.12, 0.144, 0.91), suit_dark, 0.0),
        box('Patch', (0.09, 0.012, 0.035), (0.12, 0.156, 0.83), M['cream'], 0.0),
        box('Stripe', (0.47, 0.29, 0.045), (0, 0, 0.66), M['yellow'], 0.0),
        box('StripeW', (0.472, 0.292, 0.014), (0, 0, 0.66), reflex, 0.0),
        box('Stripe2', (0.47, 0.29, 0.03), (0, 0, 0.93), reflex, 0.0),
        box('StrapL', (0.05, 0.3, 0.42), (-0.15, 0, 0.79), M['dark'], 0.01),
        box('StrapR', (0.05, 0.3, 0.42), (0.15, 0, 0.79), M['dark'], 0.01),
        box('ChestClip', (0.3, 0.02, 0.03), (0, 0.152, 0.8), M['dark'], 0.0),
        box('Radio', (0.07, 0.04, 0.11), (-0.15, 0.165, 0.95), M['iron'], 0.01),
        cyl('RadioAnt', 0.008, 0.09, (-0.17, 0.165, 1.05), M['rubber'], 5),
        box('RadioLed', (0.02, 0.01, 0.02), (-0.14, 0.187, 0.98), M['lamp_red'], 0.0),
        box('Collar', (0.3, 0.25, 0.07), (0, 0, 1.01), suit_dark, 0.02),
        cyl('Neck', 0.07, 0.1, (0, 0.0, 1.04), M['skin'], 8)])
    attach(torso, hips)
    for side, x in (('L', -0.3), ('R', 0.3)):
        sx = -1 if side == 'L' else 1
        upper = limb('Arm' + side, [
            pivot_box('Upper', (0.13, 0.14, 0.24), (x, 0, 0.97), (0, 0, -0.11), suit),
            sphere('Shoulder', 0.095, (x, 0, 0.965), M['yellow'], 1, (1, 1.05, 0.8)),
            box('ArmStripe', (0.135, 0.145, 0.03), (x, 0, 0.82), reflex, 0.0),
            box('ArmPatch', (0.02, 0.07, 0.07), (x + sx * 0.068, 0, 0.9), M['blue'], 0.0)])
        attach(upper, torso)
        fparts = [pivot_box('Lower', (0.12, 0.13, 0.17), (x, 0, 0.74), (0, 0, -0.075), suit),
                  box('GloveCuff', (0.135, 0.145, 0.06), (x, 0, 0.59), M['dark'], 0.015),
                  box('Glove', (0.115, 0.13, 0.1), (x, 0.005, 0.515), leather, 0.035),
                  box('Thumb', (0.04, 0.05, 0.06), (x - sx * 0.06, 0.04, 0.52), leather, 0.015),
                  box('Knuckle', (0.118, 0.04, 0.03), (x, 0.055, 0.5), M['iron'], 0.01)]
        if side == 'L':
            fparts += [box('Wrist', (0.06, 0.15, 0.07), (x - 0.045, 0, 0.66), M['iron'], 0.01),
                       box('WristScr', (0.012, 0.1, 0.045), (x - 0.077, 0, 0.66), M['screen'], 0.0)]
        fore = limb('Fore' + side, fparts)
        attach(fore, upper)
    # huvud: ansikte, hjälm med kam, pannlampa, hörselkåpor och uppfällda glasögon
    head = limb('Head', [
        sphere('Skull', 0.165, (0, 0, 1.17), M['skin'], 2, (1, 1.02, 1.0)),
        box('EyeL', (0.03, 0.012, 0.035), (-0.06, 0.158, 1.18), M['dark'], 0.0),
        box('EyeR', (0.03, 0.012, 0.035), (0.06, 0.158, 1.18), M['dark'], 0.0),
        box('BrowL', (0.05, 0.012, 0.012), (-0.06, 0.16, 1.21), hair, 0.0),
        box('BrowR', (0.05, 0.012, 0.012), (0.06, 0.16, 1.21), hair, 0.0),
        box('Nose', (0.035, 0.04, 0.045), (0, 0.17, 1.15), M['skin'], 0.012),
        box('Mouth', (0.06, 0.01, 0.012), (0, 0.158, 1.1), M['brick'], 0.0),
        box('Beard', (0.2, 0.06, 0.06), (0, 0.11, 1.07), hair, 0.02),
        box('HairBack', (0.26, 0.08, 0.1), (0, -0.12, 1.12), hair, 0.03),
        sphere('Helmet', 0.2, (0, -0.01, 1.235), M['helmet'], 2, (1, 1.08, 0.78)),
        cyl('Brim', 0.225, 0.02, (0, 0.02, 1.215), M['helmet'], 16),
        box('Peak', (0.26, 0.12, 0.02), (0, 0.2, 1.21), M['helmet'], 0.008),
        box('Ridge', (0.05, 0.36, 0.04), (0, -0.01, 1.385), M['helmet'], 0.015),
        box('RidgeS', (0.34, 0.05, 0.03), (0, -0.01, 1.375), M['helmet'], 0.012),
        box('Sticker', (0.06, 0.012, 0.045), (-0.1, 0.185, 1.28), M['blue'], 0.0),
        box('Band', (0.41, 0.43, 0.025), (0, -0.01, 1.25), M['dark'], 0.0),
        box('LampHouse', (0.09, 0.06, 0.07), (0, 0.2, 1.29), M['iron'], 0.015),
        cyl('HeadLamp', 0.035, 0.02, (0, 0.235, 1.29), M['lamp'], 10, (math.pi / 2, 0, 0)),
        box('LampPack', (0.1, 0.05, 0.07), (0, -0.215, 1.27), M['iron'], 0.01),
        cyl('MuffL', 0.07, 0.05, (-0.185, 0.0, 1.17), M['yellow'], 10, (0, math.pi / 2, 0)),
        cyl('MuffR', 0.07, 0.05, (0.185, 0.0, 1.17), M['yellow'], 10, (0, math.pi / 2, 0)),
        box('MuffArmL', (0.02, 0.03, 0.12), (-0.2, 0.0, 1.24), M['dark'], 0.0),
        box('MuffArmR', (0.02, 0.03, 0.12), (0.2, 0.0, 1.24), M['dark'], 0.0),
        box('GoggleBand', (0.36, 0.05, 0.05), (0, 0.15, 1.33), M['rubber'], 0.01, (math.radians(-25), 0, 0)),
        box('GoggleL', (0.1, 0.03, 0.07), (-0.065, 0.185, 1.325), M['glass'], 0.02, (math.radians(-25), 0, 0)),
        box('GoggleR', (0.1, 0.03, 0.07), (0.065, 0.185, 1.325), M['glass'], 0.02, (math.radians(-25), 0, 0))])
    attach(head, torso)
    # ryggsäck: egen led så att den kan gunga
    pack = limb('Pack', [
        pivot_box('Bag', (0.38, 0.19, 0.4), (0, -0.145, 0.98), (0, -0.095, -0.2), canvas, 0.05),
        box('Frame', (0.42, 0.03, 0.5), (0, -0.155, 0.76), M['iron'], 0.01),
        box('Lid', (0.4, 0.21, 0.07), (0, -0.24, 0.985), canvas_dark, 0.03),
        box('LidStrap', (0.05, 0.22, 0.08), (-0.1, -0.24, 0.985), leather, 0.0),
        box('LidStrap', (0.05, 0.22, 0.08), (0.1, -0.24, 0.985), leather, 0.0),
        box('SideL', (0.07, 0.14, 0.2), (-0.22, -0.24, 0.7), canvas_dark, 0.025),
        box('SideR', (0.07, 0.14, 0.2), (0.22, -0.24, 0.7), canvas_dark, 0.025),
        box('Front', (0.24, 0.05, 0.18), (0, -0.345, 0.7), canvas_dark, 0.025),
        box('FrontClip', (0.06, 0.02, 0.03), (0, -0.375, 0.78), M['chrome'], 0.0),
        cyl('Bedroll', 0.075, 0.44, (0, -0.26, 0.57), cmat('bedroll', '4a6a8f', 0.9, 0.0), 10, (0, math.pi / 2, 0)),
        box('RollStrap', (0.03, 0.16, 0.16), (-0.12, -0.26, 0.57), leather, 0.0),
        box('RollStrap', (0.03, 0.16, 0.16), (0.12, -0.26, 0.57), leather, 0.0),
        cyl('Flask', 0.045, 0.16, (0.27, -0.2, 0.84), M['red'], 10),
        cyl('FlaskCap', 0.025, 0.04, (0.27, -0.2, 0.94), M['chrome'], 8),
        box('Shovel', (0.03, 0.03, 0.42), (-0.27, -0.2, 0.83), M['wood'], 0.0),
        box('ShovelBlade', (0.02, 0.12, 0.15), (-0.27, -0.2, 0.6), M['steel'], 0.01),
        cyl('AntBase', 0.02, 0.05, (0.16, -0.3, 1.04), M['iron'], 6)])
    attach(pack, torso)
    load_mat = mat('packload', (1, 1, 1), 0.5, 0.3)
    stones = rock_mesh('A', 0.1, 51, load_mat, None, (-0.08, -0.22, 1.06))
    stones += rock_mesh('B', 0.085, 52, load_mat, None, (0.07, -0.26, 1.05))
    stones += rock_mesh('C', 0.07, 53, load_mat, None, (0.0, -0.18, 1.1))
    ld = join(stones, 'PackLoad')
    bpy.context.view_layer.objects.active = ld
    bpy.context.scene.cursor.location = (0, -0.24, 1.02)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    attach(ld, pack)
    ant = limb('Antenna', [
        pivot_box('Rod', (0.012, 0.012, 0.5), (0.16, -0.3, 1.06), (0, 0, 0.25), M['chrome'], 0.0),
        sphere('Tip', 0.025, (0.16, -0.3, 1.57), M['lamp_red'], 1)])
    attach(ant, pack)
    export('player')


def pickaxe4():
    # Greppet ligger i origo. Skaftet pekar längs -Z (i Godot: nedåt längs underarmen), huvudet tvärs över, längs Y.
    clear()
    p = [cyl('Handle', 0.022, 0.66, (0, 0, -0.25), M['wood'], 8, r2=0.028),
         cyl('Pommel', 0.032, 0.03, (0, 0, 0.09), M['wood_dark'], 8)]
    p += [cyl('Grip', 0.027, 0.025, (0, 0, 0.02 - i * 0.045), M['rubber'], 8) for i in range(4)]
    p += [box('Eye', (0.07, 0.09, 0.07), (0, 0, -0.56), M['iron'], 0.012),
          cyl('Collar', 0.034, 0.03, (0, 0, -0.5), M['chrome'], 8),
          # två spetsar som böjer sig lite nedåt (bort från greppet)
          cyl('Point', 0.032, 0.26, (0, 0.165, -0.575), M['steel'], 6, (math.radians(-97), 0, 0), r2=0.004),
          cyl('Point', 0.032, 0.26, (0, -0.165, -0.575), M['steel'], 6, (math.radians(97), 0, 0), r2=0.004),
          box('Edge', (0.02, 0.5, 0.012), (0, 0, -0.535), M['chrome'], 0.0),
          box('Wedge', (0.03, 0.03, 0.02), (0, 0, -0.6), M['chrome'], 0.0)]
    join(p, 'Pickaxe')
    export('pickaxe')



def cutter4():
    # Malmskärare för brytning på avstånd. Greppet ligger i origo, pipan pekar längs -Z (längs underarmen).
    clear()
    p = [box('Body', (0.09, 0.13, 0.3), (0, 0.02, -0.12), M['iron'], 0.02),
         box('Top', (0.07, 0.05, 0.22), (0, 0.1, -0.12), M['yellow'], 0.015),
         cyl('Barrel', 0.03, 0.22, (0, 0.02, -0.36), M['steel'], 10),
         cyl('Ring', 0.042, 0.03, (0, 0.02, -0.3), M['chrome'], 10),
         cyl('Ring', 0.042, 0.03, (0, 0.02, -0.42), M['chrome'], 10),
         cyl('Cell', 0.035, 0.16, (0.07, 0.02, -0.1), M['copper'], 10),
         box('Grip', (0.05, 0.1, 0.06), (0, -0.07, -0.02), M['rubber'], 0.015),
         box('Guard', (0.03, 0.02, 0.12), (0, -0.115, -0.08), M['iron'], 0.0),
         box('Screen', (0.05, 0.012, 0.06), (0, 0.128, -0.08), M['screen'], 0.0),
         pipe('Hose', (0.07, 0.02, -0.18), (0.03, 0.02, -0.3), 0.012, M['rubber'], 6)]
    join(p, 'Cutter')
    cyl('Tip', 0.026, 0.03, (0, 0.02, -0.485), M['lamp_amber'], 10)
    export('cutter')


if not os.environ.get('SKALA_SKIP') or os.environ.get('SKALA_SKIP') == 'v4':
    for _f in (press4, dragverk4, ugn4, montering4, smaltverk4, drill4, belt4, bridge4, splitter4, sorter4, hatch4,
               store4, container4, workbench4, dock4, trees4, props4, forklift4, player4, pickaxe4, cutter4):
        _f()
print('KLART5')
