# PyInstaller spec: one small windowed .exe.  Build:  pyinstaller ashfall.spec
import os
block_cipher = None

EXCLUDES = ['tkinter', 'unittest', 'pydoc', 'doctest', 'email', 'http', 'xml', 'xmlrpc', 'sqlite3', 'ssl',
            'asyncio', 'multiprocessing', 'concurrent', 'lib2to3', 'distutils', 'setuptools', 'pip',
            'numpy', 'PIL', 'pygame.tests', 'pygame.examples', 'pygame.docs', 'pygame._sdl2.video',
            'pygame.midi', 'pygame.camera', 'pygame.sndarray', 'pygame.surfarray']
# audio codecs are not used yet: dropping them saves several MB
DROP_BINARIES = ('libopus', 'libogg', 'libvorbis', 'libmpg123', 'libxmp', 'libwavpack', 'libgme', 'libFLAC',
                 'libmodplug', 'portmidi', 'libportmidi')

a = Analysis(['main.py'], pathex=[], binaries=[],
             datas=[('assets/fonts', 'assets/fonts'), ('assets/data', 'assets/data')],
             hiddenimports=['glcontext'], hookspath=[], runtime_hooks=[], excludes=EXCLUDES,
             cipher=block_cipher, noarchive=False)
a.binaries = [b for b in a.binaries if not any(os.path.basename(b[0]).startswith(d) for d in DROP_BINARIES)]
a.datas = [d for d in a.datas if not d[0].startswith(('pygame/docs', 'pygame/examples', 'pygame/tests', 'pygame/freesansbold'))]
pyz = PYZ(a.pure, a.zipped_data, cipher=block_cipher)
exe = EXE(pyz, a.scripts, a.binaries, a.zipfiles, a.datas, [], name='Ashfall',
          debug=False, bootloader_ignore_signals=False, strip=False, upx=True,
          upx_exclude=['vcruntime140.dll', 'python3*.dll', 'SDL2.dll'],
          runtime_tmpdir=None, console=False, icon=None)
