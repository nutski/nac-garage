@echo off
rem mods.cmd - changes the release of nac_unchained on the car's NAC. Without words behind it: what it can do.
setlocal
set "PY="
where py >nul 2>nul && set "PY=py -3"
if not defined PY if exist "%LOCALAPPDATA%\Programs\Python\Python313\python.exe" set PY="%LOCALAPPDATA%\Programs\Python\Python313\python.exe"
if not defined PY (
  echo Python was not found on this PC. Nothing was done.
  exit /b 1
)
%PY% -I -X utf8 "%~dp0mods.py" %*
exit /b %ERRORLEVEL%
