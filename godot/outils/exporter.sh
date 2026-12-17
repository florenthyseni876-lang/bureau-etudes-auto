#!/usr/bin/env bash
# Exporte le jeu pour Linux et Windows dans godot/exports/ (modèles d'export Godot 4.7.2 installés au préalable),
# puis vérifie que l'exécutable Linux démarre (sans fenêtre, quelques secondes).
set -e
cd "$(dirname "$0")/.."
mkdir -p exports/linux exports/windows
timeout 180 outils/godot.sh --headless --path . --import >/dev/null 2>&1 || true
outils/godot.sh --headless --path . --export-release "Linux" exports/linux/BureauEtudesAuto.x86_64
outils/godot.sh --headless --path . --export-release "Windows" exports/windows/BureauEtudesAuto.exe
ls -la exports/linux exports/windows
echo "── Démarrage de l'export Linux (sans fenêtre, 300 images) ──"
timeout 120 exports/linux/BureauEtudesAuto.x86_64 --headless --quit-after 300 --audio-driver Dummy 2>&1 | grep -v "^\s*$" | head -20
echo "code de sortie : ${PIPESTATUS[0]}"
