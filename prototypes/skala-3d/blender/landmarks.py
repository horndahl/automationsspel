# Lastkajens fordon och landmärken. Byggs efter v5 för att dela verktyg och vingprofil.
def pivot(parts, name, center):
    obj = join(parts, name)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.scene.cursor.location = center
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')


def truck():
    """Kort, tvåaxlig distributionsbil i Norrskens färger. Lastporten ligger 2,10 m bakom origo."""
    clear()
    blue = cmat('freight_blue', '2866ac')
    ice = cmat('freight_trim', '6ddbdc')
    body = cmat('freight_ivory', 'e4e9ed')
    glass = cmat('freight_glass', '15364d', 0.18, 0.32)
    frame, dark = M['steel'], M['dark']
    p = [box('Chassis', (1.45, 4.12, 0.3), (0, 0.04, 0.43), dark),
         box('Box', (1.86, 2.48, 1.65), (0, -0.75, 1.49), body, 0.055),
         box('Rail', (1.9, 2.52, 0.12), (0, -0.75, 0.685), frame),
         box('Roof', (1.9, 2.54, 0.09), (0, -0.75, 2.315), body),
         box('Cab', (1.76, 1.61, 0.8), (0, 1.37, 0.85), blue, 0.09),
         box('Glass', (1.72, 1.53, 0.68), (0, 1.34, 1.51), glass, 0.1),
         box('Visor', (1.81, 1.64, 0.14), (0, 1.39, 1.88), dark, 0.055),
         box('Fairing', (1.76, 1.5, 0.34), (0, 1.31, 2.045), blue, 0.12),
         box('Hatch', (0.86, 0.62, 0.04), (0, 1.31, 2.22), dark, 0.018),
         box('Intake', (1.14, 0.06, 0.5), (0, 2.17, 0.91), dark, 0.024),
         box('Bumper', (1.83, 0.16, 0.24), (0, 2.16, 0.45), dark, 0.04),
         box('Plate', (0.42, 0.03, 0.105), (0, 2.245, 0.45), body, 0),
         box('Lift', (1.81, 0.12, 0.14), (0, -2.04, 0.48), dark),
         box('Sill', (1.86, 0.09, 0.1), (0, -2.045, 0.7), M['yellow'], 0)]
    for i in range(3):
        p.append(box('Slat', (1.05 - i * 0.075, 0.045, 0.044), (0, 2.205, 0.77 + i * 0.14), frame, 0))
    for i in range(5):
        p.append(box('Seam', (0.04, 2.24, 0.025), ((i - 2) * 0.31, -0.75, 2.37), M['container_trim'], 0))
    for s in (-1, 1):
        p += [box('Pillar', (0.1, 0.25, 0.76), (s * 0.83, 0.75, 1.5), blue),
              box('MirrorArm', (0.26, 0.05, 0.05), (s * 0.95, 1.92, 1.61), dark, 0),
              box('Mirror', (0.14, 0.12, 0.32), (s * 1.065, 1.92, 1.5), dark),
              box('Handle', (0.035, 0.21, 0.05), (s * 0.884, 0.86, 1.07), dark, 0),
              box('Front', (0.22, 0.06, 0.145), (s * 0.71, 2.173, 0.8), M['lamp_white'], 0.015),
              box('Blinker', (0.22, 0.05, 0.055), (s * 0.71, 2.175, 0.96), M['orange'], 0),
              box('Marker', (0.15, 0.04, 0.055), (s * 0.64, 2.2, 1.88), M['lamp_amber'], 0),
              box('Step', (0.19, 1.57, 0.12), (s * 0.81, 0.05, 0.38), frame, 0.01),
              box('Tail', (0.31, 0.04, 0.1), (s * 0.62, -2.097, 0.48), M['lamp_red'], 0.01),
              box('Door', (0.845, 0.055, 1.46), (s * 0.434, -1.997, 1.5), M['container_trim'], 0.01),
              box('Lock', (0.045, 0.045, 1.37), (s * 0.155, -2.049, 1.5), dark, 0),
              box('Stripe', (0.028, 2.46, 0.66), (s * 0.93, -0.75, 1.56), blue, 0),
              box('Stripe', (0.028, 2.46, 0.09), (s * 0.931, -0.75, 1.12), ice, 0)]
        for y, color in ((-1.08, ice), (-0.68, body)):
            for k in (-1, 1):
                p.append(box('Arrow', (0.02, 0.14, 0.35), (s * 0.95, y, 1.56 + k * 0.12),
                             color, 0, (k * 0.71, 0, 0)))
        for y in (-1.36, 1.42):
            p.append(box('Arch', (0.28, 0.88, 0.07), (s * 0.845, y, 0.755), dark, 0.022))
            p.append(box('Mudflap', (0.23, 0.05, 0.46), (s * 0.84, y - 0.425, 0.388), dark, 0))
    join(p, 'Truck')
    for y, name in ((-1.36, 'RearAxle'), (1.42, 'FrontAxle')):
        wheels = []
        rot = (0, math.pi / 2, 0)
        for s in (-1, 1):
            wheels += [cyl('Tire', 0.35, 0.26, (s * 0.87, y, 0.35), M['rubber'], 18, rot, 0.025),
                       cyl('Rim', 0.208, 0.05, (s * 1.0, y, 0.35), frame, 16, rot),
                       cyl('Hub', 0.093, 0.07, (s * 1.01, y, 0.35), dark, 10, rot)]
            for j in range(6):
                a = j * math.tau / 6
                wheels.append(cyl('Lug', 0.032, 0.02, (s * 1.024, y + 0.148 * math.cos(a),
                                                         0.35 + 0.148 * math.sin(a)), dark, 6, rot))
        pivot(wheels, name, (0, y, 0.35))
    export('truck')


def launch_site():
    clear()
    parts = [cyl('Pad', 5.0, 0.4, (0, 0, 0.2), M['concrete'], 32),
             cyl('Ring', 5.05, 0.05, (0, 0, 0.42), M['yellow'], 32)]
    parts += [box('T', (0.25, 0.25, 22), (x, y, 11), M['red'], 0.0) for x in (-1.0, 1.0) for y in (2.4, 4.4)]
    for z in range(2, 22, 3):
        for y in (2.4, 4.4):
            parts.append(box('Cross', (2.3, 0.15, 0.15), (0, y, z), M['red'], 0.0, (0, math.radians(30 if (z // 3) % 2 else -30), 0)))
    # Tornets bryggor slutar utanför farkostens hölje även under avgång.
    for z in (2, 8, 15, 21.7):
        parts += [box('Deck', (2.5, 2.48, 0.17), (0, 3.4, z), M['dark'], 0),
                  box('Edge', (2.52, 0.14, 0.12), (0, 2.2, z), M['yellow'], 0)]
        if z in (8, 15):
            parts.append(box('Arm', (0.75, 1.1, 0.24), (0, 1.74, z), M['steel'], 0.02))
        for x in (-1, 1):
            parts.append(box('Rail', (0.1, 2.1, 0.1), (x, 3.4, z + 0.69), M['yellow'], 0))
            if z < 21:
                for k in range(2):
                    h = z + 3.0 * k
                    parts.append(pipe('Brace', (x, 2.4, h), (x, 4.4, h + 3), 0.079, M['red']))
    for x in (-1, 1):
        for y in (2.4, 4.4):
            parts.append(cyl('Beacon', 0.146, 0.2, (x, y, 22.09), M['lamp_red'], 8))
    join(parts, 'Site')
    export('launch_site')
    clear()
    white = cmat('rocket', 'f2f4f6', 0.35, 0.3)
    parts = [cyl('Body', 1.1, 14, (0, 0, 7.6), white, 24, bevel=0.03),
             cyl('Nose', 1.1, 4, (0, 0, 16.6), white, 24, r2=0.05),
             box('Logo', (0.05, 1.0, 2.0), (1.1, 0, 9.5), cmat('logo', '2a4a8a', 0.4, 0.2, '4a7ad0', 0.8), 0.0)]
    parts += [cyl('Band', 1.12, 0.6, (0, 0, z), cmat('rocket_band', '1a1d22', 0.5, 0.2), 24) for z in (4, 12)]
    parts += [box('Fin', (0.76, 0.14, 2.2), (math.cos(a) * 1.3, math.sin(a) * 1.3, 1.6), M['red'], 0.02, (0, 0, a)) for a in (0, math.pi / 2, math.pi, 1.5 * math.pi)]
    parts += [cyl('Eng', 0.4, 0.8, (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.4), M['dark'], 12, r2=0.25) for a in (0.4, 2.5, 4.6)]
    for z in (3.46, 11.46, 14.45):
        parts.append(cyl('Collar', 1.116, 0.15, (0, 0, z), M['orange'], 24))
    for k in range(8):
        a = k * math.pi / 4
        parts += [box('Panel', (0.05, 0.42, 0.53), (1.1 * math.cos(a), 1.1 * math.sin(a), 13.42),
                      M['visor'], 0.02, (0, 0, a)),
                  box('Rib', (0.08, 0.09, 2.63), (1.1 * math.cos(a), 1.1 * math.sin(a), 5.67),
                      M['steel'], 0, (0, 0, a))]
    join(parts, 'Rocket')
    export('rocket')


def dish():
    clear()
    trim = cmat('dish_trim', '517589')
    shell = cmat('dish_shell', 'd4e0ea')
    p = [box('Base', (1.6, 1.6, 0.6), (0, 0, 0.3), M['concrete'], 0.05),
         cyl('Foot', 0.69, 0.13, (0, 0, 0.64), M['dark'], 12),
         cyl('Mast', 0.29, 2.76, (0, 0, 2.0), M['steel'], 12, r2=0.22),
         cyl('Turntable', 0.51, 0.34, (0, 0, 3.26), trim, 16),
         cyl('Ring', 0.52, 0.09, (0, 0, 3.25), M['yellow'], 16)]
    p += bolts(corners(0.6, 0.6), 0.614, M['iron'], 0.08, 0.06)
    join(p, 'Body')
    # Skål och mottagare har samma lutning. Alla tre stagen möts i brännpunkten.
    center = (0, 0, 3.5)
    aim = Matrix.Translation(center) @ Matrix.Rotation(math.radians(55), 4, 'X')
    def at(x, y, z):
        return aim @ Vector((x, y, z))
    p = [sphere('Hub', 0.46, center, trim),
         cyl('Dish', 0.55, 0.51, at(0, 0, 0.54), shell, 32, (math.radians(55), 0, 0), r2=2.0),
         cyl('Rim', 2.014, 0.084, at(0, 0, 0.79), trim, 32, (math.radians(55), 0, 0)),
         cyl('Face', 1.932, 0.06, at(0, 0, 0.82), shell, 32, (math.radians(55), 0, 0)),
         cyl('Feed', 0.182, 0.34, at(0, 0, 1.93), M['yellow'], 12, (math.radians(55), 0, 0)),
         sphere('Cap', 0.12, at(0, 0, 2.1), M['screen'], 1)]
    for i in range(9):
        x, y = math.cos(i * math.tau / 9), math.sin(i * math.tau / 9)
        p.append(pipe('Rib', at(0, 0, 0.11), at(1.95 * x, 1.95 * y, 0.74), 0.056, trim))
        if i % 3 == 0:
            p.append(pipe('Strut', at(1.78 * x, 1.78 * y, 0.84), at(0, 0, 1.97), 0.04, M['dark']))
    pivot(p, 'Head', center)
    export('dish')


def turbine():
    clear()
    white = cmat('station_paint', 'e0e7eb')
    p = [cyl('Foundation', 1.07, 0.26, (0, 0, 0.13), M['concrete'], 16),
         cyl('Sleeve', 0.55, 0.68, (0, 0, 0.59), M['dark'], 16),
         cyl('Tower', 0.42, 15.5, (0, 0, 8.3), white, 16, r2=0.24),
         box('Nacelle', (0.95, 1.96, 0.87), (0, 0, 16.2), white, 0.13),
         box('Cover', (0.74, 0.84, 0.15), (0, -0.31, 16.65), M['dark'], 0.035),
         cyl('Beacon', 0.115, 0.17, (0, -0.55, 16.79), M['lamp_red'], 8)]
    for z, r in ((0.91, 0.56), (6.6, 0.38), (11.8, 0.319), (15.68, 0.34)):
        p.append(cyl('Band', r, 0.14, (0, 0, z), M['orange'] if z < 1 else M['iron'], 16))
    join(p, 'Body')
    center = (0, 1.14, 16.2)
    p = [sphere('Hub', 0.47, center, M['iron'], 2),
         cyl('Spinner', 0.425, 0.67, (0, 1.52, 16.2), white, 16, (-math.pi/2, 0, 0), r2=0.09)]
    for i in range(3):
        spin = Matrix.Rotation(i * math.tau / 3, 4, 'Y')
        blade = _blade_mesh('Blade', 1.54, 0.052, 0.186, 0.054, white)
        blade.data.transform(spin @ Matrix.Scale(3.88, 4))
        blade.location = center
        p.append(blade)
        for z, width in ((5.12, 0.32), (5.76, 0.267)):
            tip = box('Tip', (width, 0.109, 0.36), (0, 0, 0), M['orange'], 0)
            tip.data.transform(spin @ Matrix.Translation((0, 0, z)))
            tip.location = center
            p.append(tip)
    pivot(p, 'Rotor', center)
    export('turbine')
