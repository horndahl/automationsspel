# v3-modeller: varor med egna former, gräs. Körs i slutet av make_models.py.
# Använder hjälpfunktionerna och materialen i make_models.py (exec i samma namnrymd).


def cmat(name, hexcol, rough=0.5, metal=0.2, emit=None, es=2.0):
    return mat(name, hexc(hexcol), rough, metal, hexc(emit) if emit else None, es)


def _export_joined(name, objs, obj_name='Item'):
    join(objs, obj_name)
    export(name)


def items():
    clear()
    _export_joined('item_metall', rock_mesh('A', 0.13, 11, cmat('i_metall', '9aa1ab', 0.4, 0.8), None, (0, 0, 0.08)))
    clear()
    _export_joined('item_koppar', rock_mesh('A', 0.13, 12, cmat('i_koppar', 'd07a3c', 0.35, 0.8), None, (0, 0, 0.08)))
    clear()
    m = cmat('i_kisel', '7f95d6', 0.15, 0.3, '5a70c0', 0.6)
    cr = [cyl('Cr', 0.05, 0.28, (dx, dy, 0.12), m, 6, (math.radians(ax), math.radians(ay), 0), r2=0.0)
          for dx, dy, ax, ay in ((0, 0, 0, 0), (0.07, 0.02, 25, 10), (-0.06, 0.03, -20, 15), (0.0, -0.07, 10, -25))]
    _export_joined('item_kisel', cr)
    clear()
    m = cmat('i_plat', 'd5dce6', 0.3, 0.9)
    _export_joined('item_plat', [box('Pl', (0.3, 0.24, 0.025), (0, 0, 0.02 + i * 0.03), m, 0.006) for i in range(3)])
    clear()
    sp = [cyl('Core', 0.05, 0.24, (0, 0, 0.11), M['dark'], 12, (0, math.pi / 2, 0)),
          cyl('Wire', 0.1, 0.18, (0, 0, 0.11), cmat('i_trad', 'e8913e', 0.35, 0.8), 16, (0, math.pi / 2, 0), 0.01)]
    sp += [cyl('Flange', 0.12, 0.02, (x, 0, 0.11), M['dark'], 16, (0, math.pi / 2, 0)) for x in (-0.11, 0.11)]
    _export_joined('item_trad', sp)
    clear()
    m = cmat('i_wafer', '9fc2ff', 0.1, 0.6, '6f9fff', 0.5)
    _export_joined('item_wafer', [cyl('Wafer', 0.14, 0.02, (0, 0, 0.02 + i * 0.025), m, 24) for i in range(2)])
    clear()
    _export_joined('item_motor', [
        cyl('Can', 0.1, 0.24, (0, 0, 0.12), cmat('i_motor', '4fb87e', 0.4, 0.5), 16, (0, math.pi / 2, 0), 0.01),
        cyl('Shaft', 0.025, 0.1, (0.17, 0, 0.12), M['steel'], 8, (0, math.pi / 2, 0)),
        box('Foot', (0.2, 0.16, 0.04), (0, 0, 0.02), M['dark'], 0.01)])
    clear()
    m = cmat('i_ram', 'b8c0cc', 0.35, 0.9)
    rm = [box('R', (0.3, 0.04, 0.04), (0, y, 0.03), m, 0.005) for y in (-0.12, 0.12)]
    rm += [box('R', (0.04, 0.28, 0.04), (x, 0, 0.03), m, 0.005) for x in (-0.13, 0.13)]
    _export_joined('item_ram', rm)
    clear()
    gold = cmat('i_gold', 'e0b84a', 0.3, 1.0)
    kk = [box('Board', (0.3, 0.22, 0.025), (0, 0, 0.015), cmat('i_kk', '2f9a4c', 0.5, 0.1), 0.004),
          box('Chip', (0.09, 0.09, 0.03), (0.04, 0.02, 0.04), M['rubber'], 0.004),
          box('Chip2', (0.05, 0.04, 0.025), (-0.08, -0.05, 0.035), M['rubber'], 0.003)]
    kk += [box('Trace', (0.22, 0.012, 0.004), (0, y, 0.03), gold, 0.0) for y in (-0.07, 0.08)]
    _export_joined('item_kretskort', kk)
    clear()
    _export_joined('item_sensor', [
        cyl('Base', 0.11, 0.06, (0, 0, 0.03), M['dark'], 16),
        sphere('Dome', 0.09, (0, 0, 0.08), cmat('i_sensor', 'd65fd0', 0.1, 0.2, 'e070e0', 1.2), 2, (1, 1, 0.8))])
    clear()
    _export_joined('item_servo', [
        box('Case', (0.22, 0.14, 0.14), (0, 0, 0.07), cmat('i_servo', 'e0c640', 0.4, 0.3), 0.02),
        cyl('Horn', 0.05, 0.03, (0.05, 0, 0.155), M['white'], 12),
        box('Arm', (0.14, 0.03, 0.02), (0.1, 0, 0.17), M['white'], 0.005)])
    clear()
    _export_joined('item_sondmodul', [
        cyl('Body', 0.12, 0.26, (0, 0, 0.13), cmat('i_sond', 'e8eef4', 0.3, 0.6), 12, bevel=0.02),
        cyl('Cap', 0.12, 0.08, (0, 0, 0.3), cmat('i_sondred', 'ff5a5a', 0.4, 0.2), 12, r2=0.03),
        box('Panel', (0.36, 0.02, 0.1), (0, 0, 0.15), cmat('i_solar', '2a3d6a', 0.2, 0.6, '304a90', 0.4), 0.005)])


def dock2():
    clear()
    parts = [box('Platform', (2.0, 4.0, 0.5), (0, 0, 0.25), M['concrete'], 0.04),
             box('Edge', (0.1, 4.0, 0.02), (-0.95, 0, 0.51), M['yellow'], 0.0),
             box('Roof', (2.6, 4.4, 0.12), (0.3, 0, 3.0), M['steel'], 0.03),
             box('Sign', (0.1, 2.2, 0.6), (-0.95, 0, 2.5), cmat('sign', '1e2c48', 0.4, 0.2, '3a6ad0', 0.5), 0.02)]
    parts += [box('Bumper', (0.12, 0.3, 0.3), (0.98, y, 0.35), M['rubber'], 0.02) for y in (-1.2, 1.2)]
    parts += [box('Post', (0.12, 0.12, 2.5), (x, y, 1.75), M['steel'], 0.01) for x in (-0.9, 1.5) for y in (-2.0, 2.0)]
    join(parts, 'Body')
    export('dock')


def grass():
    clear()
    bm = bmesh.new()
    random.seed(9)
    for i in range(7):
        a = random.random() * math.tau
        r = random.random() * 0.12
        x, y = math.cos(a) * r, math.sin(a) * r
        h = 0.18 + random.random() * 0.16
        lean = (random.random() - 0.5) * 0.1
        v1 = bm.verts.new((x - 0.025, y, 0))
        v2 = bm.verts.new((x + 0.025, y, 0))
        v3 = bm.verts.new((x + lean, y + 0.02, h))
        bm.faces.new((v1, v2, v3))
    me = bpy.data.meshes.new('Grass')
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('Grass', me)
    bpy.context.collection.objects.link(o)
    me.materials.append(cmat('grass', '4f7a32', 0.9, 0.0))
    export('grass')
    clear()
    join([cyl('Stem', 0.01, 0.22, (0, 0, 0.11), cmat('stem', '3f6a2a', 0.9, 0), 4),
          sphere('Petal', 0.045, (0, 0, 0.23), mat('flower', (1, 1, 1), 0.6), 1, (1, 1, 0.5))], 'Flower')
    export('flower')


for _f in (() if SKIP else (items, dock2, grass)):
    _f()
print('KLART3')
