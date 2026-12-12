#!/usr/bin/env bash
# Abre o site, o painel e o portal em http://localhost:8000 (precisa de Python 3 ou Node.js)
cd "$(dirname "$0")/public"
echo "Site:    http://localhost:8000/"
echo "Painel:  http://localhost:8000/painel/"
echo "Portal:  http://localhost:8000/portal/"
echo "Para parar, aperte Ctrl+C."
if command -v python3 >/dev/null 2>&1; then exec python3 -m http.server 8000
elif command -v python >/dev/null 2>&1; then exec python -m http.server 8000
elif command -v npx >/dev/null 2>&1; then exec npx --yes serve -l 8000 .
else echo "Instale o Python 3 (python.org) ou o Node.js (nodejs.org) e rode de novo."; exit 1; fi
