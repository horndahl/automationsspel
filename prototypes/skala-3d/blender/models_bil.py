# Bilen: en liten terrängbil med flak. Körs sist i make_models.py (SKALA_SKIP=bil bygger bara den).
# Fronten pekar mot +Y. Delar som spelet rör på: Body (gungar), SteerL/SteerR (framhjulens styrning),
# WheelFL/FR/RL/RR (snurrar runt sin egen axel) och Driver (syns bara när gubben kör).


def wheel(name, x, y, r=0.3, w=0.24):
    sx = 1 if x > 0 else -1
    p = [cyl('Tyre', r, w, (x, y, r), M['rubber'], 18, (0, math.pi / 2, 0)),
         cyl('Rim', r * 0.58, w + 0.02, (x, y, r), M['steel'], 12, (0, math.pi / 2, 0)),
         cyl('Hub', r * 0.2, w + 0.07, (x, y, r), M['chrome'], 8, (0, math.pi / 2, 0))]
    # mönster i däcket och bultar i fälgen, så att det syns att hjulet snurrar
    for i in range(10):
        a = i * math.tau / 10
        p.append(box('Tread', (w + 0.03, 0.07, 0.05), (x, y + math.cos(a) * r, r + math.sin(a) * r), M['dark'], 0.0, (a, 0, 0)))
    for i in range(5):
        a = i * math.tau / 5
        p.append(cyl('Lug', 0.022, 0.03, (x + sx * (w / 2 + 0.02), y + math.cos(a) * r * 0.36, r + math.sin(a) * r * 0.36), M['chrome'], 6, (0, math.pi / 2, 0)))
    return join(p, name)


def car():
    clear()
    paint = cmat('car_paint', 'd9822b', 0.4, 0.3)
    paint_dark = cmat('car_paint_dark', 'a85f1c', 0.5, 0.3)
    seat = cmat('car_seat', '4a3b2e', 0.85, 0.0)
    canvas = cmat('car_canvas', '55604e', 0.9, 0.0)
    root = empty('Car', (0, 0, 0))

    b = []
    # ram och underrede
    b += [box('Frame', (0.9, 2.5, 0.12), (0, 0, 0.36), M['iron'], 0.02),
          box('AxleF', (1.3, 0.09, 0.09), (0, 0.82, 0.3), M['dark'], 0.0),
          box('AxleR', (1.3, 0.09, 0.09), (0, -0.82, 0.3), M['dark'], 0.0),
          box('Skid', (0.7, 0.5, 0.04), (0, 1.0, 0.27), M['steel'], 0.0),
          pipe('Exhaust', (0.36, -0.3, 0.3), (0.36, -1.32, 0.3), 0.04, M['chrome'], 8),
          cyl('Muffler', 0.07, 0.34, (0.36, -0.75, 0.3), M['iron'], 10, (math.pi / 2, 0, 0))]
    for sx in (-1, 1):
        for y in (0.82, -0.82):
            b.append(pipe('Spring', (sx * 0.5, y, 0.3), (sx * 0.45, y, 0.56), 0.045, M['lamp_red'], 8))
            b.append(pipe('Shock', (sx * 0.5, y + 0.1, 0.3), (sx * 0.42, y + 0.1, 0.58), 0.022, M['chrome'], 6))
    # motorhuv och front
    b += [box('Hood', (1.08, 0.78, 0.3), (0, 0.9, 0.62), paint, 0.05),
          box('HoodScoop', (0.36, 0.4, 0.07), (0, 0.86, 0.8), paint_dark, 0.02),
          box('Grille', (0.7, 0.04, 0.2), (0, 1.3, 0.62), M['dark'], 0.0),
          box('Bumper', (1.26, 0.12, 0.13), (0, 1.38, 0.42), M['iron'], 0.03),
          box('Winch', (0.3, 0.14, 0.12), (0, 1.42, 0.55), M['steel'], 0.02),
          cyl('WinchDrum', 0.05, 0.2, (0, 1.44, 0.55), M['chrome'], 10, (0, math.pi / 2, 0)),
          box('Plate', (0.3, 0.012, 0.09), (0, 1.445, 0.42), M['cream'], 0.0)]
    for i in range(6):
        b.append(box('Slat', (0.035, 0.05, 0.18), (-0.25 + i * 0.1, 1.31, 0.62), M['chrome'], 0.0))
    for i in range(4):
        b.append(box('Vent', (0.05, 0.3, 0.012), (-0.36, 0.72 + 0.0, 0.775), M['dark'], 0.0) if i == 0 else box('Vent', (0.2, 0.03, 0.012), (0.34, 0.66 + i * 0.09, 0.775), M['dark'], 0.0))
    for sx in (-1, 1):
        b += [cyl('Headlight', 0.1, 0.06, (sx * 0.4, 1.3, 0.66), M['lamp_white'], 12, (math.pi / 2, 0, 0)),
              cyl('HeadRing', 0.115, 0.04, (sx * 0.4, 1.29, 0.66), M['chrome'], 12, (math.pi / 2, 0, 0)),
              box('Blinker', (0.1, 0.04, 0.05), (sx * 0.47, 1.3, 0.5), M['lamp_amber'], 0.0),
              # stänkskärmar över hjulen
              box('FenderF', (0.3, 0.8, 0.07), (sx * 0.62, 0.82, 0.68), paint_dark, 0.03),
              box('FenderFa', (0.3, 0.07, 0.2), (sx * 0.62, 1.2, 0.58), paint_dark, 0.02),
              box('FenderR', (0.3, 0.8, 0.07), (sx * 0.62, -0.82, 0.68), paint_dark, 0.03),
              box('MudFlap', (0.24, 0.02, 0.2), (sx * 0.62, -1.22, 0.4), M['rubber'], 0.0),
              box('Step', (0.18, 0.6, 0.04), (sx * 0.62, 0.0, 0.34), M['steel'], 0.01),
              pipe('BullBar', (sx * 0.35, 1.44, 0.36), (sx * 0.35, 1.46, 0.82), 0.03, M['iron'], 8)]
    b += [pipe('BullTop', (-0.35, 1.46, 0.82), (0.35, 1.46, 0.82), 0.03, M['iron'], 8),
          pipe('BullMid', (-0.35, 1.45, 0.62), (0.35, 1.45, 0.62), 0.022, M['iron'], 8)]
    # hytt: öppen, med störtbåge
    b += [box('Floor', (1.1, 0.95, 0.08), (0, 0.05, 0.46), paint_dark, 0.02),
          box('Dash', (1.04, 0.16, 0.24), (0, 0.46, 0.74), M['dark'], 0.03),
          box('Gauge', (0.12, 0.012, 0.07), (-0.3, 0.375, 0.8), M['screen'], 0.0),
          box('Gauge', (0.07, 0.012, 0.07), (-0.14, 0.375, 0.8), M['lamp_amber'], 0.0),
          box('Radio', (0.2, 0.012, 0.06), (0.25, 0.375, 0.76), M['iron'], 0.0),
          box('SeatL', (0.4, 0.42, 0.12), (-0.27, -0.08, 0.58), seat, 0.04),
          box('BackL', (0.4, 0.1, 0.46), (-0.27, -0.3, 0.84), seat, 0.04),
          box('HeadL', (0.22, 0.08, 0.14), (-0.27, -0.31, 1.14), seat, 0.03),
          box('SeatR', (0.4, 0.42, 0.12), (0.27, -0.08, 0.58), seat, 0.04),
          box('BackR', (0.4, 0.1, 0.46), (0.27, -0.3, 0.84), seat, 0.04),
          box('HeadR', (0.22, 0.08, 0.14), (0.27, -0.31, 1.14), seat, 0.03),
          box('Console', (0.1, 0.4, 0.14), (0, -0.05, 0.57), M['dark'], 0.02),
          pipe('Lever', (0, 0.05, 0.62), (0, 0.1, 0.8), 0.015, M['chrome'], 6),
          sphere('Knob', 0.035, (0, 0.1, 0.81), M['lamp_red'], 1),
          pipe('Column', (-0.27, 0.42, 0.8), (-0.27, 0.22, 0.92), 0.02, M['iron'], 6),
          cyl('SteerWheel', 0.14, 0.03, (-0.27, 0.21, 0.925), M['dark'], 12, (math.radians(60), 0, 0)),
          box('WindFrameT', (1.08, 0.04, 0.04), (0, 0.42, 1.24), M['iron'], 0.0),
          box('Windshield', (1.0, 0.02, 0.36), (0, 0.45, 1.04), M['glass'], 0.0, (math.radians(-12), 0, 0))]
    for sx in (-1, 1):
        b += [box('Door', (0.06, 0.9, 0.3), (sx * 0.55, 0.05, 0.64), paint, 0.03),
              box('DoorStripe', (0.012, 0.9, 0.05), (sx * 0.585, 0.05, 0.7), M['cream'], 0.0),
              box('Handle', (0.02, 0.1, 0.03), (sx * 0.59, -0.2, 0.74), M['chrome'], 0.0),
              pipe('WindPost', (sx * 0.53, 0.5, 0.82), (sx * 0.53, 0.42, 1.25), 0.025, M['iron'], 6),
              pipe('RollV', (sx * 0.53, -0.42, 0.5), (sx * 0.53, -0.42, 1.36), 0.035, M['iron'], 8),
              pipe('RollD', (sx * 0.53, -0.42, 1.36), (sx * 0.53, -0.95, 0.82), 0.03, M['iron'], 8),
              pipe('RoofBar', (sx * 0.53, -0.42, 1.36), (sx * 0.53, 0.42, 1.25), 0.025, M['iron'], 6),
              box('Mirror', (0.12, 0.03, 0.09), (sx * 0.68, 0.44, 0.98), M['iron'], 0.01),
              box('MirrorGlass', (0.1, 0.008, 0.07), (sx * 0.68, 0.422, 0.98), M['glass'], 0.0),
              pipe('MirrorArm', (sx * 0.55, 0.46, 0.92), (sx * 0.66, 0.44, 0.96), 0.012, M['iron'], 6)]
    b += [pipe('RollTop', (-0.53, -0.42, 1.36), (0.53, -0.42, 1.36), 0.035, M['iron'], 8),
          box('LightBar', (0.8, 0.07, 0.07), (0, -0.42, 1.44), M['dark'], 0.01)]
    for i in range(4):
        b.append(cyl('RoofLamp', 0.055, 0.05, (-0.3 + i * 0.2, -0.38, 1.44), M['lamp_white'], 10, (math.pi / 2, 0, 0)))
    b += [pipe('Antenna', (0.5, -0.45, 1.36), (0.52, -0.5, 2.0), 0.008, M['iron'], 5),
          sphere('AntTip', 0.025, (0.52, -0.5, 2.0), M['lamp_red'], 1)]
    # flak
    b += [box('Bed', (1.16, 0.95, 0.07), (0, -0.92, 0.5), paint_dark, 0.01),
          box('BedL', (0.05, 0.95, 0.26), (-0.56, -0.92, 0.66), paint, 0.015),
          box('BedR', (0.05, 0.95, 0.26), (0.56, -0.92, 0.66), paint, 0.015),
          box('BedF', (1.16, 0.05, 0.3), (0, -0.46, 0.68), paint, 0.015),
          box('Tailgate', (1.16, 0.05, 0.26), (0, -1.38, 0.66), paint, 0.015),
          box('TailStripe', (0.7, 0.012, 0.06), (0, -1.41, 0.7), M['cream'], 0.0),
          box('BumperR', (1.2, 0.1, 0.1), (0, -1.42, 0.42), M['iron'], 0.02),
          box('Hitch', (0.08, 0.14, 0.06), (0, -1.5, 0.4), M['chrome'], 0.0),
          # last
          box('Crate', (0.4, 0.36, 0.3), (-0.28, -0.72, 0.69), M['wood'], 0.015),
          box('CrateLid', (0.42, 0.38, 0.03), (-0.28, -0.72, 0.85), M['wood_dark'], 0.0),
          box('Toolbox', (0.36, 0.2, 0.18), (0.3, -0.62, 0.63), M['red'], 0.02),
          box('ToolHandle', (0.14, 0.03, 0.03), (0.3, -0.62, 0.74), M['chrome'], 0.0),
          box('Jerry', (0.14, 0.24, 0.3), (0.42, -1.14, 0.69), M['green'], 0.03),
          cyl('JerryCap', 0.03, 0.04, (0.42, -1.06, 0.86), M['yellow'], 8),
          cyl('Roll', 0.08, 0.6, (-0.1, -1.18, 0.62), canvas, 10, (0, math.pi / 2, 0)),
          pipe('Shovel', (-0.5, -0.5, 0.82), (-0.5, -1.3, 0.82), 0.015, M['wood'], 6),
          box('ShovelBlade', (0.03, 0.2, 0.14), (-0.5, -1.36, 0.82), M['steel'], 0.01),
          # reservhjul bak på störtbågen
          cyl('Spare', 0.26, 0.16, (0, -0.72, 1.04), M['rubber'], 16, (math.radians(-48), 0, 0)),
          cyl('SpareRim', 0.15, 0.17, (0, -0.72, 1.04), M['steel'], 12, (math.radians(-48), 0, 0))]
    for sx in (-1, 1):
        b += [box('TailLight', (0.12, 0.03, 0.1), (sx * 0.48, -1.415, 0.6), M['lamp_red'], 0.0),
              box('Reverse', (0.06, 0.03, 0.05), (sx * 0.34, -1.415, 0.58), M['lamp_white'], 0.0)]
        for y in (-0.6, -0.92, -1.24):
            b.append(box('Rib', (0.02, 0.04, 0.22), (sx * 0.59, y, 0.66), paint_dark, 0.0))
    body = join(b, 'Body')
    attach(body, root)

    # föraren: hjälm, axlar och armar mot ratten
    d = [sphere('Helmet', 0.15, (-0.27, -0.1, 1.2), M['helmet'], 2, (1, 1, 0.95)),
         box('Visor', (0.2, 0.03, 0.07), (-0.27, 0.03, 1.2), M['visor'], 0.01),
         box('Lamp', (0.06, 0.04, 0.04), (-0.27, 0.03, 1.3), M['lamp'], 0.0),
         box('Face', (0.16, 0.03, 0.08), (-0.27, 0.02, 1.12), M['skin'], 0.01),
         box('Torso', (0.34, 0.2, 0.42), (-0.27, -0.16, 0.86), M['orange'], 0.04),
         box('Reflex', (0.345, 0.205, 0.03), (-0.27, -0.16, 0.9), M['cream'], 0.0),
         box('Thighs', (0.32, 0.36, 0.13), (-0.27, 0.02, 0.69), M['orange'], 0.03),
         pipe('ArmL', (-0.43, -0.12, 1.0), (-0.38, 0.2, 0.95), 0.05, M['orange'], 6),
         pipe('ArmR', (-0.11, -0.12, 1.0), (-0.16, 0.2, 0.95), 0.05, M['orange'], 6),
         sphere('HandL', 0.05, (-0.38, 0.21, 0.95), M['dark'], 1),
         sphere('HandR', 0.05, (-0.16, 0.21, 0.95), M['dark'], 1)]
    attach(join(d, 'Driver'), root)

    for nm, x, y in (('RL', -0.66, -0.82), ('RR', 0.66, -0.82)):
        attach(wheel('Wheel' + nm, x, y), root)
    for nm, x, y in (('L', -0.66, 0.82), ('R', 0.66, 0.82)):
        st = empty('Steer' + nm, (x, y, 0.3))
        attach(st, root)
        attach(wheel('WheelF' + nm, x, y), st)
    export('car')


if not os.environ.get('SKALA_SKIP') or os.environ.get('SKALA_SKIP') == 'bil':
    car()
print('KLART6')
