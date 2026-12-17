#!/usr/bin/env bash
# Lance TOUS les tests automatiques du prototype (sans fenêtre). Code de sortie 0 si tout passe.
# Usage : GODOT=/chemin/vers/godot godot/outils/tests.sh
set -e
cd "$(dirname "$0")/.."
timeout 180 outils/godot.sh --headless --path . --import >/dev/null 2>&1 || true
echo "── Physique seule (fiche technique) ──"
outils/godot.sh --headless --path . --script res://tests/test_physique.gd 2>&1 | grep -v "^Godot Engine"
echo "── Tests dans la scène du jeu ──"
timeout 600 outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/tests.tscn 2>&1 | grep -E "^(OK|ÉCHEC|[0-9]+ test)|SCRIPT ERROR|Parse Error" 
exit ${PIPESTATUS[0]}
