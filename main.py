"""Ashfall of the Last Vigil (working title) - standalone game entry point."""
import os
import sys
import json
import time

os.environ.setdefault('PYGAME_HIDE_SUPPORT_PROMPT', '1')
import pygame

from engine import ui
from engine.gfx import Renderer
from engine import art
from engine import character as charmod

from config import GAME_TITLE
LOGICAL = (1920, 1080)


def resource(*p):
    base = getattr(sys, '_MEIPASS', os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(base, *p)


def user_dir():
    root = os.environ.get('APPDATA') or os.path.join(os.path.expanduser('~'), '.local', 'share')
    d = os.path.join(root, 'Ashfall')
    os.makedirs(d, exist_ok=True)
    return d


class Store:
    def __init__(self):
        self.path = os.path.join(user_dir(), 'save.json')
        try:
            with open(self.path, encoding='utf-8') as f:
                self.data = json.load(f)
        except Exception:
            self.data = {}
        self.data.setdefault('settings', {})
        self.data.setdefault('saves', [])

    def write(self):
        try:
            with open(self.path, 'w', encoding='utf-8') as f:
                json.dump(self.data, f, ensure_ascii=False, indent=1)
        except OSError:
            pass


class App:
    def __init__(self, start='title', shots=None):
        pygame.init()
        pygame.display.set_caption('Ashfall of the Last Vigil')
        pygame.display.gl_set_attribute(pygame.GL_CONTEXT_MAJOR_VERSION, 3)
        pygame.display.gl_set_attribute(pygame.GL_CONTEXT_MINOR_VERSION, 3)
        pygame.display.gl_set_attribute(pygame.GL_CONTEXT_PROFILE_MASK, pygame.GL_CONTEXT_PROFILE_CORE)
        pygame.display.gl_set_attribute(pygame.GL_DEPTH_SIZE, 24)
        pygame.display.gl_set_attribute(pygame.GL_MULTISAMPLEBUFFERS, 1)
        pygame.display.gl_set_attribute(pygame.GL_MULTISAMPLESAMPLES, 4)
        self.store = Store()
        from screens.menus import DEFAULT_SETTINGS
        self.settings = {**DEFAULT_SETTINGS, **self.store.data['settings']}
        flags = pygame.OPENGL | pygame.DOUBLEBUF | pygame.RESIZABLE
        info = pygame.display.Info()
        w = min(1600, int(info.current_w * 0.85)) if info.current_w > 0 else 1600
        size = (w, w * 9 // 16)
        if self.settings.get('fullscreen'):
            flags |= pygame.FULLSCREEN
            size = (0, 0)
        try:
            self.window = pygame.display.set_mode(size, flags, vsync=1)
        except pygame.error:
            pygame.display.gl_set_attribute(pygame.GL_MULTISAMPLEBUFFERS, 0)
            pygame.display.gl_set_attribute(pygame.GL_MULTISAMPLESAMPLES, 0)
            self.window = pygame.display.set_mode(size, flags)
        self.gfx = Renderer(LOGICAL)
        self.gfx.set_window(*self.window.get_size())
        for surf, depth, fog, fk in art.menu_layers():
            self.gfx.upload_layer(surf, depth, fog, fk)
        self.ui = pygame.Surface(LOGICAL, pygame.SRCALPHA)
        self.tip = ui.Tooltip()
        with open(resource('assets', 'data', 'daggerheart.json'), encoding='utf-8') as f:
            self.data = json.load(f)
        self.clock = pygame.time.Clock()
        self.mouse = (0, 0)
        self.par = [0.0, 0.0]
        self.push = 0.0
        self.push_target = 0.0
        self.dirty = True
        self.running = True
        self.fade = 0.0
        self.pending = None
        self.shots = shots or []
        from screens.menus import TitleScreen, MainMenu, LoadScreen, OptionsScreen, CreditsScreen, PathScreen
        from screens.creation import CreationScreen, PrologueScreen
        self.screens = {
            'title': TitleScreen(self), 'main': MainMenu(self), 'load': LoadScreen(self), 'options': OptionsScreen(self),
            'credits': CreditsScreen(self), 'path': PathScreen(self), 'create': CreationScreen(self), 'prologue': PrologueScreen(self),
        }
        self.current = None
        self.go(start, instant=True)
        pygame.key.set_repeat(350, 40)

    # ---------- navigation ----------
    def go(self, name, instant=False, **params):
        if instant:
            self._switch(name, params)
        else:
            self.pending = (name, params)
            self.fade_dir = 1

    def _switch(self, name, params):
        self.current = self.screens[name]
        self.current.enter(**params)
        self.dirty = True

    def apply_settings(self):
        self.store.data['settings'] = self.settings
        self.store.write()

    def quit(self):
        self.running = False

    # ---------- loop ----------
    def run(self):
        t0 = time.perf_counter()
        frame = 0
        while self.running:
            fps_cap = self.settings.get('fps', 60) or 0
            dt = self.clock.tick(fps_cap) / 1000.0
            t = time.perf_counter() - t0
            for e in pygame.event.get():
                self.handle(e)
            # fade between screens
            if self.pending:
                self.fade = min(1.0, self.fade + dt * 5)
                if self.fade >= 1.0:
                    self._switch(*self.pending)
                    self.pending = None
            elif self.fade > 0:
                self.fade = max(0.0, self.fade - dt * 4)
            # parallax eases toward the mouse
            mx = self.mouse[0] / LOGICAL[0] - 0.5
            my = self.mouse[1] / LOGICAL[1] - 0.5
            self.par[0] += (mx - self.par[0]) * min(1, dt * 2)
            self.par[1] += (my - self.par[1]) * min(1, dt * 2)
            self.push += (self.push_target - self.push) * min(1, dt * 2)
            self.current.update(dt, t)

            self.render(t)
            frame += 1
            if self.shots and frame in [s[0] for s in self.shots]:
                self.screenshot(t, [s for s in self.shots if s[0] == frame][0])
        pygame.quit()

    def render(self, t):
        cur = self.current
        g = self.gfx
        g.begin()
        if cur.background == 'stage':
            cur.draw_3d(t)
        else:
            g.draw_menu_bg(t, (self.par[0] * 2, -self.par[1] * 2), dim=cur.dim, push=self.push)
        if self.dirty or cur.animated:
            self.ui.fill((0, 0, 0, 0))
            self.tip.clear()
            self.tip.mouse = self.mouse
            cur.draw(self.ui, t)
            self.tip.draw(self.ui)
            g.upload_ui(self.ui)
            self.dirty = False
        grain = 0.06 if self.settings.get('grain', 1) else 0.0
        g.draw_ui(t, grain, cur.vignette)
        if self.fade > 0:
            g.fade(self.fade)
        pygame.display.flip()

    def screenshot(self, t, shot):
        _, path, action = shot
        data = self.gfx.ctx.screen.read(components=3)
        img = pygame.image.frombytes(data, self.window.get_size(), 'RGB', True)
        pygame.image.save(img, path)
        if action:
            action(self)

    def handle(self, e):
        if e.type == pygame.QUIT:
            self.running = False
        elif e.type in (pygame.VIDEORESIZE, pygame.WINDOWRESIZED, pygame.WINDOWSIZECHANGED):
            self.gfx.set_window(*pygame.display.get_window_size())
            self.dirty = True
        elif e.type == pygame.MOUSEMOTION:
            self.mouse = self.gfx.to_logical(*e.pos)
            self.dirty = True
            self.current.mouse_move(self.mouse, e)
        elif e.type == pygame.MOUSEBUTTONDOWN:
            self.mouse = self.gfx.to_logical(*e.pos)
            self.dirty = True
            if not self.pending:
                self.current.mouse_down(self.mouse, e.button)
        elif e.type == pygame.MOUSEBUTTONUP:
            self.current.mouse_up(self.mouse, e.button)
        elif e.type == pygame.MOUSEWHEEL:
            self.current.wheel(e.y)
            self.dirty = True
        elif e.type == pygame.KEYDOWN:
            self.dirty = True
            if e.key == pygame.K_F11:
                self.settings['fullscreen'] = 0 if self.settings.get('fullscreen') else 1
                pygame.display.toggle_fullscreen()
                self.gfx.set_window(*pygame.display.get_window_size())
                self.apply_settings()
            elif not self.pending:
                self.current.key(e)
        elif e.type == pygame.TEXTINPUT:
            self.dirty = True
            self.current.text_input(e.text)


if __name__ == '__main__':
    start = 'title'
    for a in sys.argv[1:]:
        if a.startswith('--screen='):
            start = a.split('=', 1)[1]
    App(start).run()
