import math
import random
from datetime import datetime
import pygame
from engine import ui, character as cm
from engine.mesh import Mesh, T, RX, RY, chain, cylinder, disc, box, hexcol
from engine.ui import BONE, BONE_DIM, BONE_FAINT, BLOOD, BLOOD_BRIGHT, GOLD, HOPE
from .base import Screen

STEPS = [('ancestry', 'Ancestry', 'Your blood and body'), ('community', 'Community', 'Where you were raised'),
         ('class', 'Class', 'Your calling'), ('subclass', 'Subclass', 'Your specialty'), ('traits', 'Traits', 'Your strengths'),
         ('look', 'Appearance', 'How the world sees you'), ('bio', 'Biography', 'Name and past')]
ROMAN = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII']
DOMAIN_COL = {'arcana': (185, 138, 224), 'blade': (224, 106, 90), 'bone': (216, 204, 180), 'codex': (122, 160, 224), 'grace': (224, 138, 192),
              'midnight': (138, 138, 200), 'sage': (138, 192, 122), 'splendor': (232, 200, 106), 'valor': (224, 160, 90)}
KIND_COL = {'Ancestry': (138, 122, 90), 'Community': (74, 122, 138), 'Hope Feature': HOPE, 'Class': BLOOD_BRIGHT, 'Subclass': (138, 74, 192)}

STAGE = pygame.Rect(800, 132, 620, 840)


def fmt(n):
    return f'+{n}' if n > 0 else ('−' + str(-n) if n < 0 else '0')


def by_id(arr, i):
    return next((x for x in arr if x['id'] == i), None)


def new_character(data):
    return {'name': '', 'pronouns': 'they/them', 'ancestry': 'human', 'community': None, 'cls': None, 'subclass': None,
            'traits': {t['id']: None for t in data['TRAITS']}, 'skin': cm.SKIN_TONES['default'][1], 'hair': cm.HAIR_COLORS[1],
            'hairStyle': 'Cropped', 'experiences': ['', '']}


def derive(data, c):
    cls = by_id(data['CLASSES'], c['cls'])
    sub = next((s for s in cls['subclasses'] if s['id'] == c['subclass']), None) if cls else None
    armor = data['ARMOR'][cls['armor']] if cls else None
    ev = (cls['evasion'] + armor['evasion']) if cls else 0
    if c['ancestry'] == 'simiah':
        ev += 1
    hp = cls['hp'] if cls else 0
    if c['ancestry'] == 'giant':
        hp += 1
    if sub and sub['id'] == 'war':
        hp += 1
    stress = 6 + (c['ancestry'] == 'human') + bool(sub and sub['id'] == 'vengeance')
    thr = [armor['thresholds'][0] + 1, armor['thresholds'][1] + 1] if armor else None
    if thr and sub and sub['id'] == 'stalwart':
        thr = [x + 1 for x in thr]
    if thr and c['ancestry'] == 'galapa':
        thr = [x + 1 for x in thr]
    score = (armor['score'] if armor else 0) + (1 if cls and 'roundShield' in cls['weapons'] else 0)
    return dict(cls=cls, sub=sub, armor=armor, evasion=ev, hp=hp, stress=stress, thr=thr, score=score)


def is_done(c, step):
    if step == 'ancestry': return bool(c['ancestry'])
    if step == 'community': return bool(c['community'])
    if step == 'class': return bool(c['cls'])
    if step == 'subclass': return bool(c['subclass'])
    if step == 'traits': return all(v is not None for v in c['traits'].values())
    if step == 'look': return True
    if step == 'bio': return bool(c['name'].strip()) and all(e.strip() for e in c['experiences'])
    return False


def pedestal_mesh():
    m = Mesh()
    stone = hexcol('#1c1819')
    m.add(cylinder(0.82, 0.76, 0.16, 12), stone, T(0, -0.08, 0))
    m.add(cylinder(1.0, 0.94, 0.12, 12), dim(stone, 0.8), T(0, -0.22, 0))
    m.add(disc(0.66, 48, 0.635), (2.0, 0.22, 0.1), T(0, 0.003, 0))
    for i in range(12):
        a = i / 12 * math.pi * 2
        m.add(box(0.045, 0.002, 0.08), (2.2, 0.3, 0.12), chain(T(math.cos(a) * 0.72, 0.004, math.sin(a) * 0.72), RY(-a + math.pi / 2)))
    return m


def dim(c, k):
    return tuple(x * k for x in c)


class CreationScreen(Screen):
    background = 'stage'
    vignette = 0.6

    def __init__(self, app):
        super().__init__(app)
        self.d = app.data
        self.c = new_character(self.d)
        self.step = 0
        self.path = 'Strenuous'
        self.yaw, self.yaw_vel = 0.35, 0.0
        self.dragging = False
        self.dist, self.dist_target = 5.0, 5.0
        self.mesh_key = None
        self.mesh_cache = {}
        self.focus = None
        self.app.gfx.set_static_mesh(pedestal_mesh())

    # ---------- lifecycle ----------
    def enter(self, path=None, fresh=True, **p):
        if path:
            self.path = path
        if fresh:
            self.c = new_character(self.d)
            self.step = 0
        self.focus = None
        pygame.key.start_text_input()

    def update(self, dt, t):
        if not self.dragging:
            self.yaw_vel *= 0.94
            self.yaw += self.yaw_vel + (dt * 0.25 if abs(self.yaw_vel) < 0.002 else 0)
        self.dist += (self.dist_target - self.dist) * min(1, dt * 3)
        c = self.c
        key = (c['ancestry'], c['cls'] or 'none', c['skin'], c['hair'], c['hairStyle'])
        if key != self.mesh_key:
            self.mesh_key = key
            if key not in self.mesh_cache:
                if len(self.mesh_cache) > 24:
                    self.mesh_cache.clear()
                self.mesh_cache[key] = cm.build(c['ancestry'], c['cls'] or 'none', c['skin'], c['hair'], c['hairStyle'])
            self.app.gfx.set_character(self.mesh_cache[key])
            h = cm.model_height(c['ancestry'])
            self.target_y = 0.95 * h
            self.dist_target = 2.6 + 2.1 * h
            self.pop = 0.0
        self.pop = min(1.0, getattr(self, 'pop', 1.0) + dt * 3)

    def draw_3d(self, t):
        e = 1 - (1 - self.pop) ** 3
        self.app.gfx.draw_stage(t, STAGE, self.yaw, self.dist, getattr(self, 'target_y', 0.95), 0.92 + 0.08 * e)

    # ---------- input ----------
    def mouse_down(self, pos, button):
        if button == 1 and STAGE.collidepoint(pos) and not any(r.collidepoint(pos) for r, *_ in self.buttons):
            self.dragging = True
            self.last_x = pos[0]
            return
        self.focus = None
        super().mouse_down(pos, button)

    def mouse_up(self, pos, button):
        self.dragging = False

    def mouse_move(self, pos, e):
        if self.dragging:
            dx = pos[0] - self.last_x
            self.last_x = pos[0]
            self.yaw += dx * 0.01
            self.yaw_vel = dx * 0.01

    def wheel(self, dy):
        if STAGE.collidepoint(self.app.mouse):
            self.dist_target = min(9, max(2.2, self.dist_target - dy * 0.3))

    def key(self, e):
        if self.focus is not None:
            if e.key == pygame.K_BACKSPACE:
                self._set_field(self._field()[:-1])
            elif e.key in (pygame.K_RETURN, pygame.K_TAB, pygame.K_KP_ENTER):
                self.focus = (self.focus + 1) if self.focus < 2 else None
            elif e.key == pygame.K_ESCAPE:
                self.focus = None
            return
        if e.key == pygame.K_ESCAPE:
            self.back()
        elif e.key in (pygame.K_RETURN, pygame.K_KP_ENTER):
            self.next()

    def text_input(self, s):
        if self.focus is not None:
            lim = 28 if self.focus == 0 else 32
            self._set_field((self._field() + s)[:lim])

    def _field(self):
        return self.c['name'] if self.focus == 0 else self.c['experiences'][self.focus - 1]

    def _set_field(self, v):
        if self.focus == 0:
            self.c['name'] = v
        else:
            self.c['experiences'][self.focus - 1] = v

    # ---------- actions ----------
    def back(self):
        if self.step > 0:
            self.step -= 1
        else:
            pygame.key.stop_text_input()
            self.app.go('path')

    def next(self):
        if self.step < len(STEPS) - 1:
            if STEPS[self.step + 1][0] == 'subclass' and not self.c['cls']:
                return
            self.step += 1
            return
        if all(is_done(self.c, s[0]) for s in STEPS):
            store = self.app.store
            store.data['saves'].insert(0, {'name': 'The Road to the Vigil', 'path': self.path, 'progress': 0, 'kind': 'Auto Save',
                                           'date': datetime.now().isoformat(timespec='seconds'), 'tint': 'crimson',
                                           'hero': self.c['name'], 'character': dict(self.c)})
            store.data['saves'] = store.data['saves'][:12]
            store.write()
            pygame.key.stop_text_input()
            self.app.go('prologue', character=dict(self.c), path=self.path)

    def randomize(self):
        d, c = self.d, self.c
        a = random.choice(d['ANCESTRIES']); k = random.choice(d['CLASSES'])
        c['ancestry'] = a['id']; c['community'] = random.choice(d['COMMUNITIES'])['id']
        c['cls'] = k['id']; c['subclass'] = random.choice(k['subclasses'])['id']
        vals = [2, 1, 1, 0, 0, -1]; random.shuffle(vals)
        for t, v in zip(d['TRAITS'], vals):
            c['traits'][t['id']] = v
        c['skin'] = random.choice(cm.SKIN_TONES.get(a['id'], cm.SKIN_TONES['default']))
        c['hair'] = random.choice(cm.HAIR_COLORS); c['hairStyle'] = random.choice(cm.HAIR_STYLES)

    def pick(self, field, v):
        c = self.c
        if field == 'ancestry':
            c['ancestry'] = v
            tones = cm.SKIN_TONES.get(v, cm.SKIN_TONES['default'])
            if c['skin'] not in tones:
                c['skin'] = tones[1]
        elif field == 'cls':
            if c['cls'] != v:
                c['subclass'] = None
            c['cls'] = v
        else:
            c[field] = v

    # ---------- drawing ----------
    def draw(self, s, t):
        self.begin_draw()
        ui.title_bar(s, 'Forge your Hero', 20, 70)
        sg = ui.ornament('sigil', 40, 16, '#a39a8d')
        r = ui.blit_text(s, self.path, 'fell_i', 26, BONE_DIM, (1880, 44), 'midright')
        s.blit(sg, (r.left - 48, r.centery - 8))
        self.tip(r.inflate(60, 10), 'Path: ' + self.path, 'Your chosen difficulty. Go back to change it.', '', 'Path')
        self.draw_steps(s)
        self.draw_choice(s, t)
        self.draw_sheet(s)
        # stage hints + nameplate
        ui.blit_text(s, 'DRAG TO TURN · SCROLL TO ZOOM', 'serif', 16, BONE_FAINT, (STAGE.centerx, STAGE.top + 6), 'midtop', 3)
        a = by_id(self.d['ANCESTRIES'], self.c['ancestry'])
        k = by_id(self.d['CLASSES'], self.c['cls'])
        ui.blit_text(s, self.c['name'] or a['name'], 'black', 56, BONE, (STAGE.centerx, STAGE.bottom - 70), 'midbottom', shadow=True)
        ui.blit_text(s, ' '.join(x for x in (a['name'], k['name'] if k else '') if x), 'fell_i', 24, BONE_DIM, (STAGE.centerx, STAGE.bottom - 38), 'midbottom')
        # footer
        fb = pygame.Rect(30, 1000, 130, 56)
        ui.draw_button(s, fb, 'Back', self.btn(fb, self.back))
        rb = pygame.Rect(180, 1000, 240, 56)
        ui.draw_button(s, rb, 'Let Fate Decide', self.btn(rb, self.randomize))
        self.tip(rb, 'Let Fate Decide', 'Roll for a random ancestry, community, class, traits and look. You can change anything afterwards.', '', 'Action')
        last = self.step == len(STEPS) - 1
        done = all(is_done(self.c, x[0]) for x in STEPS)
        nb = pygame.Rect(1890 - (290 if last else 130), 1000, 290 if last else 130, 56)
        ui.draw_button(s, nb, 'Begin your Journey' if last else 'Next', self.btn(nb, self.next, enabled=not last or done), not last or done, last and done)
        if last and not done:
            self.tip(nb, 'Not ready', 'Missing: ' + ', '.join(x[1] for x in STEPS if not is_done(self.c, x[0])))

    def draw_steps(self, s):
        for i, (sid, name, sub) in enumerate(STEPS):
            r = pygame.Rect(30, 140 + i * 86, 250, 76)
            disabled = sid == 'subclass' and not self.c['cls']
            hov = self.btn(r, lambda i=i: setattr(self, 'step', i), enabled=not disabled)
            act = i == self.step
            if act:
                ui.frame(s, r, True, (18, 13, 14, 235), 0)
            diamond_c = (r.left + 34, r.centery)
            pts = [(diamond_c[0], diamond_c[1] - 22), (diamond_c[0] + 22, diamond_c[1]), (diamond_c[0], diamond_c[1] + 22), (diamond_c[0] - 22, diamond_c[1])]
            if act:
                pygame.draw.polygon(s, BLOOD, pts)
            done = is_done(self.c, sid)
            pygame.draw.polygon(s, BONE if act else (BLOOD_BRIGHT if done else (90, 84, 78)), pts, 1)
            col = BONE if act or hov else (BONE_FAINT if disabled else BONE_DIM)
            ui.blit_text(s, ROMAN[i], 'serif_b', 16, col, diamond_c, 'center')
            ui.blit_text(s, name, 'fell', 26, col, (r.left + 70, r.top + 10))
            ui.blit_text(s, sub, 'serif_i', 17, BONE_FAINT, (r.left + 70, r.top + 44))
            if done:
                ui.diamond(s, (r.right - 18, r.centery), 6, BLOOD_BRIGHT)

    def tile_grid(self, s, items, x, y, cols, w, h, selected, on, tipf=None, sub=None):
        gap = 8
        cw = (w - gap * (cols - 1)) // cols
        for i, it in enumerate(items):
            r = pygame.Rect(x + (i % cols) * (cw + gap), y + (i // cols) * (h + gap), cw, h)
            hov = self.btn(r, lambda it=it: on(it))
            sel = it['id'] == selected if isinstance(it, dict) else it == selected
            ui.alpha_rect(s, (110, 22, 20, 150) if sel else (0, 0, 0, 100), r)
            ui.alpha_rect(s, (*BLOOD_BRIGHT, 255) if sel else ((236, 228, 214, 140) if hov else (236, 228, 214, 36)), r, 1)
            name = it['name'] if isinstance(it, dict) else it
            col = BONE if sel or hov else BONE_DIM
            if sub:
                ui.blit_text(s, name, 'fell', 22, col, (r.centerx, r.centery - 9), 'center')
                ui.blit_text(s, sub(it), 'serif_i', 15, BONE_FAINT, (r.centerx, r.centery + 15), 'center')
            else:
                ui.blit_text(s, name, 'fell', 22, col, r.center, 'center')
            if tipf:
                self.tip(r, *tipf(it))
        rows = (len(items) + cols - 1) // cols
        return y + rows * (h + gap)

    def features(self, s, feats, x, y, w, kind, col=BLOOD):
        for n, body in feats:
            lines = ui.wrap(f'{n}. {body}', 'serif', 21, w - 28)
            h = len(lines) * 26 + 14
            r = pygame.Rect(x, y, w, h)
            ui.alpha_rect(s, (0, 0, 0, 90), r)
            pygame.draw.rect(s, col, (x, y, 3, h))
            yy = y + 7
            for j, line in enumerate(lines):
                if j == 0 and line.startswith(n + '.'):
                    rr = ui.blit_text(s, n + '.', 'fell', 21, BONE, (x + 14, yy))
                    ui.blit_text(s, line[len(n) + 1:], 'serif', 21, (216, 208, 195), (rr.right, yy))
                else:
                    ui.blit_text(s, line, 'serif', 21, (216, 208, 195), (x + 14, yy))
                yy += 26
            self.tip(r, n, body, '', kind)
            y += h + 8
        return y

    def draw_choice(self, s, t):
        P = pygame.Rect(300, 132, 480, 840)
        ui.frame(s, P, True, (14, 10, 11, 225), 30)
        x, w = P.left + 24, P.width - 48
        sid, name, _ = STEPS[self.step]
        dc = (x + 22, P.top + 50)
        pts = [(dc[0], dc[1] - 20), (dc[0] + 20, dc[1]), (dc[0], dc[1] + 20), (dc[0] - 20, dc[1])]
        pygame.draw.polygon(s, BONE_DIM, pts, 1)
        ui.blit_text(s, ROMAN[self.step], 'serif_b', 15, BONE_DIM, dc, 'center')
        ui.blit_text(s, name, 'black', 46, BONE, (x + 56, dc[1]), 'midleft')
        y = P.top + 96
        d, c = self.d, self.c
        if sid == 'ancestry':
            y = self.tile_grid(s, d['ANCESTRIES'], x, y, 3, w, 46, c['ancestry'], lambda it: self.pick('ancestry', it['id']),
                               lambda it: (it['name'], it['desc'], ' · '.join(f[0] for f in it['features']), 'Ancestry'))
            a = by_id(d['ANCESTRIES'], c['ancestry'])
            y = self.detail(s, a['name'], a['desc'], x, y + 8, w)
            self.features(s, a['features'], x, y, w, 'Ancestry Feature')
        elif sid == 'community':
            y = self.tile_grid(s, d['COMMUNITIES'], x, y, 3, w, 46, c['community'], lambda it: self.pick('community', it['id']),
                               lambda it: (it['name'], it['desc'], it['feature'][0], 'Community'))
            m = by_id(d['COMMUNITIES'], c['community'])
            if m:
                y = self.detail(s, m['name'], m['desc'], x, y + 8, w)
                self.features(s, [m['feature']], x, y, w, 'Community Feature')
            else:
                ui.blit_para(s, 'Choose the people who raised you. Your community grants one feature and colors how others see you.', 'serif_i', 22, BONE_DIM, (x, y + 16), w)
        elif sid == 'class':
            y = self.tile_grid(s, d['CLASSES'], x, y, 3, w, 58, c['cls'], lambda it: self.pick('cls', it['id']),
                               lambda it: (it['name'], it['desc'], f"HP {it['hp']} · Evasion {it['evasion']}", 'Class'),
                               sub=lambda it: ' & '.join(d['DOMAINS'][x_]['name'] for x_ in it['domains']))
            k = by_id(d['CLASSES'], c['cls'])
            if k:
                y = self.detail(s, k['name'], k['desc'], x, y + 8, w)
                xx = x
                for label, val, g in (('Hit Points', k['hp'], 'hp'), ('Evasion', k['evasion'], 'evasion')):
                    rr = ui.blit_text(s, label, 'serif', 20, BONE_DIM, (xx, y + 4))
                    r2 = ui.blit_text(s, str(val), 'serif_b', 24, BONE, (rr.right + 6, y))
                    self.tip(rr.union(r2), *d['GLOSSARY'][g])
                    xx = r2.right + 20
                for dm in k['domains']:
                    xx = self.domain_chip(s, dm, xx, y) + 8
                y += 40
                y = self.features(s, [k['hope']], x, y, w, 'Hope Feature · 3 Hope', HOPE)
                self.features(s, k['features'], x, y, w, 'Class Feature')
            else:
                ui.blit_para(s, 'Your class decides your domains of power, your health and how you fight.', 'serif_i', 22, BONE_DIM, (x, y + 16), w)
        elif sid == 'subclass':
            k = by_id(d['CLASSES'], c['cls'])
            for sc in k['subclasses']:
                lines_h = sum(len(ui.wrap(f'{n}. {b}', 'serif', 21, w - 60)) * 26 + 22 for n, b in sc['features'])
                h = 120 + lines_h
                r = pygame.Rect(x, y, w, h)
                hov = self.btn(r, lambda sc=sc: self.pick('subclass', sc['id']))
                sel = sc['id'] == c['subclass']
                ui.alpha_rect(s, (90, 18, 16, 120) if sel else (0, 0, 0, 100), r)
                ui.alpha_rect(s, (*BLOOD_BRIGHT, 255) if sel else ((236, 228, 214, 140) if hov else (236, 228, 214, 36)), r, 1)
                ui.blit_text(s, sc['name'], 'fell', 32, BONE, (x + 16, y + 10))
                ui.blit_text(s, sc['desc'], 'serif_i', 21, BONE_DIM, (x + 16, y + 50))
                sp = f"Spellcast: {sc['spell']}" if sc['spell'] else 'No spellcasting trait'
                rr = ui.blit_text(s, sp, 'serif', 20, GOLD, (x + 16, y + 80))
                self.tip(rr, *d['GLOSSARY']['spellcast'])
                self.features(s, sc['features'], x + 16, y + 110, w - 32, 'Foundation Feature')
                y += h + 14
        elif sid == 'traits':
            ui.blit_para(s, 'Assign +2, +1, +1, +0, +0, −1 across your six traits. Every roll adds the trait to your Duality Dice.', 'serif_i', 21, BONE_DIM, (x, y), w)
            y += 62
            left = [2, 1, 1, 0, 0, -1]
            for v in c['traits'].values():
                if v is not None:
                    left.remove(v)
            rr = ui.blit_text(s, 'Remaining:', 'serif', 21, BONE_DIM, (x, y))
            xx = rr.right + 10
            for v in left:
                b = ui.text(fmt(v), 'serif_b', 20, GOLD)
                br = pygame.Rect(xx, y, b.get_width() + 16, 28)
                ui.alpha_rect(s, (*GOLD, 255), br, 1); s.blit(b, b.get_rect(center=br.center)); xx = br.right + 6
            if not left:
                ui.blit_text(s, 'all assigned', 'serif_i', 21, BONE_DIM, (xx, y))
            y += 44
            for tr in d['TRAITS']:
                r = pygame.Rect(x, y, w, 70)
                ui.alpha_rect(s, (0, 0, 0, 90), r)
                self.tip(r, tr['name'], tr['desc'], tr['verbs'], 'Trait')
                ui.blit_text(s, tr['name'], 'fell', 26, BONE, (x + 12, y + 8))
                ui.blit_text(s, tr['verbs'], 'serif_i', 16, BONE_FAINT, (x + 12, y + 42))
                for j, v in enumerate((2, 1, 0, -1)):
                    br = pygame.Rect(r.right - 4 * 54 - 6 + j * 54, y + 15, 48, 40)
                    on = c['traits'][tr['id']] == v
                    avail = on or v in left
                    hov = self.btn(br, lambda tid=tr['id'], v=v: self.set_trait(tid, v), enabled=avail)
                    if on:
                        pygame.draw.rect(s, BLOOD, br)
                    ui.alpha_rect(s, (*BLOOD_BRIGHT, 255) if on else ((236, 228, 214, 200) if hov else (236, 228, 214, 70 if avail else 25)), br, 1)
                    ui.blit_text(s, fmt(v), 'serif_b', 20, BONE if on or hov else (BONE_DIM if avail else (70, 64, 60)), br.center, 'center')
                y += 78
            k = by_id(d['CLASSES'], c['cls'])
            y += 8
            if k:
                b1 = pygame.Rect(x, y, 280, 46)
                ui.draw_button(s, b1, f"Use {k['name']} suggestion", self.btn(b1, self.suggest), size=20)
            b2 = pygame.Rect(x + (296 if k else 0), y, 110, 46)
            ui.draw_button(s, b2, 'Clear', self.btn(b2, lambda: c['traits'].update({t_['id']: None for t_ in d['TRAITS']})), size=20)
        elif sid == 'look':
            tones = cm.SKIN_TONES.get(c['ancestry'], cm.SKIN_TONES['default'])
            coat = {'firbolg': 'Fur', 'katari': 'Fur', 'simiah': 'Fur', 'clank': 'Plating', 'drakona': 'Scales', 'fungril': 'Flesh'}.get(c['ancestry'], 'Skin')
            y = self.swatches(s, f'{coat} tone', tones, 'skin', x, y)
            y = self.swatches(s, 'Cap color' if c['ancestry'] == 'fungril' else 'Hair color', cm.HAIR_COLORS, 'hair', x, y)
            ui.blit_text(s, 'Hair style', 'fell', 23, BONE_DIM, (x, y)); y += 36
            y = self.tile_grid(s, cm.HAIR_STYLES, x, y, 3, w, 44, c['hairStyle'], lambda it: self.pick('hairStyle', it))
            ui.blit_para(s, 'Placeholder model. Faces, body types, tattoos and scars come with the real character models.', 'serif_i', 19, BONE_FAINT, (x, y + 16), w)
        elif sid == 'bio':
            y = self.field(s, 0, 'Name', c['name'], 'What do they call you?', x, y, w)
            ui.blit_text(s, 'Pronouns', 'serif', 18, BONE_FAINT, (x, y)); y += 24
            pr = pygame.Rect(x, y, w, 44)
            opts = ['they/them', 'she/her', 'he/him', 'it/its']
            hov = self.btn(pr, lambda: c.update(pronouns=opts[(opts.index(c['pronouns']) + 1) % 4]))
            ui.alpha_rect(s, (0, 0, 0, 120), pr)
            ui.hline(s, pr.left, pr.right, pr.bottom - 1, (236, 228, 214, 140))
            ui.blit_text(s, c['pronouns'], 'fell', 24, BONE, (pr.left + 8, pr.centery), 'midleft')
            ui.arrow(s, (pr.right - 26, pr.centery), 1, BONE if hov else BONE_DIM, 12)
            y += 62
            rr = ui.blit_text(s, 'Experiences', 'fell', 25, BONE_DIM, (x, y))
            ui.blit_text(s, '(+2 each)', 'serif', 19, BONE_FAINT, (rr.right + 8, y + 4))
            self.tip(rr, *d['GLOSSARY']['experience'])
            y += 40
            for i in range(2):
                y = self.field(s, i + 1, f'Experience {i + 1}', c['experiences'][i], 'e.g. ' + d['EXPERIENCE_IDEAS'][i * 3], x, y, w)
            xx, yy = x, y
            for idea in d['EXPERIENCE_IDEAS']:
                img = ui.text(idea, 'serif_i', 17, BONE_DIM)
                br = pygame.Rect(xx, yy, img.get_width() + 18, 30)
                if br.right > x + w:
                    xx, yy = x, yy + 38
                    br = pygame.Rect(xx, yy, img.get_width() + 18, 30)
                hov = self.btn(br, lambda idea=idea: self.use_idea(idea))
                ui.alpha_rect(s, (236, 228, 214, 200 if hov else 50), br, 1)
                s.blit(ui.text(idea, 'serif_i', 17, BONE if hov else BONE_DIM), (br.left + 9, br.top + 4))
                xx = br.right + 8

    def detail(self, s, title, desc, x, y, w):
        ui.hline(s, x, x + w, y, (236, 228, 214, 60))
        ui.blit_text(s, title, 'fell', 34, BONE, (x, y + 10))
        return ui.blit_para(s, desc, 'serif_i', 21, BONE_DIM, (x, y + 54), w, 26) + 10

    def domain_chip(self, s, dm, x, y):
        info = self.d['DOMAINS'][dm]
        img = ui.text(info['name'], 'fell', 20, DOMAIN_COL[dm])
        r = pygame.Rect(x, y, img.get_width() + 24, 32)
        pygame.draw.rect(s, dim(DOMAIN_COL[dm], 0.55), r, 1)
        s.blit(img, img.get_rect(center=r.center))
        self.tip(r, info['name'] + ' Domain', info['desc'], 'Domain cards come with leveling', 'Domain')
        return r.right

    def swatches(self, s, label, cols, field, x, y):
        ui.blit_text(s, label, 'fell', 23, BONE_DIM, (x, y)); y += 38
        for i, col in enumerate(cols):
            cx, cy = x + 24 + i * 52, y + 22
            r = pygame.Rect(cx - 22, cy - 22, 44, 44)
            self.btn(r, lambda col=col: self.pick(field, col))
            pts = [(cx, cy - 20), (cx + 20, cy), (cx, cy + 20), (cx - 20, cy)]
            pygame.draw.polygon(s, hexcol_i(col), pts)
            pygame.draw.polygon(s, BONE if self.c[field] == col else (80, 74, 70), pts, 2 if self.c[field] == col else 1)
        return y + 64

    def field(self, s, idx, label, val, ph, x, y, w):
        ui.blit_text(s, label, 'serif', 18, BONE_FAINT, (x, y))
        r = pygame.Rect(x, y + 24, w, 44)
        self.btn(r, lambda: setattr(self, 'focus', idx))
        ui.alpha_rect(s, (0, 0, 0, 120), r)
        focused = self.focus == idx
        ui.hline(s, r.left, r.right, r.bottom - 1, (*BLOOD_BRIGHT, 255) if focused else (236, 228, 214, 140))
        if val:
            tr = ui.blit_text(s, val, 'fell', 24, BONE, (r.left + 8, r.centery), 'midleft')
        else:
            tr = ui.blit_text(s, ph, 'fell_i', 22, BONE_FAINT, (r.left + 8, r.centery), 'midleft')
            tr.width = 0
        if focused and (pygame.time.get_ticks() // 500) % 2 == 0:
            pygame.draw.line(s, BONE, (tr.right + 3 if val else r.left + 8, r.top + 9), (tr.right + 3 if val else r.left + 8, r.bottom - 9), 2)
        return y + 82

    @property
    def animated(self):
        return self.focus is not None  # blink the caret

    def use_idea(self, idea):
        ex = self.c['experiences']
        i = next((j for j, e in enumerate(ex) if not e.strip()), 1)
        ex[i] = idea

    def set_trait(self, tid, v):
        self.c['traits'][tid] = None if self.c['traits'][tid] == v else v

    def suggest(self):
        k = by_id(self.d['CLASSES'], self.c['cls'])
        for tr, v in zip(self.d['TRAITS'], k['suggested']):
            self.c['traits'][tr['id']] = v

    # ---------- the sheet ----------
    def draw_sheet(self, s):
        P = pygame.Rect(1440, 132, 450, 840)
        ui.frame(s, P, True, (20, 15, 14, 232), 30)
        d, c = self.d, self.c
        st = derive(d, c)
        a = by_id(d['ANCESTRIES'], c['ancestry'])
        m = by_id(d['COMMUNITIES'], c['community'])
        x, w = P.left + 22, P.width - 44
        cx = P.centerx
        if c['name']:
            ui.blit_text(s, c['name'], 'black', 44, BONE, (cx, P.top + 18), 'midtop')
        else:
            ui.blit_text(s, 'Unnamed', 'black', 44, BONE_FAINT, (cx, P.top + 18), 'midtop')
        line = ' · '.join(x_ for x_ in ['Level 1', a['name'], m['name'] if m else '', st['cls']['name'] if st['cls'] else ''] if x_)
        if st['sub']:
            line += f" ({st['sub']['name']})"
        ui.blit_text(s, line, 'serif', 19, BONE_DIM, (cx, P.top + 72), 'midtop')
        ui.hline(s, x, x + w, P.top + 104, (236, 228, 214, 60))
        # traits as shields
        y = P.top + 118
        sw = (w - 5 * 6) // 6
        for i, tr in enumerate(d['TRAITS']):
            r = pygame.Rect(x + i * (sw + 6), y, sw, 74)
            pts = [r.topleft, r.topright, (r.right, r.top + 52), (r.centerx, r.bottom), (r.left, r.top + 52)]
            pygame.draw.polygon(s, (30, 22, 23), pts)
            pygame.draw.polygon(s, (160, 150, 138), pts, 1)
            v = c['traits'][tr['id']]
            ui.blit_text(s, '·' if v is None else fmt(v), 'serif_b', 28, BONE, (r.centerx, r.top + 22), 'center')
            ui.blit_text(s, tr['name'][:3].upper(), 'serif', 14, BONE_DIM, (r.centerx, r.top + 48), 'center', 1)
            self.tip(r, tr['name'], tr['desc'], tr['verbs'], 'Trait')
        y += 90
        # defense boxes
        G = d['GLOSSARY']
        for i, (label, val, g) in enumerate((('EVASION', st['evasion'], 'evasion'), ('ARMOR', st['score'], 'armor'))):
            r = pygame.Rect(x + i * 92, y, 84, 82)
            ui.alpha_rect(s, (0, 0, 0, 90), r); ui.alpha_rect(s, (236, 228, 214, 60), r, 1)
            ui.blit_text(s, label, 'serif', 14, BONE_DIM, (r.centerx, r.top + 8), 'midtop', 1)
            ui.blit_text(s, str(val) if st['cls'] else '—', 'serif_b', 36, BONE, (r.centerx, r.top + 30), 'midtop')
            self.tip(r, *G[g], kind='Defense')
        r = pygame.Rect(x + 184, y, w - 184, 82)
        ui.alpha_rect(s, (0, 0, 0, 90), r); ui.alpha_rect(s, (236, 228, 214, 60), r, 1)
        ui.blit_text(s, 'DAMAGE THRESHOLDS', 'serif', 14, BONE_DIM, (r.centerx, r.top + 8), 'midtop', 1)
        xx = r.left + 10
        for part in ('Minor', 0, 'Major', 1, 'Severe'):
            if isinstance(part, str):
                rr = ui.blit_text(s, part, 'serif', 16, BONE_DIM, (xx, r.top + 50), 'midleft'); xx = rr.right + 6
            else:
                br = pygame.Rect(xx, r.top + 34, 36, 32)
                ui.alpha_rect(s, (236, 228, 214, 140), br, 1)
                ui.blit_text(s, str(st['thr'][part]) if st['thr'] else '·', 'serif_b', 22, BONE, br.center, 'center')
                xx = br.right + 6
        self.tip(r, *G['thresholds'], kind='Defense')
        y += 96
        # tracks
        for label, n, kind, filled, g in (('HIT POINTS', st['hp'], 'box', 0, 'hp'), ('STRESS', st['stress'], 'circle', 0, 'stress'),
                                          ('HOPE', 6, 'diamond', 2, 'hope'), ('PROFICIENCY', 6, 'dot', 1, 'proficiency')):
            r = pygame.Rect(x, y, w, 26)
            ui.blit_text(s, label, 'serif', 14, BONE_DIM, (x, y + 13), 'midleft', 1)
            for k in range(n):
                cx_ = x + w - (n - k) * 24 + 10
                cy_ = y + 13
                if kind == 'box':
                    pygame.draw.rect(s, (192, 72, 58), (cx_ - 9, cy_ - 9, 18, 18), 1)
                elif kind == 'circle':
                    pygame.draw.circle(s, BONE_DIM, (cx_, cy_), 9, 1)
                elif kind == 'diamond':
                    pts = [(cx_, cy_ - 10), (cx_ + 10, cy_), (cx_, cy_ + 10), (cx_ - 10, cy_)]
                    if k < filled:
                        pygame.draw.polygon(s, HOPE, pts)
                    pygame.draw.polygon(s, HOPE, pts, 1)
                else:
                    pygame.draw.circle(s, BONE if k < filled else BONE_DIM, (cx_, cy_), 6, 0 if k < filled else 1)
            if kind == 'box' and not st['cls']:
                ui.blit_text(s, '—', 'serif', 18, BONE_FAINT, (x + w, y + 13), 'midright')
            self.tip(r, *G[g], kind='Resource')
            y += 30
        y += 6

        def section(title, gkey=None):
            nonlocal y
            ui.hline(s, x, x + w, y, (236, 228, 214, 60))
            rr = ui.blit_text(s, title, 'fell', 22, BONE_DIM, (x, y + 6))
            if gkey:
                self.tip(rr, *G[gkey])
            y += 38
        section('Equipment')
        if st['cls']:
            for i, wid in enumerate(st['cls']['weapons']):
                wp = d['WEAPONS'][wid]
                r = pygame.Rect(x, y, w, 26)
                ui.blit_text(s, wp['name'], 'fell', 20, BONE, (x, y))
                ui.blit_text(s, f"{wp['trait']} · {wp['range']} · {wp['damage']}", 'serif', 17, BONE_DIM, (x + w, y + 3), 'topright')
                self.tip(r, wp['name'], wp['feature'] or 'No special feature.', f"{wp['trait']} · {wp['range']} · {wp['damage']} · {wp['burden']}", 'Primary Weapon' if i == 0 else 'Secondary Weapon')
                y += 28
            ar = st['armor']
            r = pygame.Rect(x, y, w, 26)
            ui.blit_text(s, ar['name'], 'fell', 20, BONE, (x, y))
            ui.blit_text(s, f"Score {ar['score']}", 'serif', 17, BONE_DIM, (x + w, y + 3), 'topright')
            self.tip(r, ar['name'], ar['feature'] or 'No special feature.', f"Thresholds {ar['thresholds'][0]}/{ar['thresholds'][1]} · Score {ar['score']}", 'Armor')
            y += 34
        else:
            ui.blit_text(s, 'Choose a class', 'serif_i', 19, BONE_FAINT, (x, y)); y += 34
        section('Experiences', 'experience')
        for e in c['experiences']:
            if e.strip():
                rr = ui.blit_text(s, e, 'serif', 19, BONE, (x, y))
                ui.blit_text(s, '+2', 'serif_b', 17, GOLD, (rr.right + 8, y + 2))
            else:
                ui.blit_text(s, '—', 'serif', 19, BONE_FAINT, (x, y))
            y += 26
        y += 6
        section('Domains')
        if st['cls']:
            xx = x
            for dm in st['cls']['domains']:
                xx = self.domain_chip(s, dm, xx, y) + 8
        else:
            ui.blit_text(s, '—', 'serif', 19, BONE_FAINT, (x, y))
        y += 44
        section('Features')
        feats = [(n, b, 'Ancestry', a['name']) for n, b in a['features']]
        if m:
            feats.append((m['feature'][0], m['feature'][1], 'Community', m['name']))
        if st['cls']:
            feats.append((st['cls']['hope'][0], st['cls']['hope'][1], 'Hope Feature', '3 Hope'))
            feats += [(n, b, 'Class', st['cls']['name']) for n, b in st['cls']['features']]
        if st['sub']:
            feats += [(n, b, 'Subclass', st['sub']['name']) for n, b in st['sub']['features']]
        xx = x
        for n, b, kind, src in feats:
            img = ui.text(n, 'serif', 17, BONE)
            r = pygame.Rect(xx, y, img.get_width() + 22, 30)
            if r.right > x + w:
                xx, y = x, y + 36
                r = pygame.Rect(xx, y, img.get_width() + 22, 30)
            if r.bottom > P.bottom - 12:
                break
            ui.alpha_rect(s, (0, 0, 0, 110), r)
            ui.alpha_rect(s, (236, 228, 214, 160 if r.collidepoint(self.app.mouse) else 50), r, 1)
            pygame.draw.rect(s, KIND_COL[kind], (r.left, r.top, 3, r.height))
            s.blit(img, (r.left + 12, r.top + 5))
            self.tip(r, n, b, src, kind)
            xx = r.right + 6


def hexcol_i(h):
    return tuple(int(v * 255) for v in hexcol(h))


# ---------------- prologue: duality dice ----------------
class PrologueScreen(Screen):
    dim = 0.5
    vignette = 0.95

    def __init__(self, app):
        super().__init__(app)
        self.rolling = 0.0
        self.result = None
        self.trait = 'agility'
        self.diff = 12

    @property
    def animated(self):
        return self.rolling > 0

    def enter(self, character=None, path=None, **p):
        self.app.push_target = 1.0
        self.c = character
        self.result = None
        self.dice = ('?', '?')

    def roll(self):
        self.rolling = 0.8
        self.result = None

    def update(self, dt, t):
        if self.rolling > 0:
            self.rolling -= dt
            self.dice = (random.randint(1, 12), random.randint(1, 12))
            if self.rolling <= 0:
                h, f = random.randint(1, 12), random.randint(1, 12)
                self.dice = (h, f)
                mod = self.c['traits'].get(self.trait) or 0
                self.result = (h, f, mod, h + f + mod)
                self.app.dirty = True

    def draw(self, s, t):
        self.begin_draw()
        d = self.app.data
        ui.title_bar(s, 'Prologue')
        P = pygame.Rect(460, 170, 1000, 780)
        ui.frame(s, P, True, (14, 10, 11, 230), 34)
        a = by_id(d['ANCESTRIES'], self.c['ancestry'])
        k = by_id(d['CLASSES'], self.c['cls'])
        intro = f"{self.c['name']}, {a['name'].lower()} {k['name'].lower() if k else 'wanderer'}, stands at the foot of the Last Vigil as the blood moon rises."
        y = P.top + 40
        for line in ui.wrap(intro, 'fell_i', 32, 880):
            ui.blit_text(s, line, 'fell_i', 32, BONE, (960, y), 'midtop'); y += 42
        ui.blit_text(s, 'The campaign begins here once the story plan arrives. Until then, test your fate.', 'serif_i', 22, BONE_DIM, (960, y + 10), 'midtop')
        y += 70
        tw = 150
        x0 = 960 - (6 * tw + 5 * 8) // 2
        for i, tr in enumerate(d['TRAITS']):
            r = pygame.Rect(x0 + i * (tw + 8), y, tw, 40)
            hov = self.btn(r, lambda tid=tr['id']: setattr(self, 'trait', tid))
            on = self.trait == tr['id']
            if on:
                pygame.draw.rect(s, BLOOD, r)
            ui.alpha_rect(s, (*BLOOD_BRIGHT, 255) if on else (236, 228, 214, 150 if hov else 60), r, 1)
            ui.blit_text(s, f"{tr['name']} {fmt(self.c['traits'].get(tr['id']) or 0)}", 'serif', 19, BONE, r.center, 'center')
            self.tip(r, tr['name'], tr['desc'], tr['verbs'], 'Trait')
        y += 80
        for i, (col, txt_col, label, body) in enumerate((((217, 179, 90), (26, 18, 6), 'Hope Die', 'A d12. If it rolls higher than the Fear Die, the roll is made with Hope and you gain a Hope.'),
                                                        ((122, 42, 144), (240, 224, 255), 'Fear Die', 'A d12. If it rolls higher than the Hope Die, the roll is made with Fear and the GM gains a Fear.'))):
            cx, cy = 960 + (i * 2 - 1) * 70, y + 55
            jit = (random.uniform(-4, 4) if self.rolling > 0 else 0)
            pts = [(cx + math.cos(math.pi / 3 * k + math.pi / 6 + jit * 0.03) * 56, cy + math.sin(math.pi / 3 * k + math.pi / 6 + jit * 0.03) * 56) for k in range(6)]
            pygame.draw.polygon(s, col, pts)
            pygame.draw.polygon(s, dim(col, 0.6), pts, 3)
            ui.blit_text(s, str(self.dice[i]), 'serif_b', 44, txt_col, (cx, cy), 'center')
            self.tip(pygame.Rect(cx - 56, cy - 56, 112, 112), label, body, '', 'Duality Dice')
        y += 140
        rr = ui.blit_text(s, 'Difficulty', 'serif', 22, BONE_DIM, (900, y + 18), 'midright')
        for dd, xx in ((-1, 920), (1, 1010)):
            br = pygame.Rect(xx, y, 36, 36)
            ui.draw_button(s, br, '-' if dd < 0 else '+', self.btn(br, lambda dd=dd: setattr(self, 'diff', max(5, min(30, self.diff + dd)))), size=22)
        ui.blit_text(s, str(self.diff), 'serif_b', 26, BONE, (983, y + 18), 'center')
        y += 60
        rb = pygame.Rect(810, y, 300, 56)
        ui.draw_button(s, rb, 'Roll the Duality Dice', self.btn(rb, self.roll))
        self.tip(rb, *d['GLOSSARY']['duality'], kind='Rule')
        y += 80
        if self.result:
            h, f, mod, tot = self.result
            ui.blit_text(s, f"{h} + {f} {'+' if mod >= 0 else '−'} {abs(mod)} = {tot}  vs  {self.diff}", 'serif', 28, BONE, (960, y), 'midtop')
            if h == f:
                ui.blit_text(s, 'Critical Success! You gain a Hope and clear a Stress.', 'fell', 30, GOLD, (960, y + 40), 'midtop')
            else:
                ok = tot >= self.diff
                wh = 'with Hope' if h > f else 'with Fear'
                ui.blit_text(s, f"{'Success' if ok else 'Failure'} {wh}", 'fell', 32, (154, 208, 138) if ok else BLOOD_BRIGHT, (960, y + 40), 'midtop')
        bb = pygame.Rect(810, P.bottom - 80, 300, 52)
        ui.draw_button(s, bb, 'Return to Main Menu', self.btn(bb, lambda: self.app.go('main')), size=21)

    def key(self, e):
        if e.key == pygame.K_ESCAPE:
            self.app.go('main')
        elif e.key in (pygame.K_RETURN, pygame.K_SPACE):
            self.roll()
