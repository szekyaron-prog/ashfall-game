"""UI toolkit on pygame surfaces: fonts, cached text, ornate frames,
buttons with hover, tooltips."""
import os
import functools
import pygame
from . import art

BONE = (236, 228, 214)
BONE_DIM = (163, 154, 141)
BONE_FAINT = (109, 101, 92)
INK = (11, 8, 9)
BLOOD = (143, 29, 26)
BLOOD_BRIGHT = (208, 55, 42)
GOLD = (201, 164, 90)
HOPE = (217, 179, 90)
FEAR = (154, 47, 176)
PANEL = (14, 10, 11, 222)
LINE = (236, 228, 214, 56)
LINE_STRONG = (236, 228, 214, 140)

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT_DIR = os.path.join(ROOT, 'assets', 'fonts')
FILES = {'black': 'grenze.ttf', 'fell': 'fell.ttf', 'fell_i': 'fell_italic.ttf', 'serif': 'cormorant.ttf',
         'serif_b': 'cormorant_bold.ttf', 'serif_i': 'cormorant_italic.ttf'}


@functools.lru_cache(maxsize=None)
def font(kind, size):
    return pygame.font.Font(os.path.join(FONT_DIR, FILES[kind]), size)


@functools.lru_cache(maxsize=4096)
def text(s, kind, size, color, spacing=0):
    f = font(kind, size)
    if spacing:
        parts = [f.render(ch, True, color) for ch in s]
        w = sum(p.get_width() for p in parts) + spacing * max(0, len(parts) - 1)
        out = pygame.Surface((max(1, w), f.get_height()), pygame.SRCALPHA)
        x = 0
        for p in parts:
            out.blit(p, (x, 0)); x += p.get_width() + spacing
        return out
    return f.render(s, True, color)


def blit_text(surf, s, kind, size, color, pos, anchor='topleft', spacing=0, shadow=False):
    img = text(s, kind, size, color, spacing)
    r = img.get_rect(**{anchor: pos})
    if shadow:
        sh = text(s, kind, size, (0, 0, 0), spacing).copy()
        sh.set_alpha(170)
        for dx, dy in ((0, 3), (2, 4), (-2, 4)):
            surf.blit(sh, r.move(dx, dy))
    surf.blit(img, r)
    return r


@functools.lru_cache(maxsize=2048)
def wrap(s, kind, size, width):
    f = font(kind, size)
    lines, cur = [], ''
    for word in s.split(' '):
        t = (cur + ' ' + word).strip()
        if f.size(t)[0] <= width or not cur:
            cur = t
        else:
            lines.append(cur); cur = word
    if cur:
        lines.append(cur)
    return tuple(lines)


def blit_para(surf, s, kind, size, color, pos, width, lh=None):
    lh = lh or int(size * 1.3)
    x, y = pos
    for line in wrap(s, kind, size, width):
        surf.blit(text(line, kind, size, color), (x, y))
        y += lh
    return y


@functools.lru_cache(maxsize=1024)
def _arect(w, h, color, width):
    tmp = pygame.Surface((w, h), pygame.SRCALPHA)
    pygame.draw.rect(tmp, color, (0, 0, w, h), width)
    return tmp


def alpha_rect(surf, color, rect, width=0):
    r = pygame.Rect(rect)
    if len(color) == 4 and color[3] < 255:
        surf.blit(_arect(r.w, r.h, tuple(color), width), r.topleft)
    else:
        pygame.draw.rect(surf, color[:3], r, width)


@functools.lru_cache(maxsize=256)
def _hline_surf(w, color, fade):
    tmp = pygame.Surface((w, 1), pygame.SRCALPHA)
    a0 = color[3] if len(color) == 4 else 255
    for x in range(w):
        a = a0
        if fade == 'right':
            a = int(a0 * (1 - x / w))
        elif fade == 'left':
            a = int(a0 * x / w)
        tmp.set_at((x, 0), (*color[:3], a))
    return tmp


def hline(surf, x0, x1, y, color=LINE, fade=None):
    w = int(x1 - x0)
    if w > 0:
        surf.blit(_hline_surf(w, tuple(color), fade), (int(x0), int(y)))


@functools.lru_cache(maxsize=None)
def ornament(name, w, h, *args):
    svg = getattr(art, name)(*args)
    return art.svg_surface(svg, (w, h))


@functools.lru_cache(maxsize=None)
def corner_set(size, color='#ece4d6'):
    c = ornament('corner', size, size, color)
    return {'bl': c, 'br': pygame.transform.flip(c, True, False), 'tl': pygame.transform.flip(c, False, True),
            'tr': pygame.transform.flip(c, True, True)}


def frame(surf, rect, active=True, fill=(18, 13, 14, 235), corners=30, inner=True):
    r = pygame.Rect(rect)
    if fill:
        alpha_rect(surf, fill, r)
    alpha_rect(surf, LINE_STRONG if active else LINE, r, 1)
    if inner:
        alpha_rect(surf, (236, 228, 214, 60 if active else 22), r.inflate(-10, -10), 1)
    if corners and active:
        cs = corner_set(corners)
        o = corners // 3
        surf.blit(cs['tl'], (r.left - o, r.top - o))
        surf.blit(cs['tr'], (r.right - corners + o, r.top - o))
        surf.blit(cs['bl'], (r.left - o, r.bottom - corners + o))
        surf.blit(cs['br'], (r.right - corners + o, r.bottom - corners + o))


def title_bar(surf, label, y=26, size=86):
    cx = surf.get_width() // 2
    r = blit_text(surf, label, 'black', size, BONE, (cx, y), 'midtop', shadow=True)
    sg = ornament('sigil', 58, 23, '#ece4d6')
    mid = r.centery + 6
    surf.blit(sg, (r.left - 74, mid - 11))
    surf.blit(pygame.transform.flip(sg, True, False), (r.right + 16, mid - 11))
    hline(surf, r.left - 74 - 300, r.left - 80, mid, LINE_STRONG, 'left')
    hline(surf, r.right + 80, r.right + 80 + 300, mid, LINE_STRONG, 'right')
    return r


def kbd_hints(surf, items, y=1030):
    """items: list of (key, label)."""
    imgs = []
    for k, label in items:
        kk = text(k, 'serif', 18, BONE_DIM)
        ll = text(label, 'serif', 22, BONE_DIM)
        imgs.append((kk, ll))
    total = sum(k.get_width() + 16 + 8 + l.get_width() for k, l in imgs) + 36 * (len(imgs) - 1)
    x = surf.get_width() // 2 - total // 2
    for kk, ll in imgs:
        box = pygame.Rect(x, y - 13, kk.get_width() + 16, 26)
        alpha_rect(surf, LINE_STRONG, box, 1)
        surf.blit(kk, kk.get_rect(center=box.center))
        x = box.right + 8
        surf.blit(ll, ll.get_rect(midleft=(x, y)))
        x += ll.get_width() + 36


class Tooltip:
    """Collects hover regions each frame and draws the one under the mouse."""
    def __init__(self):
        self.regions = []
        self.mouse = (0, 0)

    def clear(self):
        self.regions = []

    def add(self, rect, title, body, meta='', kind=''):
        self.regions.append((pygame.Rect(rect), title, body, meta, kind))

    def hovered(self):
        for r in reversed(self.regions):
            if r[0].collidepoint(self.mouse):
                return r
        return None

    def draw(self, surf):
        hit = self.hovered()
        if not hit:
            return
        _, title, body, meta, kind = hit
        W = 400
        lines = wrap(body, 'serif', 21, W - 36)
        h = 18 + (22 if kind else 0) + 34 + (24 if meta else 0) + 16 + len(lines) * 26 + 14
        x, y = self.mouse[0] + 22, self.mouse[1] + 22
        if x + W > surf.get_width() - 8:
            x = self.mouse[0] - W - 22
        if y + h > surf.get_height() - 8:
            y = surf.get_height() - h - 8
        r = pygame.Rect(x, y, W, h)
        frame(surf, r, True, (20, 15, 16, 246), corners=0)
        cy = y + 14
        if kind:
            blit_text(surf, kind.upper(), 'serif', 15, BLOOD_BRIGHT, (x + 18, cy), spacing=2); cy += 22
        blit_text(surf, title, 'fell', 28, BONE, (x + 18, cy)); cy += 34
        if meta:
            blit_text(surf, meta, 'serif_i', 19, GOLD, (x + 18, cy)); cy += 24
        hline(surf, x + 18, x + W - 18, cy + 6, LINE_STRONG, 'right'); cy += 16
        blit_para(surf, body, 'serif', 21, (216, 208, 195), (x + 18, cy), W - 36, 26)


class Button:
    """Simple hit area. Screens draw them; app routes clicks."""
    def __init__(self, rect, on_click, key=None, enabled=True):
        self.rect = pygame.Rect(rect)
        self.on_click = on_click
        self.key = key
        self.enabled = enabled


def draw_button(surf, rect, label, hover, enabled=True, glow=False, size=24):
    r = pygame.Rect(rect)
    alpha_rect(surf, (24, 17, 18, 235), r)
    edge = BLOOD_BRIGHT if glow else (BONE if hover and enabled else BONE_DIM)
    alpha_rect(surf, (*edge, 200 if hover or glow else 130), r, 1)
    alpha_rect(surf, (*edge, 60), r.inflate(-8, -8), 1)
    col = BONE if enabled else BONE_FAINT
    blit_text(surf, label, 'fell', size, col, r.center, 'center')


def arrow(surf, center, d, color, size=16):
    """Drawn arrow (fonts lack the glyph). d = -1 left, 1 right."""
    x, y = center
    pygame.draw.line(surf, color, (x - size * d, y), (x + size * d, y), 3)
    pygame.draw.polygon(surf, color, [(x + (size + 4) * d, y), (x + (size - 8) * d, y - 8), (x + (size - 8) * d, y + 8)])


def circled_x(surf, center, color, r=16):
    pygame.draw.circle(surf, color, center, r, 2)
    k = r * 0.42
    pygame.draw.line(surf, color, (center[0] - k, center[1] - k), (center[0] + k, center[1] + k), 2)
    pygame.draw.line(surf, color, (center[0] - k, center[1] + k), (center[0] + k, center[1] - k), 2)


def diamond(surf, c, r, color, width=0):
    pygame.draw.polygon(surf, color, [(c[0], c[1] - r), (c[0] + r, c[1]), (c[0], c[1] + r), (c[0] - r, c[1])], width)
