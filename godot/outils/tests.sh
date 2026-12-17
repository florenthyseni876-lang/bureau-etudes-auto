#!/usr/bin/env bash
# Lance TOUS les tests automatiques du prototype (sans fenêtre). Code de sortie 0 si tout passe.
# Usage : GODOT=/chemin/vers/Godot_v4.7.2-stable_linux.x86_64 godot/outils/tests.sh
# Résultats : console et godot/tests/resultats.txt.
cd "$(dirname "$0")/.."
JOURNAL="$(mktemp)"
timeout 180 outils/godot.sh --headless --path . --import >/dev/null 2>&1 || true
echo "── Physique seule (fiche technique) ──"
timeout 120 outils/godot.sh --headless --path . --script res://tests/test_physique.gd 2>&1 | grep -v "^Godot Engine\|^$"
echo "── Tests dans la scène du jeu ──"
timeout 600 outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/tests.tscn > "$JOURNAL" 2>&1
grep -E "^(OK|ÉCHEC|[0-9]+ test)|SCRIPT ERROR|Parse Error" "$JOURNAL"
# verdict lu dans le bilan (plus sûr que le code de sortie si l'arrêt du moteur traîne)
if grep -qE "^[0-9]+ test\(s\), 0 échec\(s\)" "$JOURNAL"; then rm -f "$JOURNAL"; exit 0; fi
echo "Journal complet : $JOURNAL"
exit 1
