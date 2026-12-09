"""Procedural art generated at startup (no image files shipped):
menu backdrop layers and SVG ornaments."""
import io
import math
import random
import pygame

LW, LH = 1920, 1080
MARGIN = 240  # extra width for parallax


def _jag(x0, x1, y0, y1, rough, rnd, n=7):
    """Midpoint-displaced ridge from (x0,y0) to (x1,y1)."""
    pts = [(x0, y0), (x1, y1)]
    for level in range(n):
        new = [pts[0]]
        for a, b in zip(pts, pts[1:]):
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            d = math.hypot(b[0] - a[0], b[1] - a[1])
            my += (rnd.random() - 0.5) * d * rough
            mx += (rnd.random() - 0.5) * d * rough * 0.3
            new += [(mx, my), b]
        pts = new
    return pts


def _rock(surf, poly, base, rim, rim_dx, rnd, facets=70, light=None):
    W, H = surf.get_size()
    tmp = pygame.Surface((W, H), pygame.SRCALPHA)
    pygame.draw.polygon(tmp, rim, [(x + rim_dx, y - 2) for x, y in poly])
    pygame.draw.polygon(tmp, base, poly)
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
    # angular facets: small brightness shifts (RGB-only blends keep the silhouette)
    for _ in range(facets):
        cx, cy = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        r = rnd.uniform(25, 110)
        tri = [(cx + math.cos(a) * r * rnd.uniform(0.6, 1.2), cy + math.sin(a) * r * rnd.uniform(0.35, 0.9))
               for a in (rnd.uniform(0, 2), rnd.uniform(2, 4), rnd.uniform(4, 6.2))]
        layer = pygame.Surface((W, H), pygame.SRCALPHA)
        v = rnd.randint(3, 11)
        pygame.draw.polygon(layer, (v, v, v), tri)
        tmp.blit(layer, (0, 0), special_flags=pygame.BLEND_RGB_ADD if rnd.random() < 0.5 else pygame.BLEND_RGB_SUB)
    # light falloff: darker toward the bottom and away from the moon side
    shade = pygame.Surface((W, H))
    for y in range(int(max(0, y0)), H, 4):
        k = 1.0 - 0.55 * min(1, max(0, (y - y0) / max(1, (y1 - y0))))
        c = int(255 * k)
        shade.fill((c, c, c), (0, y, W, 4))
    tmp.blit(shade, (0, 0), special_flags=pygame.BLEND_RGB_MULT)
    # cracks
    for _ in range(facets // 4):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        xi, yi = int(min(max(x, 0), W - 1)), int(min(max(y, 0), H - 1))
        if tmp.get_at((xi, yi))[3] == 0:
            continue
        pts = [(x, y)]
        for _ in range(4):
            x += rnd.uniform(-22, 22); y += rnd.uniform(6, 28)
            pts.append((x, y))
        line = pygame.Surface((W, H), pygame.SRCALPHA)
        pygame.draw.lines(line, (14, 14, 14), False, pts, 2)
        tmp.blit(line, (0, 0), special_flags=pygame.BLEND_RGB_SUB)
    surf.blit(tmp, (0, 0))


def _tower(s, x, base, w, h, roof, rnd, round_=False, wins=2, col=(22, 15, 16), rim=(150, 24, 18)):
    body = pygame.Rect(0, 0, w, h)
    body.midbottom = (x, base)
    shapes = [[body.topleft, body.topright, body.bottomright, body.bottomleft]]
    # crenellations
    n = 4 if w < 40 else 6
    for i in range(n):
        if i % 2 == 0:
            cw = w / n
            shapes.append([(body.left + i * cw, body.top), (body.left + (i + 1) * cw, body.top),
                           (body.left + (i + 1) * cw, body.top - w * 0.14), (body.left + i * cw, body.top - w * 0.14)])
    if roof:
        top = body.top - w * 0.05
        shapes.append([(body.left - w * 0.12, top), (body.right + w * 0.12, top), (x, top - roof)])
        shapes.append([(x - 1.5, top - roof + 2), (x + 1.5, top - roof + 2), (x, top - roof - roof * 0.3)])
    for sh in shapes:
        pygame.draw.polygon(s, rim, [(px + 3, py - 1) for px, py in sh])
    for sh in shapes:
        pygame.draw.polygon(s, col, sh)
    for _ in range(wins):
        if rnd.random() < 0.4:
            continue
        wx = x + rnd.uniform(-0.25, 0.25) * w
        wy = body.top + rnd.uniform(0.15, 0.7) * h
        pygame.draw.rect(s, (255, 70, 30), (wx - 2, wy, 4, max(6, w * 0.18)))


def menu_layers(seed=7):
    """Returns list of (surface, depth, fog_color, fog_amount)."""
    rnd = random.Random(seed)
    W = LW + MARGIN
    layers = []
    fog = (0.11, 0.02, 0.025)

    # 1. distant ridge
    s = pygame.Surface((W, LH), pygame.SRCALPHA)
    pts = _jag(0, W, 720, 700, 0.5, rnd, 7)
    _rock(s, pts + [(W, LH), (0, LH)], (34, 14, 16), (110, 20, 16), 2, rnd, 30)
    layers.append((s, 0.15, fog, 0.45))

    # 2. castle on its crag
    s = pygame.Surface((W, LH), pygame.SRCALPHA)
    cx = int(W * 0.44)
    crag = _jag(cx - 420, cx + 520, 770, 800, 0.35, rnd, 6)
    _rock(s, [(cx - 520, LH)] + [(cx - 420, 800)] + crag + [(cx + 640, LH)], (30, 24, 25), (170, 30, 22), 3, rnd, 40)
    base = 660
    spec = [  # dx, width, height, roof, round
        (-330, 40, 150, 60, False), (-270, 30, 200, 70, True), (-200, 56, 260, 80, False), (-120, 30, 330, 110, True),
        (120, 30, 340, 115, True), (200, 56, 280, 90, False), (280, 30, 210, 75, True), (350, 46, 170, 60, False),
        (430, 26, 140, 55, True),
    ]
    wall = pygame.Rect(0, 0, 700, 70); wall.midbottom = (cx + 20, base + 70)
    pygame.draw.rect(s, (150, 24, 18), wall.move(3, -1)); pygame.draw.rect(s, (22, 15, 16), wall)
    for dx, w, h, r, rd in spec:
        _tower(s, cx + dx, base + 60, w, h, r, rnd, rd)
    # central keep, stacked tiers and a long spire
    _tower(s, cx, base + 60, 120, 280, 0, rnd, wins=4)
    _tower(s, cx, base - 220, 84, 140, 0, rnd, wins=3)
    _tower(s, cx, base - 360, 54, 110, 230, rnd, wins=2)
    pygame.draw.ellipse(s, (255, 80, 36), (cx - 14, base - 160, 28, 30))
    pygame.draw.rect(s, (255, 80, 36), (cx - 14, base - 146, 28, 40))
    # lower chapel wing
    _tower(s, cx + 520, base + 120, 130, 120, 70, rnd, wins=3)
    layers.append((s, 0.3, fog, 0.18))

    # 3. framing cliffs
    s = pygame.Surface((W, LH), pygame.SRCALPHA)
    left = [(0, 40)] + _jag(0, 420, 40, 300, 0.3, rnd, 5)[1:] + _jag(420, 520, 300, 700, 0.4, rnd, 4)[1:] + _jag(520, 380, 700, LH, 0.3, rnd, 4)[1:] + [(0, LH)]
    _rock(s, left, (46, 52, 52), (190, 36, 26), 4, rnd, 90)
    rx = W - 20
    right = [(W, 120)] + _jag(W, W - 380, 120, 260, 0.35, rnd, 5)[1:] + _jag(W - 380, W - 600, 260, 560, 0.4, rnd, 4)[1:] + _jag(W - 600, W - 480, 560, LH, 0.3, rnd, 4)[1:] + [(rx, LH)]
    _rock(s, right, (44, 50, 50), (190, 36, 26), -4, rnd, 90)
    layers.append((s, 0.7, fog, 0.05))

    # 4. foreground rubble and broken pillars
    s = pygame.Surface((W, LH), pygame.SRCALPHA)
    for i in range(9):
        x = rnd.uniform(200, W - 200)
        w = rnd.uniform(80, 220)
        top = LH - rnd.uniform(40, 120)
        poly = _jag(x - w / 2, x + w / 2, LH, LH, 0.0, rnd, 1)
        poly = [(x - w / 2, LH), (x - w * 0.3, top + rnd.uniform(0, 30)), (x + w * 0.1, top), (x + w * 0.45, top + rnd.uniform(10, 40)), (x + w / 2, LH)]
        _rock(s, poly, (26, 24, 24), (120, 20, 16), 2, rnd, 6)
    for x, h, tilt in ((W * 0.36, 210, 0.08), (W * 0.6, 160, -0.12)):
        pts = [(-26, 0), (26, 0), (22 + tilt * h, -h), (-30 + tilt * h, -h + 18)]
        pygame.draw.polygon(s, (110, 20, 16), [(x + px + 3, LH + py) for px, py in pts])
        pygame.draw.polygon(s, (28, 24, 24), [(x + px, LH + py) for px, py in pts])
        for k in range(1, 4):
            pygame.draw.line(s, (16, 13, 13), (x - 24 + tilt * h * k / 4, LH - h * k / 4), (x + 22 + tilt * h * k / 4, LH - h * k / 4), 2)
    layers.append((s, 1.2, fog, 0.0))
    return layers


# ---------------- SVG ornaments ----------------
def svg_surface(svg, size):
    return pygame.image.load_sized_svg(io.BytesIO(svg.encode()), size)


def sigil(color='#ece4d6'):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 60 24">
  <path d="M4 12 L22 12 M38 12 L56 12" stroke="{color}" stroke-width="1"/>
  <path d="M22 4 L38 20 M38 4 L22 20" stroke="{color}" stroke-width="2.2" stroke-linecap="round"/>
  <path d="M30 6 L33 12 L30 18 L27 12 Z" fill="{color}"/>
  <circle cx="20" cy="12" r="1.6" fill="{color}"/><circle cx="40" cy="12" r="1.6" fill="{color}"/></svg>'''


def corner(color='#ece4d6'):
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">
  <path d="M2 62 C2 30 10 10 40 4 C30 10 18 18 14 34 C22 22 34 18 46 20 C34 24 24 32 20 48" fill="none" stroke="{color}" stroke-width="2"/>
  <path d="M40 4 q8 -2 14 2 q-8 0 -12 4z M14 34 q-6 -4 -6 -10 q4 6 8 7z M46 20 q6 0 10 5 q-6 -2 -11 -2z M20 48 q-7 0 -10 -4 q6 1 10 1z" fill="{color}"/>
  <circle cx="2" cy="62" r="2.4" fill="{color}"/></svg>'''


def thorn_vine(height=440, color='#cfc6b6'):
    d = 'M14 0'
    thorns = []
    for y in range(0, height + 1, 20):
        x = 14 + math.sin(y / 34) * 6
        d += f' L{x:.1f} {y}'
        if (y // 20) % 2 == 1:
            s = 1 if (y // 20) % 4 == 1 else -1
            thorns.append(f'<path d="M{x:.1f} {y} q{s * 6} -2 {s * 10} -8 q{-s * 3} 5 {-s * 9} 11z" fill="{color}"/>')
    d2 = 'M14 0' + ''.join(f' L{14 + math.sin(y / 34 + 2.5) * 7:.1f} {y}' for y in range(0, height + 1, 10))
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 28 {height}">
  <path d="{d}" fill="none" stroke="{color}" stroke-width="2.2"/>
  <path d="{d2}" fill="none" stroke="{color}" stroke-width="1.2" opacity=".7"/>{''.join(thorns)}</svg>'''


def skull(variant):
    ink = '#120d0d'
    shade = f'fill="{ink}" fill-opacity=".32"'
    open_ = 4 if variant == 0 else (26 if variant == 2 else 18)
    teeth = [62, 72, 82, 92, 102, 112, 122, 132]
    top = ''.join(f'<path d="M{x} 150 C{x} {160 + (i % 2) * 2} {x + 9} {160 + (i % 2) * 2} {x + 9} 150" fill="#efe8da" stroke-width="1.6"/>' +
                  (f'<path d="M{x + 1} 152 L{x + 4.5} 172 L{x + 8} 152" fill="#efe8da" stroke-width="1.6"/>' if variant >= 1 and i in (0, 7) else '')
                  for i, x in enumerate(teeth))
    bot = ''.join(f'<path d="M{x + 1} 166 C{x + 1} {157 - (i % 2)} {x + 9} {157 - (i % 2)} {x + 9} 166" fill="#efe8da" stroke-width="1.6"/>' for i, x in enumerate(teeth))
    thorns = ''
    if variant == 0:
        thorns = '''<g stroke="#cfc6b6" stroke-width="1.6" fill="none" opacity=".55">
          <path d="M8 120 C20 40 60 0 100 -2 C140 0 180 40 192 120"/></g>'''
    spikes = ''
    if variant == 2:
        spikes = f'''<g stroke="{ink}" stroke-width="2" stroke-linejoin="round" fill="#e3dccd">
          <path d="M44 62 L-4 24 L52 76z"/><path d="M160 58 L210 20 L150 76z"/><path d="M98 22 L104 -16 L112 22z"/>
          <path d="M150 150 L206 188 L140 166z"/><path d="M56 164 L8 210 L72 172z"/></g>'''
    cracks = ''
    if variant >= 1:
        extra = '<path d="M112 20 L106 40 L118 52 L110 70"/><path d="M160 96 L148 104 L152 118"/>' if variant == 2 else ''
        cracks = f'''<g stroke="{ink}" stroke-width="2.2" fill="none" stroke-linecap="round">
          <path d="M78 26 L84 44 L74 58 L82 70"/><path d="M84 44 L96 50"/><path d="M140 40 L130 56 L138 66"/><path d="M42 84 L54 92 L50 104"/>{extra}</g>'''
    eyes = '<circle cx="76" cy="92" r="3" fill="#b8261c" stroke="none"/><circle cx="126" cy="92" r="3" fill="#b8261c" stroke="none"/>' if variant == 0 else ''
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="-12 -20 224 250">
  <defs><radialGradient id="g" cx="45%" cy="35%" r="70%"><stop offset="0" stop-color="#efe8da"/><stop offset=".7" stop-color="#cfc6b4"/><stop offset="1" stop-color="#9a9282"/></radialGradient></defs>
  {thorns}{spikes}
  <g stroke="{ink}" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">
    <path d="M100 14 C52 14 28 50 30 92 C31 110 38 122 46 130 C50 138 52 146 56 150 L146 150 C150 146 152 138 156 130 C164 122 171 110 172 92 C174 50 148 14 100 14Z" fill="url(#g)"/>
    <path d="M32 96 C34 118 44 128 52 140 L58 118 C46 112 40 104 32 96Z" {shade}/>
    <path d="M170 94 C168 116 158 128 150 140 L144 118 C156 112 162 104 170 94Z" {shade}/>
    <path d="M60 30 C66 50 64 70 54 84" fill="none" stroke-width="1.2"/>
    <path d="M146 34 C138 52 140 70 150 84" fill="none" stroke-width="1.2"/>
    <path d="M52 84 C56 70 70 64 86 68 C98 72 100 88 94 102 C88 114 70 116 60 108 C54 102 52 94 52 84Z" fill="#0d0909"/>
    <path d="M150 84 C146 70 132 64 116 68 C104 72 102 88 108 102 C114 114 132 116 142 108 C148 102 150 94 150 84Z" fill="#0d0909"/>
    <path d="M50 80 C60 62 84 60 96 72" fill="none" stroke-width="3.4"/>
    <path d="M152 80 C142 62 118 60 106 72" fill="none" stroke-width="3.4"/>
    {eyes}
    <path d="M48 112 C56 124 70 126 82 122" fill="none" stroke-width="1.6"/>
    <path d="M154 112 C146 124 132 126 120 122" fill="none" stroke-width="1.6"/>
    <path d="M100 106 C94 116 90 126 92 132 L100 128 L108 132 C110 126 106 116 100 106Z" fill="#0d0909"/>
    <path d="M62 138 C74 134 128 134 140 138 L138 152 L64 152Z" fill="url(#g)"/>
    {top}
    <path d="M60 156 C80 {158 + open_} 122 {158 + open_} 142 156 L142 {160 + open_} L60 {160 + open_}Z" fill="#0d0909"/>
    <g transform="translate(0 {open_})">{bot}
      <path d="M52 152 C50 172 60 192 82 196 C94 198 108 198 120 196 C142 192 152 172 150 152 L140 164 C124 168 78 168 62 164Z" fill="url(#g)"/>
      <path d="M58 168 C64 184 80 192 100 192 C120 192 138 184 144 168 C140 178 120 186 100 186 C80 186 62 178 58 168Z" {shade} stroke="none"/>
    </g>
  </g>{cracks}</svg>'''


def castle_thumb(size, tint):
    """Save-slot thumbnail: tinted sky with a castle silhouette."""
    w, h = size
    s = pygame.Surface(size, pygame.SRCALPHA)
    cols = {'crimson': ((194, 42, 28), (26, 5, 6)), 'amber': ((154, 122, 58), (18, 12, 6)), 'verdant': ((47, 106, 98), (6, 18, 16))}[tint]
    for y in range(h):
        k = y / h
        c = [int(cols[0][i] * (1 - k) * 0.8 + cols[1][i] * k) for i in range(3)]
        pygame.draw.line(s, c, (0, y), (w, y))
    if tint == 'crimson':
        pygame.draw.circle(s, (200, 40, 28), (int(w * 0.62), int(h * 0.35)), int(h * 0.28))
    pts = [(0, h), (0, h * .8), (w * .1, h * .78), (w * .12, h * .6), (w * .15, h * .5), (w * .17, h * .6), (w * .2, h * .6), (w * .2, h * .72),
           (w * .3, h * .7), (w * .31, h * .4), (w * .34, h * .22), (w * .36, h * .4), (w * .38, h * .4), (w * .38, h * .58), (w * .44, h * .58),
           (w * .44, h * .3), (w * .48, h * .06), (w * .52, h * .3), (w * .52, h * .56), (w * .6, h * .56), (w * .6, h * .36), (w * .63, h * .18),
           (w * .66, h * .36), (w * .67, h * .64), (w * .75, h * .62), (w * .75, h * .5), (w * .8, h * .5), (w * .8, h * .66), (w * .9, h * .7), (w, h * .74), (w, h)]
    pygame.draw.polygon(s, (7, 5, 5), pts)
    pygame.draw.rect(s, (255, 58, 28), (w * .47, h * .36, 3, 7))
    # fade to the left
    fade = pygame.Surface(size, pygame.SRCALPHA)
    for x in range(w):
        a = int(255 * min(1, x / (w * 0.45)))
        pygame.draw.line(fade, (255, 255, 255, a), (x, 0), (x, h))
    s.blit(fade, (0, 0), special_flags=pygame.BLEND_RGBA_MULT)
    return s
