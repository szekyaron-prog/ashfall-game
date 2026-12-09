# Ashfall of the Last Vigil (working title)

Dark fantasy turn-based tactical RPG prototype. Python + pygame-ce + moderngl (OpenGL 3.3). Rules: Daggerheart SRD 1.0.

## Play from source
    pip install -r requirements.txt
    python main.py            # --screen=main|load|options|path|create to jump

F11 toggles fullscreen. Frame rate is capped at 60 (Options > Graphics). Settings and saves: %APPDATA%\Ashfall\save.json

## Build the Windows .exe
Double-click build.bat (needs Python 3.12 64-bit), or push to GitHub: .github/workflows/build.yml builds dist/Ashfall.exe.

## Layout
- main.py                 window, loop (60 fps cap + vsync), screen router
- engine/gfx.py           OpenGL: sky/moon shader, parallax layers, GPU particles, 3D stage, UI composite
- engine/art.py           procedural backdrop art + SVG ornaments (no image files shipped)
- engine/mesh.py          tiny mesh toolkit (primitives, transforms)
- engine/character.py     procedural placeholder character from creation choices
- engine/ui.py            fonts, text cache, frames, tooltips
- screens/menus.py        title, main menu, load, options, credits, choose your path
- screens/creation.py     character creation sheet + prologue dice demo
- assets/data/daggerheart.json  ancestries, communities, classes, weapons, armor, glossary
- config.py               game title (placeholder)
