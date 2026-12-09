import math
from datetime import datetime
import pygame
from engine import ui, art
from engine.ui import BONE, BONE_DIM, BONE_FAINT, BLOOD_BRIGHT, GOLD
from .base import Screen
from config import GAME_TITLE

OPTION_TABS = {
    'Game': [
        ('goreLevel', 'Gore and blood visuals', 'cycle', ['Off', 'Restrained', 'Grim', 'Brutal'], 'How much blood and dismemberment combat shows.'),
        ('aiAggro', 'A.I. combat aggressiveness', 'cycle', ['Cautious', 'Measured', 'Stressful', 'Relentless'], 'How boldly enemies press attacks and flank.'),
        ('diceShow', 'Show dice rolls', 'cycle', ['Always', 'Important only', 'Never'], 'Show the Duality Dice roll on screen for every check.'),
        ('autoEnd', 'Auto-end turn', 'cycle', ['Off', 'On'], 'End your turn automatically when no actions are left.'),
        ('envDamage', 'Environment damage intensity', 'bar', 3, 'How strongly fire, falls and hazards hurt.'),
        ('hud', 'HUD visibility', 'cycle', ['Full', 'Minimal', 'Hidden'], 'How much interface stays on screen outside combat.'),
        ('subs', 'Subtitles', 'cycle', ['Off', 'Cutscene only', 'Always'], 'When subtitles appear.'),
    ],
    'Graphics': [
        ('fps', 'Frame rate limit', 'cycle', [30, 60, 120, 0], 'Caps frames per second. 60 keeps fans quiet and laptops cool. 0 means unlimited.'),
        ('fullscreen', 'Fullscreen', 'cycle', ['Off', 'On'], 'Also toggled any time with F11.'),
        ('brightness', 'Brightness', 'bar', 5, 'Overall image brightness.'),
        ('grain', 'Film grain', 'cycle', ['Off', 'On'], 'Subtle film grain overlay.'),
    ],
    'Sound': [
        ('master', 'Master volume', 'bar', 5, 'Overall volume.'),
        ('music', 'Music', 'bar', 5, 'Music volume.'),
        ('sfx', 'Effects', 'bar', 5, 'Combat and world sounds.'),
        ('diceSfx', 'Dice sounds', 'cycle', ['Off', 'On'], 'The clatter of dice on every roll.'),
    ],
    'Controls': [
        ('camSpeed', 'Camera rotation speed', 'bar', 5, 'How fast the camera turns.'),
        ('edgePan', 'Edge panning', 'cycle', ['Off', 'On'], 'Move the camera by touching the screen edge.'),
        ('confirmMove', 'Confirm movement in combat', 'cycle', ['Off', 'On'], 'Click twice to move during combat.'),
    ],
}
DEFAULT_SETTINGS = {'goreLevel': 3, 'aiAggro': 2, 'diceShow': 0, 'autoEnd': 0, 'envDamage': 2, 'hud': 1, 'subs': 1,
                    'fps': 60, 'fullscreen': 0, 'brightness': 3, 'grain': 1, 'master': 4, 'music': 3, 'sfx': 4,
                    'diceSfx': 1, 'camSpeed': 3, 'edgePan': 0, 'confirmMove': 1}

PATHS = [
    ('Wayfarer', 'For the tale, not the toll', 0, 'Adversaries hit softer and the GM spends Fear sparingly. Death moves offer a second chance. Best if you are here for the story.'),
    ('Strenuous', 'You will fall often, but fairly', 1, 'Daggerheart as written. Adversaries use their full stat blocks and the GM spends Fear as the rules intend.'),
    ('Merciless', 'The dice have no mercy', 2, 'Adversaries gain +1 to attack and the GM gains an extra Fear each rest. Death is permanent: one save slot, no reloading.'),
]

SAMPLE_SAVES = [
    {'name': 'The Weeping Spire', 'path': 'Strenuous', 'progress': 44, 'kind': 'Auto Save', 'date': '2026-11-30T21:14:00', 'tint': 'crimson', 'sample': True},
    {'name': 'Ossuary of Hollow Kings', 'path': 'Merciless', 'progress': 81, 'kind': 'Manual Save', 'date': '2026-10-02T02:51:00', 'tint': 'amber', 'sample': True},
    {'name': 'Drowned Chapel of Saint Vire', 'path': 'Wayfarer', 'progress': 17, 'kind': 'Auto Save', 'date': '2026-09-07T15:32:00', 'tint': 'verdant', 'sample': True},
]


class SubScreen(Screen):
    dim = 0.55
    vignette = 0.95

    def enter(self, **p):
        self.app.push_target = 1.0


# ---------------- title ----------------
class TitleScreen(Screen):
    animated = True

    def enter(self, **p):
        self.app.push_target = 0.0

    def draw(self, s, t):
        self.begin_draw()
        cx = s.get_width() // 2
        a, of, b = GAME_TITLE
        r = ui.blit_text(s, a, 'black', 300, (239, 230, 214), (cx, 300), 'midtop', shadow=True)
        of1 = ui.text('of', 'black', 40, BONE)
        of2 = ui.text('the', 'black', 40, BONE)
        rest = ui.text(b, 'black', 118, BONE)
        tw = max(of1.get_width(), of2.get_width()) + 18 + rest.get_width()
        x = cx - tw // 2
        y = r.bottom - 40
        s.blit(of1, (x + (of2.get_width() - of1.get_width()), y + 20))
        s.blit(of2, (x, y + 56))
        s.blit(rest, (x + of2.get_width() + 18, y))
        sg = ui.ornament('sigil', 72, 29, '#a39a8d')
        s.blit(sg, sg.get_rect(midtop=(cx, 830)))
        ui.blit_text(s, 'Prototype Edition', 'fell_i', 32, (207, 198, 182), (cx, 862), 'midtop')
        ui.blit_text(s, 'for those who still roll the dice', 'fell_i', 20, BONE_DIM, (cx, 902), 'midtop')
        a = int(120 + 135 * (0.5 + 0.5 * math.sin(t * 2.6)))
        img = ui.text('PRESS ANY KEY', 'fell', 22, BONE_DIM, 6).copy()
        img.set_alpha(a)
        s.blit(img, img.get_rect(midtop=(cx, 990)))
        badge = pygame.Rect(s.get_width() - 230, 22, 200, 34)
        ui.blit_text(s, 'WORKING TITLE', 'serif', 16, BONE_FAINT, badge.center, 'center', 3)
        ui.alpha_rect(s, (109, 101, 92, 200), badge, 1)
        self.tip(badge, 'Placeholder title', 'The real game title is still to be decided. Tell me the name and I will swap it in everywhere.', '', 'Note')

    def key(self, e):
        if e.key == pygame.K_ESCAPE:
            self.app.quit()
        else:
            self.app.go('main')

    def mouse_down(self, pos, button):
        self.app.go('main')


# ---------------- main menu ----------------
class MainMenu(Screen):
    ITEMS = [('New Game', 'path', 'Begin a new chronicle. Choose your path, then forge your hero.'),
             ('Load Game', 'load', 'Return to a chronicle already begun.'),
             ('Credits', 'credits', 'Those who built this place.'),
             ('Options', 'options', 'Game, graphics, sound and controls.'),
             ('Quit', None, 'Leave the Vigil. Your settings are kept.')]

    def __init__(self, app):
        super().__init__(app)
        self.sel = 0

    def enter(self, **p):
        self.app.push_target = 0.0

    def activate(self, i):
        to = self.ITEMS[i][1]
        if to:
            self.app.go(to)
        else:
            self.app.quit()

    def draw(self, s, t):
        self.begin_draw()
        x0, y0 = 170, 330
        vine = ui.ornament('thorn_vine', 34, 470, 440, '#cfc6b6')
        s.blit(vine, (x0 - 44, y0 - 30))
        for i, (label, _, _) in enumerate(self.ITEMS):
            quit_ = i == len(self.ITEMS) - 1
            h = 80 if not quit_ else 60
            y = y0 + i * 98
            r = pygame.Rect(x0, y, 450, h)
            if self.btn(r, lambda i=i: self.activate(i), i):
                if self.sel != i:
                    self.sel = i
            active = self.sel == i
            if active:
                ui.frame(s, r, True, (20, 14, 15, 238), 34)
                circ = (r.right - 40, r.centery)
                ui.circled_x(s, circ, BONE)
            else:
                ui.hline(s, r.left, r.right, r.bottom, (236, 228, 214, 34))
            col = BONE if active else (BONE_FAINT if quit_ else BONE_DIM)
            ui.blit_text(s, label, 'fell', 26 if quit_ else 34, col, (r.left + 40, r.centery), 'midleft')
        ui.blit_para(s, self.ITEMS[self.sel][2], 'fell_i', 24, BONE_DIM, (x0 + 40, 900), 520, 30)
        a, of, b = GAME_TITLE
        ui.blit_text(s, a, 'black', 66, (236, 228, 214), (1830, 930), 'bottomright', shadow=True)
        ui.blit_text(s, f'{of} {b}', 'black', 27, BONE, (1830, 970), 'bottomright')
        ui.blit_text(s, 'v0.2 prototype · F11 fullscreen', 'serif', 16, BONE_FAINT, (18, 1056), 'bottomleft')

    def key(self, e):
        if e.key in (pygame.K_DOWN, pygame.K_s):
            self.sel = (self.sel + 1) % len(self.ITEMS)
        elif e.key in (pygame.K_UP, pygame.K_w):
            self.sel = (self.sel - 1) % len(self.ITEMS)
        elif e.key in (pygame.K_RETURN, pygame.K_SPACE, pygame.K_KP_ENTER):
            self.activate(self.sel)
        elif e.key == pygame.K_ESCAPE:
            self.app.go('title')


# ---------------- load game ----------------
class LoadScreen(SubScreen):
    def __init__(self, app):
        super().__init__(app)
        self.sel = 0
        self.toast = 0.0
        self.thumbs = {k: art.castle_thumb((240, 140), k) for k in ('crimson', 'amber', 'verdant')}

    def enter(self, **p):
        super().enter()
        self.saves = list(self.app.store.data['saves']) + SAMPLE_SAVES
        self.sel = 0

    @property
    def animated(self):
        return self.toast > 0

    def update(self, dt, t):
        self.toast = max(0.0, self.toast - dt)

    def load(self, i):
        sv = self.saves[i]
        if sv.get('sample'):
            self.toast = 2.0
        else:
            self.app.go('prologue', character=sv['character'], path=sv['path'])

    def draw(self, s, t):
        self.begin_draw()
        ui.title_bar(s, 'Load Game')
        x, y0, w, h = 510, 190, 900, 148
        for i, sv in enumerate(self.saves[:5]):
            r = pygame.Rect(x, y0 + i * (h + 24), w, h)
            if self.btn(r, lambda i=i: self.load(i)):
                self.sel = i
            active = i == self.sel
            ui.alpha_rect(s, (10, 7, 8, 200 if active else 160), r)
            th = self.thumbs[sv.get('tint', 'crimson')]
            s.blit(th, (r.right - th.get_width() - 4, r.top + 4))
            ui.frame(s, r, active, None, 32)
            if not active:
                ui.alpha_rect(s, (0, 0, 0, 70), r)
            col = BONE if active else BONE_DIM
            ui.blit_text(s, sv['name'], 'fell_i', 38, col, (r.left + 30, r.top + 14))
            ui.hline(s, r.left + 30, r.left + 560, r.top + 62, (236, 228, 214, 60), 'right')
            extra = f" · {sv['hero']}" if sv.get('hero') else ''
            ui.blit_text(s, f"{sv['path']} {sv['progress']}%{extra}", 'serif', 22, BONE_DIM, (r.left + 30, r.top + 68))
            d = datetime.fromisoformat(sv['date'])
            meta = [sv['kind'], d.strftime('%b %d, %Y'), d.strftime('%I:%M %p')]
            xx = r.left + 30
            for m in meta:
                rr = ui.blit_text(s, m, 'serif', 22, BONE_DIM, (xx, r.top + 106))
                xx = rr.right + 26
            if sv.get('sample'):
                ui.blit_text(s, 'SAMPLE', 'serif', 14, BONE_FAINT, (r.right - 14, r.bottom - 8), 'bottomright', 3)
        if self.toast > 0:
            tr = pygame.Rect(0, 0, 560, 52); tr.center = (960, 960)
            ui.frame(s, tr, True, (18, 13, 14, 245), 0)
            ui.blit_text(s, 'Sample save: the campaign is not built yet.', 'fell', 23, BONE, tr.center, 'center')
        ui.kbd_hints(s, [('Esc', 'Back'), ('Enter', 'Load')])

    def key(self, e):
        n = min(5, len(self.saves))
        if e.key == pygame.K_DOWN:
            self.sel = (self.sel + 1) % n
        elif e.key == pygame.K_UP:
            self.sel = (self.sel - 1) % n
        elif e.key in (pygame.K_RETURN, pygame.K_KP_ENTER):
            self.load(self.sel)
        elif e.key in (pygame.K_ESCAPE, pygame.K_BACKSPACE):
            self.app.go('main')


# ---------------- options ----------------
class OptionsScreen(SubScreen):
    def __init__(self, app):
        super().__init__(app)
        self.tab = 0
        self.row = 0

    def change(self, d, row=None):
        if row is not None:
            self.row = row
        key, _, typ, vals, _ = OPTION_TABS[list(OPTION_TABS)[self.tab]][self.row]
        st = self.app.settings
        if typ == 'bar':
            st[key] = max(0, min(vals, st[key] + d))
        else:
            idx = vals.index(st[key]) if key == 'fps' else st[key]
            idx = (idx + d) % len(vals)
            st[key] = vals[idx] if key == 'fps' else idx
        if key == 'fullscreen':
            pygame.display.toggle_fullscreen()
            self.app.gfx.set_window(*pygame.display.get_window_size())
        self.app.apply_settings()

    def draw(self, s, t):
        self.begin_draw()
        ui.title_bar(s, 'Options')
        tabs = list(OPTION_TABS)
        tw, gap = 210, 22
        x = 960 - (len(tabs) * tw + (len(tabs) - 1) * gap) // 2
        for i, name in enumerate(tabs):
            r = pygame.Rect(x + i * (tw + gap), 180, tw, 64)
            hov = self.btn(r, lambda i=i: self._tab(i))
            act = i == self.tab
            ui.frame(s, r, act, (20, 14, 15, 238) if act else (10, 7, 8, 150), 22)
            ui.blit_text(s, name, 'fell', 32, BONE if act or hov else BONE_FAINT, r.center, 'center')
        for k, xx in (('Q', x - 50), ('E', x + len(tabs) * (tw + gap) - gap + 18)):
            br = pygame.Rect(xx, 196, 32, 32)
            ui.alpha_rect(s, (163, 154, 141, 200), br, 1)
            ui.blit_text(s, k, 'serif_b', 16, BONE_DIM, br.center, 'center')
        rows = OPTION_TABS[tabs[self.tab]]
        st = self.app.settings
        for i, (key, label, typ, vals, desc) in enumerate(rows):
            r = pygame.Rect(510, 300 + i * 78, 900, 66)
            if self.btn(r, lambda i=i: self.change(1, i)):
                self.row = i
            act = i == self.row
            if act:
                ui.frame(s, r, True, (18, 13, 14, 240), 0)
            else:
                ui.hline(s, r.left, r.right, r.bottom, (236, 228, 214, 26))
            self.tip(r, label, desc, '', 'Option')
            ui.blit_text(s, label, 'serif', 25, BONE if act else BONE_DIM, (r.left + 32, r.centery), 'midleft')
            vc = (r.right - 230, r.centery)
            if typ == 'bar':
                for k in range(vals):
                    br = pygame.Rect(vc[0] - vals * 34 + k * 68, vc[1] - 8, 62, 16)
                    pts = [(br.left + 6, br.top), (br.right - 6, br.top), (br.right, br.centery), (br.right - 6, br.bottom), (br.left + 6, br.bottom), (br.left, br.centery)]
                    if k < st[key]:
                        pygame.draw.polygon(s, (214, 206, 192), pts)
                    pygame.draw.polygon(s, BONE_DIM, pts, 1)
            else:
                v = st[key]
                label_v = ('Unlimited' if v == 0 else f'{v} fps') if key == 'fps' else vals[v]
                ui.blit_text(s, str(label_v), 'serif', 25, BONE if act else BONE_DIM, (vc[0], vc[1] - 2), 'center')
                if act:
                    n = len(vals)
                    cur = vals.index(v) if key == 'fps' else v
                    for k in range(n):
                        pygame.draw.circle(s, BONE if k == cur else BONE_FAINT, (vc[0] - (n - 1) * 5 + k * 10, vc[1] + 20), 2)
            if act:
                for d, ax in ((-1, vc[0] - 190), (1, vc[0] + 190)):
                    ar = pygame.Rect(0, 0, 44, 44); ar.center = (ax, vc[1])
                    self.btn(ar, lambda d=d, i=i: self.change(d, i))
                    ui.arrow(s, ar.center, d, BONE)
        ui.kbd_hints(s, [('Esc', 'Back'), ('← →', 'Change'), ('Q E', 'Tabs')])

    def _tab(self, i):
        self.tab = i
        self.row = 0

    def key(self, e):
        n = len(OPTION_TABS[list(OPTION_TABS)[self.tab]])
        if e.key == pygame.K_DOWN:
            self.row = (self.row + 1) % n
        elif e.key == pygame.K_UP:
            self.row = (self.row - 1) % n
        elif e.key == pygame.K_LEFT:
            self.change(-1)
        elif e.key in (pygame.K_RIGHT, pygame.K_RETURN):
            self.change(1)
        elif e.key == pygame.K_q:
            self._tab((self.tab - 1) % len(OPTION_TABS))
        elif e.key == pygame.K_e:
            self._tab((self.tab + 1) % len(OPTION_TABS))
        elif e.key in (pygame.K_ESCAPE, pygame.K_BACKSPACE):
            self.app.go('main')


# ---------------- credits ----------------
class CreditsScreen(SubScreen):
    animated = True
    LINES = [('h', 'Created by'), ('p', 'Áron'), ('h', 'Rules'), ('p', 'Built on the Daggerheart System Reference Document 1.0'),
             ('i', 'Daggerheart is a trademark of Critical Role, LLC. Used under the Darrington Press Community Gaming License.'),
             ('h', 'Engine'), ('p', 'Python · pygame-ce · moderngl'), ('h', 'Typefaces'), ('p', 'Grenze Gotisch · IM Fell English · Cormorant Garamond'),
             ('i', 'SIL Open Font License'), ('h', 'Interface inspiration'), ('p', 'Dark fantasy menu concepts by Rodrigo Bellão'),
             ('h', 'Prototype code & placeholder art'), ('p', 'Claude'), ('s', ''), ('i', 'The dark remembers every roll.')]

    def enter(self, **p):
        super().enter()
        self.t0 = None

    def draw(self, s, t):
        self.begin_draw()
        if self.t0 is None:
            self.t0 = t
        ui.title_bar(s, 'Credits')
        clip = pygame.Rect(0, 180, 1920, 800)
        layer = pygame.Surface(clip.size, pygame.SRCALPHA)
        y = 800 - (t - self.t0) * 45
        total = 0
        for kind, txt in self.LINES:
            if kind == 'h':
                y += 40
                ui.blit_text(layer, txt, 'black', 40, BONE, (960, y), 'midtop'); y += 52
            elif kind == 'p':
                ui.blit_text(layer, txt, 'serif', 27, BONE_DIM, (960, y), 'midtop'); y += 36
            elif kind == 'i':
                ui.blit_text(layer, txt, 'serif_i', 23, BONE_FAINT, (960, y), 'midtop'); y += 32
            else:
                sg = ui.ornament('sigil', 72, 29, '#a39a8d'); layer.blit(sg, sg.get_rect(midtop=(960, y + 40))); y += 90
        if y < -50:
            self.t0 = t
        # soft fade at top and bottom
        for i in range(90):
            a = int(255 * (1 - i / 90))
            layer.fill((255, 255, 255, 255 - a), (0, i, 1920, 1), special_flags=pygame.BLEND_RGBA_MULT)
            layer.fill((255, 255, 255, 255 - a), (0, 799 - i, 1920, 1), special_flags=pygame.BLEND_RGBA_MULT)
        s.blit(layer, clip)
        ui.kbd_hints(s, [('Esc', 'Back')])

    def key(self, e):
        if e.key in (pygame.K_ESCAPE, pygame.K_BACKSPACE, pygame.K_RETURN):
            self.app.go('main')


# ---------------- choose your path ----------------
class PathScreen(SubScreen):
    def __init__(self, app):
        super().__init__(app)
        self.sel = 1
        self.skulls = {}

    def _skull(self, v, size):
        k = (v, size)
        if k not in self.skulls:
            self.skulls[k] = ui.art.svg_surface(art.skull(v), (size, int(size * 250 / 224)))
        return self.skulls[k]

    def choose(self, i):
        self.app.go('create', path=PATHS[i][0], fresh=True)

    def draw(self, s, t):
        self.begin_draw()
        ui.title_bar(s, 'Choose your Path')
        cw, ch, gap = 390, 660, 60
        x0 = 960 - (3 * cw + 2 * gap) // 2
        for i, (name, line, v, detail) in enumerate(PATHS):
            r = pygame.Rect(x0 + i * (cw + gap), 190, cw, ch)
            if self.btn(r, lambda i=i: self.choose(i)):
                self.sel = i
            act = i == self.sel
            if act:
                r = r.move(0, -8)
            self.tip(r, name, detail, 'Difficulty', 'Path')
            card = pygame.Surface(r.size, pygame.SRCALPHA)
            cr = card.get_rect()
            # arch shape: rounded top
            body = pygame.Rect(0, cw // 2, cw, ch - cw // 2)
            pygame.draw.rect(card, (12, 8, 8, 250), body)
            pygame.draw.circle(card, (12, 8, 8, 250), (cw // 2, cw // 2), cw // 2, draw_top_left=True, draw_top_right=True)
            # inner glow
            glow = pygame.Surface(r.size, pygame.SRCALPHA)
            for k in range(14, 0, -1):
                pygame.draw.circle(glow, (40 + k * 2, 14, 14, 16), (cw // 2, int(ch * 0.33)), k * 14)
            card.blit(glow, (0, 0))
            edge = BONE if act else BONE_FAINT
            pygame.draw.arc(card, edge, pygame.Rect(0, 0, cw, cw), 0, math.pi, 2)
            pygame.draw.line(card, edge, (0, cw // 2), (0, ch - 1), 2)
            pygame.draw.line(card, edge, (cw - 2, cw // 2), (cw - 2, ch - 1), 2)
            pygame.draw.line(card, edge, (0, ch - 2), (cw, ch - 2), 2)
            pygame.draw.arc(card, (*edge[:3], 90), pygame.Rect(14, 14, cw - 28, cw - 28), 0, math.pi, 1)
            pygame.draw.line(card, (*edge[:3], 90), (14, cw // 2), (14, ch - 14), 1)
            pygame.draw.line(card, (*edge[:3], 90), (cw - 15, cw // 2), (cw - 15, ch - 14), 1)
            pygame.draw.line(card, (*edge[:3], 90), (14, ch - 15), (cw - 14, ch - 15), 1)
            sk = self._skull(v, 300 if act else 290)
            card.blit(sk, sk.get_rect(midtop=(cw // 2, 70)))
            ui.blit_text(card, name, 'fell_i', 52, BONE, (cw // 2, ch - 190), 'midtop')
            ui.blit_text(card, line, 'serif', 23, BONE_DIM, (cw // 2, ch - 126), 'midtop')
            if not act:
                card.fill((150, 140, 140, 255), special_flags=pygame.BLEND_RGBA_MULT)
            s.blit(card, r)
        ui.kbd_hints(s, [('Esc', 'Back'), ('← →', 'Choose'), ('Enter', 'Confirm')])

    def key(self, e):
        if e.key == pygame.K_RIGHT:
            self.sel = (self.sel + 1) % 3
        elif e.key == pygame.K_LEFT:
            self.sel = (self.sel - 1) % 3
        elif e.key in (pygame.K_RETURN, pygame.K_KP_ENTER):
            self.choose(self.sel)
        elif e.key in (pygame.K_ESCAPE, pygame.K_BACKSPACE):
            self.app.go('main')
