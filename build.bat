@echo off
REM Builds dist\Ashfall.exe. Needs Python 3.12 (64-bit) from python.org on PATH.
cd /d %~dp0
py -3.12 -m venv .venv || python -m venv .venv
call .venv\Scripts\activate.bat
python -m pip install --upgrade pip
pip install -r requirements.txt pyinstaller==6.22.3
pyinstaller --noconfirm --clean ashfall.spec
echo.
echo Done: dist\Ashfall.exe
pause
