#!/usr/bin/env bash
# Prend les captures 1280×720 dans godot/captures/ (affichage virtuel Xvfb ; Vulkan logiciel « lavapipe » si présent).
# Usage : godot/outils/captures.sh [noms des captures…]
set -e
cd "$(dirname "$0")/.."
if [ -f /opt/lavapipe/lvp_icd.json ]; then export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json; fi
LANCE=""
if [ -z "$DISPLAY" ]; then LANCE="xvfb-run -a -s \"-screen 0 1280x720x24\""; fi
eval $LANCE outils/godot.sh --path . --resolution 1280x720 ${RENDU:+--rendering-method $RENDU} res://tests/captures.tscn -- "$@"
