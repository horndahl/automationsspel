# v5-modeller (paket 1): egen arkitektonisk hall, uppgraderad container, lager och vindsnurra.
# Körs sist i make_models.py (SKALA_SKIP=v5 bygger bara dessa fyra modeller).
# Delar som spelet rör på behåller exakt sina namn: Body, Lamp (container, hall) och Rotor (power_vind).


def _blade_mesh(name, length, root_r, max_chord, tip_chord, m):
    """Avsmalnande, lätt vriden vingprofil längs +Z för vindsnurrans blad."""
    bm = bmesh.new()
    # (z, bredd/korda, tjocklek, vridning i grader, förskjutning i X för strömlinjeform)
    secs = [
        (0.06, root_r * 2.0, root_r * 2.0, 0.0, 0.0),
        (0.24, max_chord * 0.85, 0.068, 18.0, 0.01),
        (0.55, max_chord, 0.052, 14.0, 0.015),
        (1.05, max_chord * 0.72, 0.036, 9.0, 0.01),
        (length - 0.24, tip_chord * 1.35, 0.024, 5.0, 0.005),
        (length, tip_chord, 0.016, 3.0, 0.0),
    ]
    # 8-punkts vingprofil (lätt välvd framkant, spetsig bakkant)
    profile = [
        (0.50, 0.0),
        (0.32, 0.45),
        (0.0, 0.55),
        (-0.34, 0.36),
        (-0.50, 0.0),
        (-0.34, -0.26),
        (0.0, -0.34),
        (0.32, -0.30),
    ]
    rings = []
    for z, ch, th, deg, xoff in secs:
        a = math.radians(deg)
        ca, sa = math.cos(a), math.sin(a)
        ring = []
        for px, py in profile:
            lx = px * ch + xoff
            ly = py * th
            rx = lx * ca - ly * sa
            ry = lx * sa + ly * ca
            ring.append(bm.verts.new((rx, ry, z)))
        rings.append(ring)
    n = len(profile)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for k in range(n):
            bm.faces.new((r0[k], r0[(k + 1) % n], r1[(k + 1) % n], r1[k]))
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
    bpy.ops.object.shade_smooth()
    return o


def _wedge_prism(name, x0, x1, y0, y1, z_base, z_south, z_north, m):
    """Sågtandstak-sektion: bas vid z_base, höjd z_south vid y0 och z_north vid y1."""
    bm = bmesh.new()
    v00 = bm.verts.new((x0, y0, z_base))
    v10 = bm.verts.new((x1, y0, z_base))
    v11 = bm.verts.new((x1, y1, z_base))
    v01 = bm.verts.new((x0, y1, z_base))
    t00 = bm.verts.new((x0, y0, z_south))
    t10 = bm.verts.new((x1, y0, z_south))
    t11 = bm.verts.new((x1, y1, z_north))
    t01 = bm.verts.new((x0, y1, z_north))
    bm.faces.new((v00, v01, v11, v10))
    bm.faces.new((t00, t10, t11, t01))
    bm.faces.new((v00, v10, t10, t00))
    bm.faces.new((v10, v11, t11, t10))
    bm.faces.new((v11, v01, t01, t11))
    bm.faces.new((v01, v00, t00, t01))
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    me.materials.append(m)
    return o


# ---------- vindsnurra (matt komposit, bultad sockel, strömlinjeformade blad) ----------
def power_vind5():
    clear()
    # Matt off-white komposit utan emission (gamla M['white'] hade emit=1.0 och brände ut)
    paint = cmat('vind_paint', 'cfd6de', 0.52, 0.12)
    paint_hi = cmat('vind_blade', 'dae0e6', 0.44, 0.08)
    collar = cmat('vind_collar', '4e5660', 0.5, 0.65)
    stripe = cmat('vind_orange', 'dc6024', 0.48, 0.1)
    conc_dark = cmat('vind_conc_dark', '6c6a66', 0.94, 0.0)
    root = empty('Vind', (0, 0, 0))

    b = [
        # Åttkantigt fundament med bultad stålfot
        cyl('Pad', 0.84, 0.16, (0, 0, 0.08), M['concrete'], 8, bevel=0.02),
        cyl('PadTop', 0.62, 0.12, (0, 0, 0.21), conc_dark, 8, bevel=0.015),
        cyl('Flange', 0.38, 0.08, (0, 0, 0.30), collar, 14, bevel=0.01),
        # Avsmalnande sektionerat ståltorn med skarvkringar
        cyl('Tower1', 0.27, 1.42, (0, 0, 1.02), paint, 16, r2=0.22),
        cyl('Ring1', 0.24, 0.06, (0, 0, 1.73), collar, 16),
        cyl('Tower2', 0.22, 1.38, (0, 0, 2.42), paint, 16, r2=0.17),
        cyl('Ring2', 0.19, 0.06, (0, 0, 3.11), collar, 16),
        cyl('Tower3', 0.17, 1.18, (0, 0, 3.70), paint, 16, r2=0.135),
        cyl('YawCollar', 0.18, 0.12, (0, 0, 4.30), M['iron'], 14),
        # Servicedörr vid foten mot söder (-Y)
        box('DoorFrame', (0.24, 0.08, 0.56), (0, -0.24, 0.62), M['iron'], 0.01),
        box('DoorLeaf', (0.18, 0.04, 0.50), (0, -0.27, 0.62), collar, 0.008),
        box('DoorHandle', (0.02, 0.03, 0.07), (0.06, -0.295, 0.62), M['chrome'], 0.0),
        # Elskåp och kabel vid fundamentet
        box('Cabinet', (0.44, 0.30, 0.58), (0.50, -0.44, 0.45), collar, 0.025),
        box('CabRoof', (0.48, 0.34, 0.05), (0.50, -0.44, 0.76), M['iron'], 0.01),
        box('CabDoor', (0.30, 0.02, 0.42), (0.50, -0.59, 0.45), M['dark'], 0.005),
        box('CabStripe', (0.45, 0.31, 0.045), (0.50, -0.44, 0.22), M['yellow'], 0.0),
        box('CabLamp', (0.055, 0.02, 0.055), (0.61, -0.60, 0.64), M['green_lamp'], 0.0),
        pipe('Cable', (0.30, -0.44, 0.28), (0.14, -0.16, 0.30), 0.028, M['rubber'], 6),
        # Skulpterat maskinhus (nacelle) med kylgaller, orange band och flygljus
        box('NacelleMain', (0.42, 0.94, 0.42), (0, 0.04, 4.52), paint, 0.07),
        box('NacelleRear', (0.34, 0.26, 0.34), (0, -0.48, 4.52), collar, 0.05),
        box('NacelleStripe', (0.435, 0.20, 0.435), (0, -0.18, 4.52), stripe, 0.015),
        box('NacelleVent', (0.44, 0.28, 0.16), (0, 0.14, 4.52), M['iron'], 0.01),
        box('NacelleCap', (0.30, 0.60, 0.06), (0, -0.02, 4.74), collar, 0.015),
        cyl('AnemoMast', 0.016, 0.24, (0.09, -0.36, 4.86), M['chrome'], 6),
        cyl('BeaconStem', 0.025, 0.12, (-0.08, -0.38, 4.80), M['iron'], 8),
        cyl('Beacon', 0.045, 0.08, (-0.08, -0.38, 4.89), M['lamp_red'], 10),
    ]
    # Bultar runt tornfoten
    for i in range(8):
        a = i * math.tau / 8.0
        b.append(cyl('Bolt', 0.024, 0.05, (math.cos(a) * 0.33, math.sin(a) * 0.33, 0.34), M['chrome'], 6))
    body = join(b, 'Body')
    attach(body, root)

    # Rotor med konisk noskon, bladfästen och 3 formade vingblad (origin = (0, 0.62, 4.52))
    hub_y, hub_z = 0.62, 4.52
    parts = [
        cyl('SpinnerBase', 0.19, 0.18, (0, hub_y - 0.05, hub_z), collar, 16, (math.pi / 2, 0, 0)),
        cyl('SpinnerCone', 0.185, 0.32, (0, hub_y + 0.16, hub_z), paint, 16, (-math.pi / 2, 0, 0), r2=0.045),
        sphere('SpinnerTip', 0.045, (0, hub_y + 0.32, hub_z), stripe, 1),
    ]
    for i in range(3):
        ang = math.radians(120 * i)
        rot_m = Matrix.Rotation(ang, 4, 'Y')
        # Bladfäste (pitch-ring)
        root_col = cyl('BladeRoot', 0.065, 0.14, (0, 0, 0), collar, 10)
        root_col.data.transform(Matrix.Translation((0, 0, 0.12)))
        root_col.data.transform(rot_m)
        root_col.location = (0, hub_y + 0.02, hub_z)
        parts.append(root_col)
        # Själva vingbladet (1,54 m: tydligt och smäckert utan att täcka skärmen)
        bl = _blade_mesh('Blade', 1.54, 0.052, 0.20, 0.055, paint_hi)
        bl.data.transform(Matrix.Translation((0, 0, 0.08)))
        bl.data.transform(rot_m)
        bl.location = (0, hub_y + 0.02, hub_z)
        parts.append(bl)
        # Dubbla orange varningsränder vid bladspetsen
        for tz, th, tw in ((1.30, 0.11, 0.115), (1.49, 0.12, 0.082)):
            tip = box('Tip', (tw, 0.044, th), (0, 0, 0), stripe, 0.004)
            tip.data.transform(Matrix.Translation((0, 0, tz)))
            tip.data.transform(rot_m)
            tip.location = (0, hub_y + 0.02, hub_z)
            parts.append(tip)
    r = join(parts, 'Rotor')
    bpy.ops.object.select_all(action='DESELECT')
    r.select_set(True)
    bpy.context.view_layer.objects.active = r
    # Nollställ objektets lokala rotation (SpinnerBase var vriden 90° runt X), så att
    # Rotorns lokala Z-axel i Godot (Blenders Y-axel) pekar längs navet.
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.scene.cursor.location = (0, hub_y, hub_z)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = (0, 0, 0)
    attach(r, root)
    export('power_vind')


# ---------- lager / förråd 1x1 (modulär lastbox med utmatningsränna mot +Y) ----------
def store5():
    clear()
    depot_y = cmat('store_yellow', 'dca828', 0.48, 0.18)
    depot_body = cmat('store_slate', '343c46', 0.55, 0.45)
    p = [
        # Tung lastpall-sockel med truckspår på sidorna
        box('Base', (0.94, 0.94, 0.11), (0, 0, 0.055), M['dark'], 0.02),
        box('FootL', (0.20, 0.96, 0.06), (-0.36, 0, 0.03), M['iron'], 0.01),
        box('FootR', (0.20, 0.96, 0.06), (0.36, 0, 0.03), M['iron'], 0.01),
        # Huvudkropp i gul pulverlack med mörk överdel
        box('Bin', (0.86, 0.86, 0.48), (0, 0, 0.35), depot_y, 0.04),
        box('Collar', (0.90, 0.90, 0.09), (0, 0, 0.62), depot_body, 0.02),
        # Kraftiga mörka hörnstolpar som ramar in lagret
        *[box('Post', (0.11, 0.11, 0.58), (sx * 0.41, sy * 0.41, 0.39), M['iron'], 0.018)
          for sx in (-1, 1) for sy in (-1, 1)],
        # Sidorevben för industriell känsla
        *[box('Rib', (0.04, 0.89, 0.36), (x, 0, 0.35), depot_y, 0.008) for x in (-0.22, 0.0, 0.22)],
        *[box('RibS', (0.89, 0.04, 0.36), (0, y, 0.35), depot_y, 0.008) for y in (-0.22, 0.22)],
        # Delad taklucka med infällda handtag och låsbultar
        box('HatchL', (0.38, 0.74, 0.045), (-0.21, 0, 0.69), M['dark'], 0.012),
        box('HatchR', (0.38, 0.74, 0.045), (0.21, 0, 0.69), M['dark'], 0.012),
        box('HandleL', (0.05, 0.20, 0.025), (-0.07, 0, 0.72), M['chrome'], 0.004),
        box('HandleR', (0.05, 0.20, 0.025), (0.07, 0, 0.72), M['chrome'], 0.004),
        *bolts(corners(0.41, 0.41), 0.69, M['chrome'], 0.022, 0.02),
        # Framsida (+Y, utmatning mot band!): tydlig rullränna med styrskenor
        box('OutRecess', (0.50, 0.06, 0.26), (0, 0.43, 0.26), M['rubber'], 0.0),
        box('OutFrameTop', (0.58, 0.10, 0.05), (0, 0.45, 0.41), M['iron'], 0.01),
        box('OutSideL', (0.05, 0.14, 0.28), (-0.27, 0.46, 0.26), M['iron'], 0.008),
        box('OutSideR', (0.05, 0.14, 0.28), (0.27, 0.46, 0.26), M['iron'], 0.008),
        box('OutLip', (0.48, 0.12, 0.04), (0, 0.48, 0.14), M['steel'], 0.008),
        cyl('OutRoller', 0.028, 0.44, (0, 0.49, 0.175), M['chrome'], 8, (0, math.pi / 2, 0)),
        box('OutArrow', (0.18, 0.08, 0.02), (0, 0.41, 0.675), M['green_lamp'], 0.0),
        # Baksida (-Y, vänd mot kameran i standardläge): digital statuslist + inventarieskylt
        box('LabelPlate', (0.44, 0.025, 0.22), (0, -0.445, 0.36), M['iron'], 0.008),
        box('LabelCard', (0.36, 0.015, 0.14), (0, -0.46, 0.34), M['cream'], 0.0),
        box('StatusBar', (0.34, 0.018, 0.032), (0, -0.46, 0.44), M['screen'], 0.0),
        # Sidohandtag
        *[box('Grab', (0.035, 0.24, 0.035), (x, 0, 0.50), M['chrome'], 0.005) for x in (-0.465, 0.465)],
    ]
    join(p, 'Body')
    export('store')


# ---------- container 5x4 (nivå 1 – förfinad modulär fabrikspod) ----------
def container5():
    clear()
    w, d, h = 4.82, 3.82, 2.22
    shell_c = cmat('cont_blue', '345e7c', 0.52, 0.42)
    shell_dark = cmat('cont_dark', '24394b', 0.58, 0.48)
    band_c = cmat('cont_band', '669ac0', 0.48, 0.32)
    roof_c = cmat('cont_roof', '2c323b', 0.68, 0.38)
    trim_c = cmat('cont_trim', 'cfd6de', 0.40, 0.62)

    p = [
        # Tung stålsockel + huvudskal med infälld mörk midja och ljusare accentband
        box('Skirt', (w + 0.04, d + 0.04, 0.22), (0, 0, 0.11), M['iron'], 0.03),
        box('Shell', (w, d, h - 0.18), (0, 0, 0.18 + (h - 0.18) / 2), shell_c, 0.06),
        box('LowerBelt', (w + 0.03, d + 0.03, 0.20), (0, 0, 0.32), shell_dark, 0.01),
        box('AccentStripe', (w + 0.04, d + 0.04, 0.07), (0, 0, 0.46), M['yellow'], 0.0),
        box('UpperBand', (w + 0.025, d + 0.025, 0.30), (0, 0, 1.66), band_c, 0.01),
        # Tak: infälld mörk takyta inramad av upphöjd krage (stämmer med Ring på y = 2,2)
        box('RoofDeck', (w - 0.36, d - 0.36, 0.12), (0, 0, h + 0.04), roof_c, 0.02),
        # Gångbrygga längs takets mitt
        box('Catwalk', (w - 1.1, 0.72, 0.04), (0, 0.0, h + 0.12), M['iron'], 0.008),
        *[box('CWBar', (0.06, 0.74, 0.05), (-1.5 + i * 0.6, 0.0, h + 0.13), M['steel'], 0.0) for i in range(6)],
        # Avgashuv precis under ångpartiklarna (Godot x=1.2, z=0.48 -> Blender x=1.2, y=-0.48)
        box('VentBase', (0.72, 0.72, 0.16), (1.20, -0.48, h + 0.16), M['iron'], 0.02),
        cyl('VentStack', 0.28, 0.34, (1.20, -0.48, h + 0.36), M['steel'], 16, bevel=0.02),
        cyl('VentRing', 0.31, 0.05, (1.20, -0.48, h + 0.44), M['iron'], 16),
        cyl('VentCap', 0.36, 0.06, (1.20, -0.48, h + 0.56), M['iron'], 16, r2=0.14),
        # Kompakt kylaggregat på norra sidan av taket med dubbla fläktar och kopparrör
        box('Chiller', (1.18, 0.74, 0.36), (1.25, 0.92, h + 0.26), M['cream'], 0.04),
        box('ChillerBase', (1.24, 0.80, 0.07), (1.25, 0.92, h + 0.11), M['iron'], 0.01),
        *[cyl('FanRim', 0.24, 0.05, (x, 0.92, h + 0.45), M['iron'], 14) for x in (0.94, 1.56)],
        *[cyl('FanCore', 0.08, 0.06, (x, 0.92, h + 0.46), M['steel'], 10) for x in (0.94, 1.56)],
        *[box('FanBar', (0.46, 0.03, 0.03), (x, 0.92, h + 0.48), M['chrome'], 0.0) for x in (0.94, 1.56)],
        pipe('ChillerDuct', (1.25, 0.55, h + 0.25), (1.20, -0.18, h + 0.25), 0.085, M['steel'], 10),
        pipe('CoolPipe', (0.66, 0.92, h + 0.22), (-0.40, 0.92, h + 0.22), 0.045, M['copper'], 8),
        # Takkablar och infästning till statuslampans torn
        box('CableTray', (2.6, 0.12, 0.05), (-0.2, -1.05, h + 0.12), M['iron'], 0.008),
        # Inramad sockel och öppen skyddsbur kring statuslampan (-1.55, -1.05) – öppen upptill så färgen alltid syns uppifrån
        cyl('BeaconBase', 0.28, 0.12, (-1.55, -1.05, h + 0.13), M['iron'], 14, bevel=0.015),
        cyl('BeaconNeck', 0.23, 0.05, (-1.55, -1.05, h + 0.21), M['steel'], 14),
        *[cyl('CageBar', 0.020, 0.22, (-1.55 + math.cos(a) * 0.22, -1.05 + math.sin(a) * 0.22, h + 0.29), M['chrome'], 6)
          for a in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4)],
        # Södra väggen (-Y, mot kameran): kontrollpanel, ventilgaller och märkskylt
        box('PanelFrame', (0.62, 0.10, 0.74), (-1.55, -d / 2 - 0.03, 1.08), M['iron'], 0.02),
        box('PanelScr', (0.42, 0.02, 0.24), (-1.55, -d / 2 - 0.08, 1.22), M['screen'], 0.0),
        box('PanelKey', (0.42, 0.02, 0.16), (-1.55, -d / 2 - 0.08, 0.94), M['dark'], 0.0),
        box('PanelLed', (0.06, 0.02, 0.04), (-1.70, -d / 2 - 0.08, 0.80), M['green_lamp'], 0.0),
        box('LouvreFrame', (0.90, 0.06, 0.56), (0.35, -d / 2 - 0.02, 1.08), M['iron'], 0.015),
        *[box('Louvre', (0.78, 0.04, 0.035), (0.35, -d / 2 - 0.045, 0.88 + i * 0.085), M['steel'], 0.0) for i in range(5)],
        box('WarnSign', (0.32, 0.02, 0.26), (1.55, -d / 2 - 0.015, 1.05), M['yellow'], 0.005),
        box('WarnBar', (0.24, 0.022, 0.05), (1.55, -d / 2 - 0.018, 1.05), M['rubber'], 0.0),
        # Norra väggen (+Y): kylflänsar och inspektionslucka
        box('NorthGrill', (1.20, 0.06, 0.62), (0.0, d / 2 + 0.02, 1.10), M['iron'], 0.015),
        *[box('NorthFin', (0.04, 0.07, 0.52), (-0.50 + i * 0.125, d / 2 + 0.04, 1.10), M['steel'], 0.0) for i in range(9)],
        # Östra gaveln (+X): infällda pardörrar med låsstänger och regnskydd
        box('DoorHeader', (0.14, 3.30, 0.08), (w / 2 + 0.05, 0, 2.02), M['iron'], 0.01),
        box('DoorL', (0.06, 1.56, 1.78), (w / 2 + 0.015, -0.82, 1.06), shell_c, 0.02),
        box('DoorR', (0.06, 1.56, 1.78), (w / 2 + 0.015, 0.82, 1.06), shell_c, 0.02),
        *[cyl('LockRod', 0.028, 1.76, (w / 2 + 0.07, y, 1.06), M['chrome'], 8) for y in (-1.24, -0.42, 0.42, 1.24)],
        *[box('LockHandle', (0.04, 0.26, 0.05), (w / 2 + 0.09, y, 0.98), M['iron'], 0.0) for y in (-1.24, -0.42, 0.42, 1.24)],
        # Västra gaveln (-X): stege + kopplingsbox
        *[box('LRail', (0.04, 0.04, h - 0.1), (-w / 2 - 0.08, y, h / 2), M['chrome'], 0.0) for y in (-0.24, 0.24)],
        *[box('LRung', (0.035, 0.48, 0.035), (-w / 2 - 0.08, 0, 0.30 + i * 0.28), M['chrome'], 0.0) for i in range(7)],
        box('JuncBox', (0.10, 0.46, 0.50), (-w / 2 - 0.04, 1.05, 1.10), M['iron'], 0.015),
    ]
    # Korrugerade väggrevben på långsidorna
    for i in range(9):
        rx = -w / 2 + 0.42 + i * 0.50
        p.append(box('Rib', (0.08, d + 0.05, h - 0.42), (rx, 0, h / 2 + 0.05), shell_c, 0.015))
    # Yttre stålram och kraftiga ISO-hörnbeslag
    p += [box('TrimX', (w + 0.08, 0.14, 0.14), (0, y, z), trim_c, 0.02) for y in (-d / 2, d / 2) for z in (0.07, h - 0.06)]
    p += [box('TrimY', (0.14, d + 0.08, 0.14), (x, 0, z), trim_c, 0.02) for x in (-w / 2, w / 2) for z in (0.07, h - 0.06)]
    p += [box('Post', (0.16, 0.16, h), (x, y, h / 2), trim_c, 0.02) for x in (-w / 2, w / 2) for y in (-d / 2, d / 2)]
    p += [box('Casting', (0.25, 0.25, 0.22), (x, y, z), M['iron'], 0.025)
          for x in (-w / 2, w / 2) for y in (-d / 2, d / 2) for z in (0.11, h - 0.10)]

    join(p, 'Body')
    # Statuslampan inuti öppna skyddsburen – spelet byter material_override på "Lamp"
    join([cyl('Lamp', 0.185, 0.26, (-1.55, -1.05, h + 0.34), M['green_lamp'], 16, bevel=0.05)], 'Lamp')
    export('container')


# ---------- hall 10x8 (nivå 2 – egen arkitektonisk industrihall med sågtandstak och takfönster) ----------
def hall5():
    clear()
    w, d, wall_h = 9.76, 7.76, 3.68
    wall_low = cmat('hall_low', '293a4b', 0.58, 0.46)
    wall_hi = cmat('hall_hi', '3e6380', 0.52, 0.38)
    # Borstad kantplåt håller nere solblänk över portskyltarna även vid låg sol.
    trim = cmat('hall_trim', 'bbc6d0', 0.72, 0.36)
    roof_m = cmat('hall_roof', '2a3038', 0.66, 0.40)
    accent = cmat('hall_orange', 'dc7228', 0.48, 0.15)
    # Varma takfönster/hallfönster i bärnstensguld: fyllig glöd både dagtid och i skymning utan vitt klipp
    skylight = cmat('hall_skylight', 'f0c878', 0.48, 0.10, 'e8b454', 0.60)
    win_warm = cmat('hall_window', 'eab968', 0.54, 0.10, 'e8ae48', 0.62)
    # Karmens ytterplan ligger 0,06 utanför väggen. Glas och spröjs måste ha
    # skilda djup även efter komprimering i spelet och skalning av små hallar.
    pane = 0.078  # glasets utsida +0,098
    bar = 0.094   # spröjsens utsida +0,124

    p = [
        # Tung betonggrund och stålsockel
        box('Foundation', (w + 0.12, d + 0.12, 0.28), (0, 0, 0.14), M['concrete'], 0.04),
        box('Plinth', (w + 0.04, d + 0.04, 0.24), (0, 0, 0.38), M['iron'], 0.02),
        # Tvådelad industriell fasad: mörk nedre pansarplåt + ljusare övre stålfasad + orange accentrand
        box('WallLow', (w, d, 1.36), (0, 0, 1.12), wall_low, 0.04),
        box('WallHi', (w - 0.06, d - 0.06, 1.92), (0, 0, 2.72), wall_hi, 0.04),
        box('MidTrim', (w + 0.08, d + 0.08, 0.16), (0, 0, 1.82), trim, 0.02),
        box('AccentBand', (w + 0.06, d + 0.06, 0.12), (0, 0, 1.66), accent, 0.0),
        # Takkrans / gesims (runt z = 3,72, nedanför sågtandstaket)
        box('Cornice', (w + 0.22, d + 0.22, 0.22), (0, 0, wall_h + 0.06), M['iron'], 0.03),
        box('CorniceTop', (w + 0.14, d + 0.14, 0.08), (0, 0, wall_h + 0.20), trim, 0.015),
        box('RoofBase', (w - 0.30, d - 0.30, 0.10), (0, 0, wall_h + 0.16), roof_m, 0.0),
    ]

    # Yttre stålpelare (H-balkar) längs alla fyra väggar för rejäl industriell rytm
    for x in (-4.82, -2.42, 0.0, 2.42, 4.82):
        for y in (-d / 2 - 0.04, d / 2 + 0.04):
            if x == 0.0 and y < 0:
                # Mittpelaren på portsidan börjar först ovanför skärmtaket.
                p.append(box('ColX', (0.28, 0.24, wall_h - 2.71), (x, y, (wall_h + 2.71) / 2), trim, 0.02))
                continue
            p.append(box('ColX', (0.28, 0.24, wall_h - 0.15), (x, y, 0.24 + (wall_h - 0.15) / 2), trim, 0.02))
            p.append(box('ColFootX', (0.38, 0.34, 0.26), (x, y, 0.36), M['iron'], 0.02))
    for y in (-3.82, -1.28, 1.28, 3.82):
        for x in (-w / 2 - 0.04, w / 2 + 0.04):
            p.append(box('ColY', (0.24, 0.28, wall_h - 0.15), (x, y, 0.24 + (wall_h - 0.15) / 2), trim, 0.02))
            p.append(box('ColFootY', (0.34, 0.38, 0.26), (x, y, 0.36), M['iron'], 0.02))

    # Tre sågtandstak-sektioner med varma lysande takfönster mot söder (-Y)
    bay_w = w - 0.70
    bay_edges = [(-3.35, -1.25), (-1.05, 1.05), (1.25, 3.35)]
    for y0, y1 in bay_edges:
        # Lutande plåttak: högt mot söder (z = 4.46), lågt mot norr (z = 3.86)
        p.append(_wedge_prism('SawRoof', -bay_w / 2, bay_w / 2, y0, y1, wall_h + 0.20, 4.46, 3.86, roof_m))
        # Gavelramar på sidorna av sågtanden
        p.append(box('SawCap', (bay_w + 0.08, 0.12, 0.08), (0, y0 + 0.02, 4.47), trim, 0.01))
        # Stående plåtfalsar över taklutningen
        for sx in (-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6):
            p.append(box('Seam', (0.06, (y1 - y0) - 0.06, 0.05), (sx, (y0 + y1) / 2, 4.18), M['iron'], 0.0, (math.radians(-16.0), 0, 0)))
        # Varmt lysande takfönster längs den vertikala sydsidan av varje sågtand
        p.append(box('SkyFrame', (bay_w - 0.16, 0.08, 0.50), (0, y0 - 0.01, 4.14), M['iron'], 0.01))
        p.append(box('Skylight', (bay_w - 0.32, 0.04, 0.38), (0, y0 - 0.066, 4.14), skylight, 0.0))
        for mx in (-3.2, -1.6, 0.0, 1.6, 3.2):
            p.append(box('Mullion', (0.065, 0.06, 0.44), (mx, y0 - 0.082, 4.14), M['iron'], 0.0))

    # Dubbla tunga takfläktar / avgashuvar på östra takkanten (precis vid ångpartiklarna x=2.4, y=-1.0)
    for vx, vy in ((2.4, -1.0), (2.4, 1.35)):
        p.append(box('ExhBase', (1.05, 0.95, 0.24), (vx, vy, 4.30), M['iron'], 0.02))
        p.append(cyl('ExhStack', 0.36, 0.44, (vx, vy, 4.56), M['steel'], 16, bevel=0.02))
        p.append(cyl('ExhCap', 0.46, 0.08, (vx, vy, 4.82), M['iron'], 16, r2=0.18))
    p.append(pipe('RoofDuct', (2.4, -0.55, 4.44), (2.4, 0.90, 4.44), 0.12, M['steel'], 10))

    # Statuslampans torn i sydvästra hörnet (öppen skyddsbur så glöden alltid syns uppifrån)
    lx, ly, lz = -3.85, -2.85, 4.35
    p += [
        box('LampPlinth', (0.68, 0.68, 0.26), (lx, ly, lz - 0.12), M['iron'], 0.02),
        cyl('LampCollar', 0.30, 0.10, (lx, ly, lz + 0.06), M['steel'], 14),
        *[cyl('LampCage', 0.024, 0.28, (lx + math.cos(a) * 0.27, ly + math.sin(a) * 0.27, lz + 0.20), M['chrome'], 6)
          for a in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4)],
    ]

    # Södra fasaden (-Y, mot kameran): stor rullport med skärmtak + kontrollrumsfönster + transformator
    # Stor rullport i mittsektionen (x = 0)
    p += [
        box('BayFrame', (2.10, 0.16, 2.38), (0.0, -d / 2 - 0.02, 1.46), M['iron'], 0.02),
        box('BayDoor', (1.84, 0.08, 2.18), (0.0, -d / 2 - 0.088, 1.38), M['steel'], 0.01),
        *[box('DoorSlat', (1.82, 0.04, 0.04), (0.0, -d / 2 - 0.129, 0.56 + i * 0.22), M['iron'], 0.0) for i in range(8)],
        box('Canopy', (2.36, 0.65, 0.10), (0.0, -d / 2 - 0.32, 2.66), M['iron'], 0.015),
        box('CanopyStripe', (2.38, 0.08, 0.11), (0.0, -d / 2 - 0.62, 2.66), M['yellow'], 0.0),
        box('DoorLamp', (0.36, 0.06, 0.06), (0.0, -d / 2 - 0.12, 2.56), M['lamp_amber'], 0.0),
        *[cyl('Bollard', 0.08, 0.70, (sx * 1.18, -d / 2 - 0.24, 0.56), M['yellow'], 10) for sx in (-1, 1)],
        *[cyl('BollardCap', 0.082, 0.10, (sx * 1.18, -d / 2 - 0.24, 0.88), M['rubber'], 10) for sx in (-1, 1)],
    ]
    # Kontrollrumsfönster (vänster och höger övre fack på sydfasaden)
    for wx in (-3.60, -1.25, 1.25, 3.60):
        # Övre verkstadsfönster (varmt upplysta!)
        if abs(wx) > 2.0:
            p.append(box('WinFrame', (1.76, 0.10, 0.90), (wx, -d / 2 - 0.01, 2.68), M['iron'], 0.015))
            p.append(box('WinGlass', (1.58, 0.04, 0.72), (wx, -d / 2 - pane, 2.68), win_warm, 0.0))
            p.append(box('WinBar', (0.07, 0.06, 0.76), (wx, -d / 2 - bar, 2.68), M['iron'], 0.0))
    # Transformator + styrskåp på nedre sydvästra facket (-3.6) och ventilgaller på sydöstra (+3.6)
    p += [
        box('Trafo', (1.10, 0.42, 1.10), (-3.60, -d / 2 - 0.20, 0.86), M['iron'], 0.03),
        *[box('TrafoFin', (0.05, 0.48, 0.86), (-4.00 + i * 0.16, -d / 2 - 0.22, 0.86), M['steel'], 0.0) for i in range(6)],
        box('TrafoScr', (0.36, 0.02, 0.22), (-3.60, -d / 2 - 0.42, 1.06), M['screen'], 0.0),
        box('EastVentF', (1.40, 0.08, 0.86), (3.60, -d / 2 - 0.02, 1.02), M['iron'], 0.015),
        *[box('EastVent', (1.26, 0.06, 0.05), (3.60, -d / 2 - 0.05, 0.70 + i * 0.13), M['steel'], 0.0) for i in range(6)],
    ]

    # Norra fasaden (+Y). Ett fönster mellan varje par pelare.
    for wx in (-3.62, -1.21, 1.21, 3.62):
        p.append(box('NWinF', (1.80, 0.10, 0.84), (wx, d / 2 + 0.01, 2.68), M['iron'], 0.015))
        p.append(box('NWinG', (1.62, 0.04, 0.66), (wx, d / 2 + pane, 2.68), win_warm, 0.0))
        p.append(box('NWinBar', (0.07, 0.06, 0.72), (wx, d / 2 + bar, 2.68), M['iron'], 0.0))

    # Östra (+X) och västra (-X) gavlarna: sidoportar, fönster och takstege
    for sx in (-1, 1):
        p.append(box('SideWinF', (0.10, 2.10, 0.84), (sx * (w / 2 + 0.01), 0.0, 2.68), M['iron'], 0.015))
        p.append(box('SideWinG', (0.04, 1.92, 0.66), (sx * (w / 2 + pane), 0.0, 2.68), win_warm, 0.0))
        p.append(box('SideWinBar', (0.06, 0.07, 0.72), (sx * (w / 2 + bar), 0.0, 2.68), M['iron'], 0.0))
        p.append(box('SideDoorF', (0.10, 1.60, 1.90), (sx * (w / 2 + 0.01), -2.55, 1.24), M['iron'], 0.015))
        p.append(box('SideDoor', (0.06, 1.40, 1.74), (sx * (w / 2 + 0.068), -2.55, 1.18), M['steel'], 0.01))
    # Stege med skyddsbur på västra gaveln upp till taket
    p += [box('HLRail', (0.05, 0.05, wall_h), (-w / 2 - 0.12, 2.40 + dy, wall_h / 2 + 0.15), M['chrome'], 0.0) for dy in (-0.24, 0.24)]
    p += [box('HLRung', (0.04, 0.48, 0.04), (-w / 2 - 0.12, 2.40, 0.40 + i * 0.32), M['chrome'], 0.0) for i in range(11)]

    join(p, 'Body')
    # Statuslampan i sydvästra taktornet – spelet byter material_override på "Lamp"
    join([cyl('Lamp', 0.235, 0.34, (lx, ly, lz + 0.26), M['green_lamp'], 16, bevel=0.065)], 'Lamp')
    export('hall')


# ---------- fältrelä 2x2 (radiomast med roterande parabol "Dish" och statuslampa "Lamp") ----------
def rela5():
    clear()
    mast_steel = cmat('rela_steel', '444e5a', 0.48, 0.68)
    paint = cmat('rela_paint', 'cfd8e2', 0.46, 0.16)
    accent = cmat('rela_cyan', '32b8d8', 0.36, 0.22)
    orange = cmat('rela_orange', 'dc6626', 0.48, 0.14)
    conc_dark = cmat('rela_conc_dark', '64686d', 0.92, 0.0)
    root = empty('Rela', (0, 0, 0))

    b = [
        # Tung åttkantig betongplatta + stålsockel
        cyl('Pad', 0.96, 0.16, (0, 0, 0.08), M['concrete'], 8, bevel=0.02),
        cyl('PadTop', 0.76, 0.12, (0, 0, 0.21), conc_dark, 8, bevel=0.015),
        box('SteelBase', (1.16, 1.16, 0.08), (0, 0, 0.30), M['iron'], 0.015),
        # Central stålpelare / kabelstam
        cyl('Core', 0.13, 3.55, (0, 0, 2.08), mast_steel, 12, r2=0.10),
        # Apparatskåp vid foten (mot -Y / kameran) med statusskärm och ventilgaller
        box('Cab', (0.76, 0.56, 0.84), (0, -0.34, 0.74), mast_steel, 0.03),
        box('CabRoof', (0.82, 0.62, 0.06), (0, -0.34, 1.18), M['iron'], 0.012),
        box('CabStripe', (0.78, 0.58, 0.06), (0, -0.34, 0.46), M['yellow'], 0.0),
        box('CabScr', (0.36, 0.02, 0.22), (-0.12, -0.63, 0.88), M['screen'], 0.0),
        *[box('CabVent', (0.24, 0.03, 0.035), (0.18, -0.63, 0.64 + i * 0.08), M['iron'], 0.0) for i in range(4)],
        # Kopplingsbox + isolatorer på +X/+Y (här fäster elledningen)
        box('Junc', (0.30, 0.28, 0.48), (0.56, 0.42, 0.62), M['iron'], 0.02),
        cyl('Ins1', 0.042, 0.22, (0.52, 0.42, 0.96), paint, 8),
        cyl('Ins2', 0.042, 0.22, (0.62, 0.42, 0.96), paint, 8),
        pipe('JuncCable', (0.44, 0.42, 0.50), (0.10, 0.10, 0.50), 0.032, M['rubber'], 6),
        # Övre serviceplattform vid z = 3.50
        box('Deck', (0.96, 0.96, 0.10), (0, 0, 3.50), M['iron'], 0.02),
        box('DeckTrim', (1.00, 1.00, 0.05), (0, 0, 3.50), accent, 0.0),
        # Topp-krage för den roterande parabolen + öppen spira för statuslampan
        cyl('TurretBase', 0.22, 0.16, (0, 0, 3.63), M['iron'], 14, bevel=0.015),
        cyl('Spire', 0.055, 0.82, (0, 0, 4.30), mast_steel, 10, r2=0.038),
        cyl('BeaconRing', 0.14, 0.06, (0, 0, 4.72), M['iron'], 12),
        *[cyl('BeaconBar', 0.015, 0.16, (math.cos(a) * 0.13, math.sin(a) * 0.13, 4.82), M['chrome'], 6)
          for a in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4)],
    ]
    # Fyra lutande fackverksben + horisontella ringar + kryssstag
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.append(pipe('Leg', (sx * 0.50, sy * 0.50, 0.30), (sx * 0.26, sy * 0.26, 3.50), 0.048, mast_steel, 8))
            b.append(box('Foot', (0.18, 0.18, 0.08), (sx * 0.50, sy * 0.50, 0.34), M['iron'], 0.01))
            b.append(cyl('RailPost', 0.022, 0.36, (sx * 0.44, sy * 0.44, 3.72), M['chrome'], 6))
    for z, r_off in ((1.35, 0.42), (2.40, 0.34)):
        b.append(box('RingX1', (r_off * 2, 0.05, 0.05), (0, -r_off, z), mast_steel, 0.0))
        b.append(box('RingX2', (r_off * 2, 0.05, 0.05), (0, r_off, z), mast_steel, 0.0))
        b.append(box('RingY1', (0.05, r_off * 2, 0.05), (-r_off, 0, z), mast_steel, 0.0))
        b.append(box('RingY2', (0.05, r_off * 2, 0.05), (r_off, 0, z), mast_steel, 0.0))
    # Kryssstag mellan nivåerna (sidorna)
    for sy in (-1, 1):
        b.append(pipe('BraceA', (-0.42, sy * 0.42, 1.35), (0.34, sy * 0.34, 2.40), 0.024, M['iron'], 6))
        b.append(pipe('BraceB', (0.42, sy * 0.42, 1.35), (-0.34, sy * 0.34, 2.40), 0.024, M['iron'], 6))
    for sx in (-1, 1):
        b.append(pipe('BraceC', (sx * 0.42, -0.42, 1.35), (sx * 0.34, 0.34, 2.40), 0.024, M['iron'], 6))
        b.append(pipe('BraceD', (sx * 0.42, 0.42, 1.35), (sx * 0.34, -0.34, 2.40), 0.024, M['iron'], 6))
    # Skyddsräcke runt plattformen
    for sgn in (-1, 1):
        b.append(box('RailX', (0.90, 0.03, 0.03), (0, sgn * 0.44, 3.88), M['chrome'], 0.0))
        b.append(box('RailY', (0.03, 0.90, 0.03), (sgn * 0.44, 0, 3.88), M['chrome'], 0.0))

    body = join(b, 'Body')
    attach(body, root)

    # Roterande parabolantenn ("Dish") kring Z i Blender -> Y (UP) i Godot, fäst vid z = 3.88
    dz = 3.88
    tilt = math.radians(66.0) # lutar lätt uppåt mot himlen/horisonten
    d_parts = [
        box('TurretHead', (0.28, 0.34, 0.24), (0, 0, dz), M['iron'], 0.03),
        box('CounterW', (0.22, 0.26, 0.18), (0, -0.28, dz), orange, 0.025),
        pipe('DishArm', (0, 0.14, dz), (0, 0.42, dz + 0.12), 0.045, mast_steel, 8),
        # Parabolskål (två koniska ringar för skålad profil)
        cyl('DishBack', 0.46, 0.08, (0, 0.46, dz + 0.14), mast_steel, 20, (tilt, 0, 0), r2=0.14),
        cyl('DishFace', 0.56, 0.10, (0, 0.52, dz + 0.17), paint, 20, (tilt, 0, 0), r2=0.40),
        cyl('DishRim', 0.58, 0.04, (0, 0.56, dz + 0.19), accent, 20, (tilt, 0, 0), r2=0.56),
        # Mottagarhorn framför skålen
        pipe('FeedMast', (0, 0.50, dz + 0.16), (0, 0.88, dz + 0.33), 0.028, M['chrome'], 8),
        cyl('FeedHead', 0.075, 0.10, (0, 0.90, dz + 0.34), orange, 12, (tilt, 0, 0), r2=0.045),
    ]
    dish = join(d_parts, 'Dish')
    bpy.ops.object.select_all(action='DESELECT')
    dish.select_set(True)
    bpy.context.view_layer.objects.active = dish
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.context.scene.cursor.location = (0, 0, dz)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = (0, 0, 0)
    attach(dish, root)

    # Toppmonterad statuslampa i öppen bur – spelet byter material_override på "Lamp"
    lamp = join([cyl('Lamp', 0.115, 0.22, (0, 0, 4.86), M['screen'], 16, bevel=0.045)], 'Lamp')
    attach(lamp, root)
    export('rela')


_skip = os.environ.get('SKALA_SKIP')
if not _skip or _skip == 'v5':
    for _f in (power_vind5, store5, container5, hall5, rela5):
        _f()
    print('KLART V5')
elif _skip == 'hall':
    hall5()
    print('KLART HALL')
elif _skip == 'rela':
    rela5()
    print('KLART RELA')
