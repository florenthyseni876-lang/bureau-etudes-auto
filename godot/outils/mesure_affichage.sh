#!/usr/bin/env bash
# Coût d'affichage de chaque lieu (objets, appels, triangles, ombres, lumières, transparences), par réglage de qualité.
# Usage : godot/outils/mesure_affichage.sh [--qualites=0,1,2] [--detail] plan…   (mêmes noms que captures.sh)
set -e
cd "$(dirname "$0")/.."
if [ -f /opt/lavapipe/lvp_icd.json ]; then export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json; fi
COMMANDE="outils/godot.sh --path . --resolution 1280x720 res://tests/mesure_affichage.tscn -- $(printf ' %q' "$@")"
if [ -z "$DISPLAY" ]; then xvfb-run -a -s "-screen 0 1280x720x24" bash -c "$COMMANDE"; else bash -c "$COMMANDE"; fi
