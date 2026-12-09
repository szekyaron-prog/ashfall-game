import pygame
from engine import ui


class Screen:
    background = 'menu'   # 'menu' or 'stage'
    dim = 1.0             # backdrop brightness
    vignette = 0.85
    animated = False      # redraw UI every frame?

    def __init__(self, app):
        self.app = app
        self.buttons = []
        self.hover_id = None

    # registry of clickable regions, rebuilt each draw
    def btn(self, rect, on_click, bid=None, enabled=True):
        r = pygame.Rect(rect)
        self.buttons.append((r, on_click, bid, enabled))
        return r.collidepoint(self.app.mouse) and enabled

    def tip(self, rect, title, body, meta='', kind=''):
        self.app.tip.add(rect, title, body, meta, kind)

    def enter(self, **params):
        pass

    def update(self, dt, t):
        pass

    def draw(self, surf, t):
        pass

    def draw_3d(self, t):
        pass

    def mouse_move(self, pos, e):
        pass

    def mouse_down(self, pos, button):
        if button != 1:
            return
        for r, fn, bid, en in reversed(self.buttons):
            if en and r.collidepoint(pos):
                fn()
                return

    def mouse_up(self, pos, button):
        pass

    def wheel(self, dy):
        pass

    def key(self, e):
        pass

    def text_input(self, s):
        pass

    def begin_draw(self):
        self.buttons = []
