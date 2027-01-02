#!/usr/bin/env bash
# Mesure le son du jeu sans haut-parleur : enregistre la sortie dans une soixantaine de situations, en temps réel (sept minutes), et en fait un tableau.
# Usage : GODOT=… godot/outils/ecoute.sh <dossier de sortie, hors du dépôt> [moteurs,conduite,ville,garage,bruitages,police,chocs,bus,pause]
# Ne rien lancer d'autre en même temps : une machine chargée fait des trous dans les sons calculés en direct (colonne « sauts » du journal).
cd "$(dirname "$0")/.."
export ECOUTE="${1:?dossier de sortie}" SITUATIONS="${2:-}"
mkdir -p "$ECOUTE"
cp tests/ecoute/ecoute.gd tests/domaines/zz_ecoute.gd
trap 'rm -f tests/domaines/zz_ecoute.gd*' EXIT
outils/godot.sh --headless --path . --import >/dev/null 2>&1
outils/godot.sh --headless --path . --audio-driver Dummy res://tests/lancer.tscn -- zz_ecoute > "$ECOUTE/journal.txt" 2>&1
grep -aE "SCRIPT ERROR|sauts [1-9]" "$ECOUTE/journal.txt"
python3 outils/ecoute.py "$ECOUTE"
