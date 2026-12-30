@echo off
setlocal
cd /d "%~dp0"
set "ENV=%LOCALAPPDATA%\LyricCanvas\python312"
if not exist "%ENV%\Scripts\python.exe" (
  py -3.12 -m venv "%ENV%" || goto :failed
)
fc /b "%ENV%\installed.txt" pyproject.toml >nul 2>nul
if errorlevel 1 (
  "%ENV%\Scripts\python.exe" -m pip install --disable-pip-version-check . || goto :failed
  copy /y pyproject.toml "%ENV%\installed.txt" >nul
)
"%ENV%\Scripts\python.exe" app.py || goto :failed
exit /b 0
:failed
echo Lyric Canvas requires Python 3.12 x64 with Tk and the Python launcher. Check the error above.
pause
exit /b 1
