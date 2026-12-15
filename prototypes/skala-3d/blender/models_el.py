# Elen: elstolpe, vindsnurra och kolkraftverk. Körs sist i make_models.py (SKALA_SKIP=el bygger bara dem).
# Delar som spelet rör på: Rotor (vindsnurrans blad, snurrar runt Blenders Y-axel) och Glow (kraftverkets eldstad).


def power_pole():
    clear()
    ins = cmat('el_insulator', 'd8e4ea', 0.2, 0.1)
    p = [cyl('Pole', 0.09, 3.1, (0, 0, 1.55), M['wood_dark'], 10, r2=0.065),
         box('Foot', (0.34, 0.34, 0.1), (0, 0, 0.05), M['concrete'], 0.02),
         box('Arm', (1.1, 0.09, 0.09), (0, 0, 2.85), M['wood'], 0.01),
         box('Arm2', (0.7, 0.08, 0.08), (0, 0, 2.5), M['wood'], 0.01),
         pipe('Brace', (0, 0, 2.45), (0.4, 0, 2.82), 0.02, M['iron'], 6),
         pipe('Brace2', (0, 0, 2.45), (-0.4, 0, 2.82), 0.02, M['iron'], 6),
         box('Box', (0.2, 0.14, 0.3), (0, -0.11, 1.3), M['steel'], 0.02),
         box('Sign', (0.13, 0.01, 0.13), (0, -0.185, 1.33), M['yellow'], 0.0)]
    for x in (-0.48, 0.0, 0.48):
        p.append(cyl('Ins', 0.045, 0.14, (x, 0, 2.96), ins, 8))
        p.append(cyl('InsCap', 0.06, 0.03, (x, 0, 2.98), ins, 8))
    for x in (-0.3, 0.3):
        p.append(cyl('Ins', 0.04, 0.12, (x, 0, 2.6), ins, 8))
    join(p, 'Pole')
    export('power_pole')


def power_vind():
    clear()
    root = empty('Vind', (0, 0, 0))
    b = [box('Base', (1.5, 1.5, 0.22), (0, 0, 0.11), M['concrete'], 0.04),
         cyl('Tower', 0.2, 4.2, (0, 0, 2.3), M['white'], 14, r2=0.12),
         cyl('Collar', 0.28, 0.12, (0, 0, 0.28), M['steel'], 14),
         box('Nacelle', (0.36, 0.9, 0.36), (0, 0.05, 4.5), M['white'], 0.06),
         box('Stripe', (0.37, 0.2, 0.37), (0, -0.25, 4.5), M['orange'], 0.02),
         box('Cabinet', (0.45, 0.3, 0.6), (0.45, -0.45, 0.52), M['steel'], 0.03),
         box('CabDoor', (0.3, 0.01, 0.42), (0.45, -0.605, 0.52), M['dark'], 0.0),
         box('CabLamp', (0.06, 0.02, 0.06), (0.57, -0.61, 0.72), M['green_lamp'], 0.0),
         pipe('Cable', (0.3, -0.45, 0.3), (0.1, -0.1, 0.3), 0.03, M['rubber'], 6)]
    body = join(b, 'Body')
    attach(body, root)
    parts = [sphere('Hub', 0.17, (0, 0.58, 4.5), M['white'], 1)]
    for i in range(3):
        bl = box('Blade', (0.2, 0.04, 1.65), (0, 0, 0), M['white'], 0.0)
        bl.data.transform(Matrix.Translation((0, 0, 0.9)))
        bl.data.transform(Matrix.Rotation(math.radians(120 * i), 4, 'Y'))
        bl.location = (0, 0.62, 4.5)
        parts.append(bl)
        tip = box('Tip', (0.21, 0.045, 0.22), (0, 0, 0), M['orange'], 0.0)
        tip.data.transform(Matrix.Translation((0, 0, 1.62)))
        tip.data.transform(Matrix.Rotation(math.radians(120 * i), 4, 'Y'))
        tip.location = (0, 0.62, 4.5)
        parts.append(tip)
    r = join(parts, 'Rotor')
    bpy.context.view_layer.objects.active = r
    bpy.context.scene.cursor.location = (0, 0.6, 4.5)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = (0, 0, 0)
    attach(r, root)
    export('power_vind')


def power_kolkraft():
    clear()
    brick = cmat('el_brick', '8a4a38', 0.9, 0.0)
    brick_dark = cmat('el_brick_dark', '6b382b', 0.9, 0.0)
    roof = cmat('el_roof', '3b4048', 0.6, 0.4)
    fire = mat('el_fire', hexc('ff8a3a'), 0.4, 0, hexc('ff7a20'), 5.0)
    root = empty('Kolkraft', (0, 0, 0))
    b = [box('Slab', (1.9, 1.9, 0.12), (0, 0, 0.06), M['concrete'], 0.03),
         # pannhuset
         box('Boiler', (1.05, 1.2, 1.25), (-0.35, 0.2, 0.74), brick, 0.03),
         box('BoilerBand', (1.08, 1.23, 0.1), (-0.35, 0.2, 1.0), brick_dark, 0.0),
         box('Roof', (1.15, 1.3, 0.1), (-0.35, 0.2, 1.42), roof, 0.02),
         box('Door', (0.4, 0.04, 0.42), (-0.35, -0.41, 0.42), M['iron'], 0.02),
         # skorstenen
         cyl('Chimney', 0.2, 2.4, (-0.55, 0.5, 2.6), brick, 14, r2=0.15),
         cyl('ChimneyRing', 0.18, 0.1, (-0.55, 0.5, 3.75), brick_dark, 14),
         cyl('ChimneyBand', 0.21, 0.08, (-0.55, 0.5, 2.2), M['iron'], 14),
         # turbinen och generatorn
         cyl('Turbine', 0.3, 0.9, (0.55, 0.35, 0.5), M['steel'], 16, (math.pi / 2, 0, 0)),
         cyl('Generator', 0.36, 0.45, (0.55, -0.4, 0.5), M['yellow'], 16, (math.pi / 2, 0, 0)),
         box('GenFoot', (0.7, 1.5, 0.12), (0.55, 0.0, 0.18), M['dark'], 0.02),
         pipe('Steam', (-0.1, 0.5, 1.2), (0.55, 0.5, 1.2), 0.07, M['chrome'], 10),
         pipe('SteamDown', (0.55, 0.5, 1.2), (0.55, 0.5, 0.75), 0.07, M['chrome'], 10),
         # kolfickan: hit går bandet
         box('Hopper', (0.6, 0.5, 0.5), (0.55, -0.62, 1.12), M['iron'], 0.03),
         box('HopperCoal', (0.5, 0.4, 0.06), (0.55, -0.62, 1.38), M['rubber'], 0.0),
         # ställverket: härifrån går ledningarna
         box('Switch', (0.3, 0.3, 0.7), (0.72, 0.75, 1.0), M['steel'], 0.03),
         cyl('Ins1', 0.05, 0.3, (0.64, 0.75, 1.5), M['white'], 8),
         cyl('Ins2', 0.05, 0.3, (0.8, 0.75, 1.5), M['white'], 8)]
    for x in (-0.65, -0.05):
        b.append(box('Window', (0.2, 0.02, 0.25), (x, -0.405, 1.0), M['glass'], 0.0))
    b += [cyl('Flue', 0.122, 0.03, (-0.55, 0.5, 3.801), M['rubber'], 14),
          cyl('Band', 0.184, 0.07, (-0.55, 0.5, 3.32), M['iron'], 14),
          box('Vent', (0.56, 0.4, 0.12), (-0.38, -0.1, 1.51), M['iron'], 0.012)]
    for i in range(5):
        b += [box('Grate', (0.046, 0.34, 0.02), (-0.58 + i * 0.10, -0.1, 1.573), M['steel'], 0),
              cyl('Rib', 0.317, 0.036, (0.55, 0.11 + 0.125*i, 0.5), M['iron'], 14, (math.pi/2, 0, 0))]
    for s in (-1, 1):
        b.append(box('Leg', (0.07, 0.45, 0.69), (0.55 + s * 0.284, -0.608, 0.55), M['iron'], 0))
        b.append(box('Rim', (0.64, 0.054, 0.075), (0.55, -0.62 + s * 0.235, 1.38), M['yellow'], 0))
        for i in range(3):
            b.append(sphere('Coal', 0.097, (0.39 + 0.16*i, -0.62 + s*0.08, 1.416), M['dark'], 1))
    body = join(b, 'Body')
    attach(body, root)
    g = box('Glow', (0.3, 0.02, 0.2), (-0.35, -0.435, 0.4), fire, 0.0)
    attach(g, root)
    export('power_kolkraft')


if not os.environ.get('SKALA_SKIP') or os.environ.get('SKALA_SKIP') == 'el':
    for _f in (power_pole, power_vind, power_kolkraft):
        _f()
    print('KLART EL')
