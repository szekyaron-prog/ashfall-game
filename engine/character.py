"""Procedural placeholder character, rebuilt from creation choices."""
import math
from .mesh import (Mesh, T, S, RX, RY, RZ, chain, hexcol, sphere, capsule, cylinder, cone,
                   box, torus, tube, ellipse_plane)

SKIN_TONES = {
    'default': ['#f1d0b4', '#d9a77f', '#b07a52', '#7d5136', '#4a2e22', '#2b1a14'],
    'clank': ['#8a8f96', '#b08d57', '#6b4b2f', '#5a6a60', '#3c3c42', '#a47a5a'],
    'drakona': ['#5b2c2a', '#2f4a3a', '#2a3c5a', '#6b5a2a', '#1f1f24', '#7a2018'],
    'faerie': ['#b9d7c9', '#c6b5e0', '#e0c3a8', '#9fc0de', '#d7a7b8', '#8fb59a'],
    'firbolg': ['#6a4a35', '#3e2c22', '#8b6a4c', '#a9a39a', '#2a2420', '#5a3b2d'],
    'fungril': ['#c9b9a3', '#8a5a44', '#6a7a4a', '#a35a5a', '#5a4a6a', '#d8d0c0'],
    'galapa': ['#5a6a3a', '#4a5a44', '#7a7a4a', '#3a4a3a', '#6a5a3a', '#8a8a6a'],
    'goblin': ['#6f8a4a', '#8aa05a', '#5a6a4a', '#9a8a5a', '#4a6a5a', '#7a5a4a'],
    'infernis': ['#8a2a22', '#5a1a2a', '#3a2a4a', '#a04030', '#2a1a1a', '#c9a08a'],
    'katari': ['#c9a06a', '#3a3030', '#e0d6c8', '#8a5a3a', '#6a6a6a', '#d08a3a'],
    'orc': ['#5a7a4a', '#7a8a5a', '#8a7a6a', '#4a5a4a', '#6a5a4a', '#9a8a7a'],
    'ribbet': ['#4a7a3a', '#7aa04a', '#3a5a6a', '#a07a2a', '#7a3a3a', '#2a4a3a'],
    'simiah': ['#5a4030', '#3a2a22', '#8a6a4a', '#2a2a2a', '#a08060', '#6a5a5a'],
}
HAIR_COLORS = ['#141010', '#3a2418', '#6b3e22', '#a0662f', '#d9c08a', '#e6e1d6', '#7a1414', '#2a2a3a']
HAIR_STYLES = ['Shaved', 'Cropped', 'Long', 'Topknot', 'Braided']

SHAPE = {
    'clank': (1.0, 1.05), 'drakona': (1.12, 1.1), 'dwarf': (0.76, 1.3), 'elf': (1.1, 0.88), 'faerie': (0.85, 0.82),
    'faun': (0.98, 0.95), 'firbolg': (1.2, 1.3), 'fungril': (0.95, 0.95), 'galapa': (0.92, 1.2), 'giant': (1.38, 1.32),
    'goblin': (0.62, 0.9), 'halfling': (0.64, 0.98), 'human': (1.0, 1.0), 'infernis': (1.06, 1.0), 'katari': (0.98, 0.92),
    'orc': (1.05, 1.22), 'ribbet': (0.7, 1.05), 'simiah': (0.95, 0.95),
}
LOOK = {
    'bard': ('#5a1420', '#b08a3a', 'cloth', False, True, False),
    'druid': ('#2f3a22', '#6a5a3a', 'leather', True, False, False),
    'guardian': ('#3a3a40', '#7a1414', 'heavy', False, True, False),
    'ranger': ('#2a3328', '#5a4430', 'leather', False, True, True),
    'rogue': ('#1a1a1e', '#4a3a30', 'cloth', False, True, True),
    'seraph': ('#d9cfbd', '#b08a3a', 'heavy', False, True, False),
    'sorcerer': ('#2a1030', '#8a2a5a', 'cloth', True, False, False),
    'warrior': ('#4a2a20', '#6a6a70', 'heavy', False, False, False),
    'wizard': ('#1c2238', '#a08a50', 'cloth', True, False, True),
    'none': ('#4a3e34', '#6a5a3a', 'cloth', False, False, False),
}
SHORT = {'dwarf', 'halfling', 'goblin', 'ribbet'}


def dim(c, k):
    return tuple(x * k for x in (hexcol(c) if isinstance(c, str) else c))


GLOW = (3.2, 0.7, 0.35)  # >1 = emissive in the shader
METAL = (0.55, 0.55, 0.6)
DARK_METAL = (0.22, 0.22, 0.25)
LEATHER = hexcol('#3a2618')
BONE = hexcol('#d8ccb4')


def model_height(ancestry):
    return SHAPE.get(ancestry, (1, 1))[0]


def build(ancestry='human', cls='none', skin='#d9a77f', hair='#3a2418', hair_style='Cropped'):
    h_scale, w = SHAPE.get(ancestry, (1.0, 1.0))
    cloth_c, trim_c, armor, robe, cape, hood = LOOK.get(cls, LOOK['none'])
    m = Mesh()
    short = ancestry in SHORT
    hs_total = h_scale * (1.18 if short else 1.0)
    m.push(S(hs_total))

    clank = ancestry == 'clank'
    SK = hexcol(skin)
    if clank:
        SK = tuple(min(1, c * 1.15) for c in SK)
    SKD = dim(SK, 0.6)
    HR = hexcol(hair)
    CL = hexcol(cloth_c)
    TR = hexcol(trim_c)

    hip = 0.78 if short else 0.95
    chest, shoulder_y, neck_y = 1.42, 1.45, 1.52
    head_r = 0.14 if short else 0.115
    head_y = neck_y + head_r * 1.25
    sx = 0.2 * w
    arm_len = 1.25 if ancestry == 'simiah' else 1.0

    def ball(r, col, x, y, z, a=1, b=1, c=1, extra=None):
        mm = chain(T(x, y, z), extra or S(1), S(a, b, c))
        m.add(sphere(r), col, mm)

    # legs
    leg_c = CL if robe else LEATHER
    for s in (-1, 1):
        hipP = (s * 0.09 * w, hip, 0)
        if ancestry == 'faun':
            knee = (s * 0.1 * w, hip * 0.6, 0.09)
            hock = (s * 0.1 * w, hip * 0.25, -0.08)
            m.limb(hipP, knee, 0.075 * w, HR)
            m.limb(knee, hock, 0.05, HR)
            m.limb(hock, (s * 0.1 * w, 0.05, 0.02), 0.035, HR)
            ball(0.05, DARK_METAL, s * 0.1 * w, 0.04, 0.03, 1, 0.8, 1.2)
        else:
            knee = (s * 0.1 * w, hip * 0.52, 0.02)
            ankle = (s * 0.1 * w, 0.08, 0)
            m.limb(hipP, knee, 0.07 * w, leg_c)
            m.limb(knee, ankle, 0.055 * w, leg_c)
            if clank:
                ball(0.06 * w, DARK_METAL, *knee)
            foot = SK if ancestry in ('halfling', 'ribbet') else LEATHER
            ball(0.07, foot, s * 0.1 * w, 0.05, 0.05, w, 0.7, 2.4 if ancestry == 'ribbet' else 1.8)
            if not robe and armor != 'cloth':
                m.limb((s * 0.1 * w, 0.12, 0.01), (s * 0.1 * w, 0.32, 0.03), 0.065 * w, LEATHER)

    # torso
    torso_c = METAL if armor == 'heavy' else LEATHER if armor == 'leather' else CL
    ball(0.17 * w, CL, 0, hip + 0.04, 0, 1, 0.7, 0.75)
    m.limb((0, hip + 0.12, 0), (0, chest, 0), 0.17 * w, torso_c, rz=0.72)
    if armor == 'heavy':
        m.add(box(0.2 * w, 0.62, 0.02), CL, T(0, hip + 0.06, 0.13 * w))
        for s in (-1, 1):
            ball(0.1 * w, METAL, s * sx, shoulder_y + 0.02, 0, 1.2, 0.8, 1.1)
            ball(0.085 * w, DARK_METAL, s * sx * 1.05, shoulder_y - 0.04, 0, 1.25, 0.6, 1.15)
    elif armor == 'leather':
        for s in (-1, 1):
            ball(0.075 * w, LEATHER, s * sx, shoulder_y, 0, 1.2, 0.7, 1.1)
    m.add(torus(0.155 * w, 0.022, 24, 6), LEATHER, chain(T(0, hip + 0.12, 0), S(1, 1, 0.78), RX(math.pi / 2)))
    m.add(box(0.05, 0.045, 0.02), TR, T(0, hip + 0.12, 0.125 * w))
    if robe:
        hh = hip - 0.05
        m.add(cylinder(0.3 * w, 0.16 * w, hh, 18, capped=False), CL, chain(T(0, hh / 2 + 0.05, 0), S(1, 1, 0.8)))
        m.add(torus(0.3 * w, 0.012, 32, 5), TR, chain(T(0, 0.06, 0), S(1, 1, 0.8), RX(math.pi / 2)))
    else:
        m.add(cylinder(0.21 * w, 0.17 * w, 0.24, 14, capped=False), DARK_METAL if armor == 'heavy' else CL, chain(T(0, hip - 0.04, 0), S(1, 1, 0.8)))
    if cape:
        ch = shoulder_y - 0.1
        m.add(cylinder(0.34 * w, 0.2 * w, ch, 16, capped=False, arc=math.pi * 0.76, arc_start=math.pi * 1.12),
              dim(CL, 0.7), T(0, ch / 2 + 0.12, -0.02))

    # arms
    hands = {}
    for s in (-1, 1):
        sh = (s * sx, shoulder_y - 0.02, 0)
        el = (s * (sx + 0.06), shoulder_y - 0.3 * arm_len, 0.05 if s == 1 else 0.0)
        wr = (s * (sx + 0.05), shoulder_y - 0.56 * arm_len, 0.16 if s == 1 else 0.08)
        sleeve = METAL if armor == 'heavy' else CL if robe else LEATHER if armor == 'leather' else CL
        m.limb(sh, el, 0.05 * w, sleeve)
        m.limb(el, wr, 0.043 * w, DARK_METAL if armor == 'heavy' else SK)
        if clank:
            ball(0.05 * w, DARK_METAL, *el)
        ball(0.045 * w, HR if ancestry in ('katari', 'firbolg') else SK, wr[0], wr[1] - 0.03, wr[2], 1, 1.2, 1)
        hands[s] = (wr[0], wr[1] - 0.04, wr[2])

    # head
    m.limb((0, neck_y - 0.06, 0), (0, neck_y + 0.04, 0), 0.05 * w, SK)
    m.push(T(0, head_y, 0))
    hr = head_r
    skull_col = SK
    skull_scale = (0.92, 1.05, 1.0)
    eye_col = GLOW if ancestry in ('clank', 'infernis') else (hexcol('#c9a020') if ancestry == 'katari' else (0.08, 0.06, 0.05))

    def eyes(y=0.01, spread=0.042, size=0.016, z=None):
        z = hr * 0.9 if z is None else z
        for s in (-1, 1):
            ball(size, eye_col, s * spread, y, z)

    def ears(length, col=SK, out=1.0):
        for s in (-1, 1):
            m.add(cone(0.025, length, 6), col, chain(T(s * hr * 0.95, 0.01 + length * 0.2, -0.01), RY(s * 0.3), RZ(-s * (math.pi / 2 - 0.5 * out))))

    def horn(col, side, curl=1.0, length=0.18, r=0.03, base=(0, 0, 0), rot=None):
        pts = []
        for i in range(9):
            t = i / 8
            pts.append((side * (t * 0.09 + math.sin(t * 2.2) * 0.05 * curl), t * length, -t * t * 0.12 * curl))
        m.push(chain(T(*base), rot or S(1)))
        m.add(tube(pts, r, 8, taper=0.85), col)
        m.pop()

    def tail(col, r, length, droop, base):
        pts = [(0, 0, 0), (0, -0.1 * droop, -0.18), (0.05, -0.25 * droop, -length * 0.55), (0.12, -0.15 * droop, -length * 0.85), (0.15, 0.05, -length)]
        # smooth the polyline a little
        sm = []
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            for k in range(4):
                t = k / 4
                sm.append(tuple(a[j] + (b[j] - a[j]) * t for j in range(3)))
        sm.append(pts[-1])
        m.pop()  # leave head space
        m.push(T(*base))
        m.add(tube(sm, r, 8, taper=0.4), col)
        m.pop()
        m.push(T(0, head_y, 0))

    show_hair = True
    a = ancestry
    if a == 'elf':
        ears(0.13); eyes()
    elif a == 'infernis':
        eyes(); ears(0.08)
        for s in (-1, 1):
            horn(SKD, s, 1.2, 0.22, 0.028, (s * 0.05, hr * 0.7, 0.03))
        tail(SK, 0.02, 0.5, 1.0, (0, hip, -0.12))
    elif a == 'drakona':
        show_hair = False
        eyes(0.02, 0.05, 0.016, hr * 0.8)
        ball(hr * 0.6, SK, 0, -0.03, hr * 0.75, 0.9, 0.7, 1.3)
        for s in (-1, 1):
            horn(BONE, s, 0.4, 0.26, 0.03, (s * 0.06, hr * 0.5, -0.03), RX(-0.9))
        for i in range(6):
            m.add(cone(0.025, 0.08, 4), SKD, chain(T(0, hr * 0.9 - i * 0.04, -hr * 0.6 - i * 0.02), RX(-0.8)))
        tail(SK, 0.05, 0.9, 1.6, (0, hip - 0.05, -0.1))
    elif a == 'dwarf':
        eyes()
        ball(hr * 0.32, SK, 0, -0.01, hr, 0.8, 1, 0.9)
        m.add(cone(hr * 0.85, hr * 2.2, 10), HR, chain(T(0, -hr * 1.2, hr * 0.5), RX(math.pi + 0.25)))
    elif a == 'faerie':
        eyes(0.01, 0.045, 0.022); ears(0.1)
        wing = (0.55, 0.75, 0.85)
        m.pop()
        for s in (-1, 1):
            for (ln, wd, tilt) in ((0.55, 0.32, 0.25), (0.32, 0.22, -0.55)):
                m.add(ellipse_plane(ln, wd), wing, chain(T(s * (0.06 + ln * 0.45), chest + tilt * 0.3, -0.16), RY(s * -0.5), RZ(s * tilt)))
        m.push(T(0, head_y, 0))
    elif a == 'faun':
        eyes(); ears(0.09)
        for s in (-1, 1):
            horn(BONE, s, 2.2, 0.16, 0.03, (s * 0.05, hr * 0.6, 0))
    elif a == 'firbolg':
        show_hair = False
        skull_col = HR
        eyes(0.03, 0.05, 0.015)
        ball(hr * 0.55, SK, 0, -0.04, hr * 0.78, 1.1, 0.8, 1)
        for s in (-1, 1):
            horn(BONE, s, -0.3, 0.2, 0.03, (s * 0.09, hr * 0.5, 0), RZ(-s * 1.1))
            ball(0.035, HR, s * hr * 1.05, 0.02, -0.01, 1.6, 0.6, 0.9)
        m.add(torus(0.025, 0.006, 12, 6), METAL, T(0, -0.07, hr * 1.18))
    elif a == 'fungril':
        show_hair = False
        eyes(-0.01, 0.04, 0.014)
        m.add(sphere(hr * 2.3, 24, 8, theta_len=math.pi / 2), HR, chain(T(0, hr * 0.55, 0), S(1, 0.6, 1)))
        m.add(cylinder(hr * 2.3, hr * 2.3, 0.005, 24), hexcol('#e8dcc8'), T(0, hr * 0.55, 0))
        for i in range(7):
            ang = i * 2.1
            ball(0.025, BONE, math.cos(ang) * hr * 1.3, hr * 1.55 - (i % 3) * 0.04, math.sin(ang) * hr * 1.3, 1, 0.5, 1)
    elif a == 'galapa':
        show_hair = False
        eyes(0.02, 0.05, 0.018)
        ball(hr * 0.7, SK, 0, -0.03, hr * 0.55, 1, 0.75, 1)
        m.pop()
        m.add(sphere(0.3 * w, 8, 4, theta_len=math.pi / 2), hexcol('#4a3a22'), chain(T(0, (hip + chest) / 2 + 0.05, -0.08), RX(-math.pi / 2), S(1, 0.85, 1)))
        m.push(T(0, head_y, 0))
    elif a == 'giant':
        eyes(0.01, 0.045, 0.017)
        ball(hr * 0.25, SK, 0, -0.02, hr * 0.98)
        ball(hr * 0.75, SK, 0, -hr * 0.45, hr * 0.25, 1.1, 0.6, 0.9)
    elif a == 'goblin':
        eyes(0.015, 0.05, 0.03)
        for s in (-1, 1):
            ball(0.09, SK, s * hr * 1.6, 0.03, -0.02, 1.6, 0.9, 0.12, RY(s * 0.5))
        m.add(cone(0.025, 0.08, 6), SK, chain(T(0, 0, hr), RX(math.pi / 2)))
    elif a == 'halfling':
        eyes()
        for s in (-1, 1):
            ball(0.03, SK, s * hr * 0.95, 0, 0)
    elif a == 'katari':
        eyes(0.02, 0.045, 0.019)
        ball(hr * 0.42, SK, 0, -0.04, hr * 0.8, 1.1, 0.7, 0.8)
        for s in (-1, 1):
            m.add(cone(0.045, 0.1, 4), SK, chain(T(s * hr * 0.65, hr * 0.95, 0), RZ(-s * 0.35)))
        tail(SK, 0.03, 0.85, 0.5, (0, hip, -0.12))
    elif a == 'orc':
        eyes(0.02)
        ball(hr * 0.65, SK, 0, -hr * 0.4, hr * 0.35, 1.1, 0.7, 0.9)
        for s in (-1, 1):
            m.add(cone(0.014, 0.065, 6), BONE, chain(T(s * 0.04, -hr * 0.35, hr * 0.85), RX(-0.3)))
        ears(0.06)
    elif a == 'ribbet':
        show_hair = False
        skull_scale = (1.35, 0.75, 1.15)
        for s in (-1, 1):
            ball(0.045, SK, s * 0.07, hr * 0.55, hr * 0.5)
            ball(0.03, hexcol('#d8b020'), s * 0.075, hr * 0.6, hr * 0.75)
    elif a == 'simiah':
        eyes(0.02)
        skull_col = HR
        ball(hr * 0.55, SKD, 0, -hr * 0.35, hr * 0.65, 1.1, 0.7, 0.8)
        for s in (-1, 1):
            ball(0.035, SKD, s * hr, 0.01, 0, 0.5, 1, 1)
        tail(HR, 0.025, 0.9, -1.2, (0, hip, -0.12))
    elif a == 'clank':
        show_hair = False
        skull_scale = (0.95, 1.1, 0.95)
        m.add(box(hr * 1.4, 0.022, 0.03), GLOW, T(0, 0.01, hr * 0.88))
        m.add(torus(hr * 0.98, 0.012, 24, 6), DARK_METAL, RY(math.pi / 2))
        ball(0.025, DARK_METAL, 0, hr * 1.05, 0)
    else:
        eyes()
        for s in (-1, 1):
            ball(0.025, SK, s * hr * 0.97, 0, 0, 0.6, 1, 1)
    ball(hr, skull_col, 0, 0, 0, *skull_scale)

    if show_hair and hair_style != 'Shaved':
        m.add(sphere(hr * 1.07, 20, 8, theta_len=math.pi * 0.55), HR, chain(T(0, 0.005, -0.01), RX(-0.35)))
        if hair_style == 'Long':
            m.add(capsule(hr * 0.82, hr * 2.2), HR, chain(T(0, -hr * 1.2, -hr * 0.55), S(1, 1, 0.5)))
        elif hair_style == 'Topknot':
            ball(hr * 0.38, HR, 0, hr * 1.15, -hr * 0.3)
        elif hair_style == 'Braided':
            for i in range(6):
                ball(hr * 0.22 * (1 - i * 0.08), HR, 0, -hr * 0.4 - i * hr * 0.34, -hr * 0.95 - i * 0.012)
    if hood and ancestry not in ('fungril', 'drakona', 'firbolg'):
        hc = dim(CL, 0.8)
        ball(hr * 1.22, hc, 0, 0.025, -0.045, 1.02, 1.08, 1)
        m.add(cone(hr * 1.5, hr * 2.2, 16), hc, T(0, -hr * 1.0, -0.05))
    m.pop()  # head

    # weapons
    R, L = hands[1], hands[-1]

    def sword(at, length, wid, rot, col=METAL):
        m.push(chain(T(*at), rot))
        m.add(box(wid, length, 0.01), col, T(0, length / 2 + 0.06, 0))
        m.add(cone(wid * 0.7, wid * 2, 4), col, chain(T(0, length + 0.06 + wid, 0), S(1, 1, 0.2)))
        m.add(box(wid * 4.5, 0.02, 0.03), TR, T(0, 0.05, 0))
        m.add(cylinder(0.014, 0.014, 0.12, 8), LEATHER)
        m.add(sphere(0.022, 10, 8), TR, T(0, -0.07, 0))
        m.pop()

    def staff(at, length, rot, crystal=True):
        m.push(chain(T(*at), rot))
        m.add(cylinder(0.02, 0.016, length, 8), hexcol('#2a1a12'), T(0, length * 0.35, 0))
        if crystal:
            m.add(sphere(0.055, 4, 2), GLOW, chain(T(0, length * 0.85 + 0.06, 0), S(1, 1.6, 1)))
            m.add(torus(0.06, 0.008, 12, 5, math.pi * 1.4), DARK_METAL, chain(T(0, length * 0.85 + 0.04, 0), RZ(math.pi * 1.2)))
        else:
            m.add(sphere(0.07, 6, 4), hexcol('#4a6a2a'), T(0, length * 0.82, 0))
        m.pop()

    def axe(at, length, rot, col=METAL, double=False):
        m.push(chain(T(*at), rot))
        m.add(cylinder(0.016, 0.016, length, 8), LEATHER, T(0, length * 0.3, 0))
        for d in ((1, -1) if double else (1,)):
            m.add(cylinder(0.12, 0.05, 0.02, 3), col, chain(T(d * 0.1, length * 0.75, 0), RZ(d * math.pi / 2), RY(math.pi / 6)))
        m.pop()

    def shield(at, r):
        m.push(chain(T(at[0] - 0.06, at[1], at[2]), RY(-math.pi / 2 + 0.2), RX(math.pi / 2)))
        m.add(cylinder(r, r, 0.025, 24), hexcol('#3a2618'))
        m.add(torus(r, 0.012, 24, 5), DARK_METAL, RX(math.pi / 2))
        m.add(sphere(0.04, 10, 8), METAL, chain(T(0, 0.02, 0), S(1, 0.6, 1)))
        m.pop()

    if cls == 'warrior':
        sword(R, 0.85, 0.045, RX(0.35))
    elif cls == 'guardian':
        axe(R, 0.9, RX(0.3), METAL, True)
    elif cls == 'bard':
        sword(R, 0.72, 0.018, RX(0.5)); sword(L, 0.2, 0.025, RX(0.4))
    elif cls == 'rogue':
        sword(R, 0.28, 0.03, RX(math.pi - 0.3)); sword(L, 0.22, 0.025, RX(math.pi - 0.3))
    elif cls == 'seraph':
        axe(R, 0.6, RX(0.3), TR); shield(L, 0.18)
    elif cls == 'druid':
        staff(R, 1.2, RX(0.06), False); shield(L, 0.16)
    elif cls == 'wizard':
        staff(R, 1.55, RX(0.05))
    elif cls == 'sorcerer':
        staff(R, 1.1, RX(0.1)); ball(0.05, GLOW, L[0], L[1] + 0.08, L[2])
    elif cls == 'ranger':
        m.push(chain(T(L[0], L[1] + 0.05, L[2]), RY(math.pi / 2)))
        m.add(torus(0.45, 0.012, 24, 5, math.pi * 0.75), hexcol('#3a2214'), RZ(math.pi * 0.625 - math.pi))
        m.add(cylinder(0.002, 0.002, 0.83, 4), BONE, T(-0.18, 0, 0))
        m.pop()
        m.add(cylinder(0.04, 0.05, 0.45, 10), LEATHER, chain(T(0.1, chest - 0.05, -0.16), RZ(-0.4)))
    m.pop()
    return m
