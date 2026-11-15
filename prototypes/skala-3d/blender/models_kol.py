# Kolgrenens modeller: kolmalm, smältverk och varorna kol, folie, grafit, kolfiber, stål och tryckkärl.
# Körs i slutet av make_models.py (exec i samma namnrymd, efter models_v3.py).


def kol_models():
    coal = cmat('ore_kol', '17181c', 0.25, 0.3)
    dark_rock = cmat('rock_dark', '3f3d3c', 0.9, 0.0)
    clear()
    objs = []
    objs += rock_mesh('A', 0.32, 21, dark_rock, coal, (-0.12, 0.05, 0.1))
    objs += rock_mesh('B', 0.2, 22, coal, None, (0.22, -0.18, 0.06))
    objs += rock_mesh('C', 0.14, 23, coal, None, (0.15, 0.25, 0.04))
    join(objs, 'Ore')
    export('ore_kol')

    clear()
    _export_joined('item_kol', rock_mesh('A', 0.13, 24, coal, None, (0, 0, 0.08)))
    clear()
    m = cmat('i_folie', 'f0a878', 0.2, 0.95)
    _export_joined('item_folie', [
        box('Sheet', (0.32, 0.26, 0.012), (0, 0, 0.012), m, 0.003),
        cyl('Roll', 0.045, 0.26, (0.1, 0, 0.055), m, 14, (math.pi / 2, 0, 0))])
    clear()
    m = cmat('i_grafit', '4a4e56', 0.35, 0.6)
    _export_joined('item_grafit', [cyl('Hex', 0.12, 0.05, (0, 0, 0.03 + i * 0.055), m, 6) for i in range(3)])
    clear()
    m = cmat('i_kolfiber', '20242c', 0.3, 0.4)
    _export_joined('item_kolfiber', [
        cyl('Roll', 0.1, 0.26, (0, 0, 0.1), m, 16, (0, math.pi / 2, 0), 0.01),
        cyl('Core', 0.035, 0.3, (0, 0, 0.1), M['steel'], 10, (0, math.pi / 2, 0)),
        box('Tail', (0.24, 0.14, 0.012), (0, 0.12, 0.012), m, 0.003)])
    clear()
    m = cmat('i_stal', '8fa6c8', 0.35, 0.45)
    beam = [box('Flange', (0.32, 0.14, 0.03), (0, 0, z), m, 0.006) for z in (0.02, 0.16)]
    beam.append(box('Web', (0.32, 0.035, 0.12), (0, 0, 0.09), m, 0.004))
    _export_joined('item_stal', beam)
    clear()
    m = cmat('i_tank', 'd8b04a', 0.35, 0.6)
    _export_joined('item_tryckkarl', [
        cyl('Tank', 0.1, 0.2, (0, 0, 0.12), m, 16, (0, math.pi / 2, 0)),
        sphere('CapA', 0.1, (-0.1, 0, 0.12), m, 2),
        sphere('CapB', 0.1, (0.1, 0, 0.12), m, 2),
        cyl('Valve', 0.025, 0.07, (0, 0, 0.25), M['steel'], 8),
        box('Band', (0.03, 0.21, 0.21), (0, 0, 0.12), M['dark'], 0.004)])

    # smältverket: 2x2, degel med glödande smälta, skorsten och utlopp framåt
    clear()
    base = box('Base', (1.9, 1.9, 0.3), (0, 0, 0.15), M['dark'], 0.05)
    pot = cyl('Pot', 0.7, 0.95, (0, -0.1, 0.8), cmat('smalt', '6a3b34', 0.6, 0.3), 14, bevel=0.04)
    rim = cyl('Rim', 0.76, 0.12, (0, -0.1, 1.28), M['steel'], 14, bevel=0.02)
    stack = cyl('Stack', 0.16, 0.9, (-0.6, -0.65, 1.55), M['steel'], 12)
    hopper = cyl('Hopper', 0.3, 0.35, (0.6, -0.65, 1.2), M['yellow'], 4, r2=0.14)
    spout = box('Spout', (0.3, 0.5, 0.16), (0, 0.72, 0.62), M['steel'], 0.02)
    join([base, pot, rim, stack, hopper, spout, chute(0.96, 0.5)], 'Body')
    cyl('Glow', 0.6, 0.03, (0, -0.1, 1.31), M['glow'], 14)
    export('smaltverk')


if not os.environ.get('SKALA_SKIP') or os.environ.get('SKALA_SKIP') == 'kol':
    kol_models()
print('KLART4')
