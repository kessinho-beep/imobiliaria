@echo off
cd /d "%~dp0public"
echo Site:    http://localhost:8000/
echo Painel:  http://localhost:8000/painel/
echo Portal:  http://localhost:8000/portal/
echo Para parar, aperte Ctrl+C.
where python >nul 2>nul && (python -m http.server 8000 & goto :fim)
where py >nul 2>nul && (py -m http.server 8000 & goto :fim)
where npx >nul 2>nul && (npx --yes serve -l 8000 . & goto :fim)
echo Instale o Python 3 (python.org) ou o Node.js (nodejs.org) e rode de novo.
:fim
