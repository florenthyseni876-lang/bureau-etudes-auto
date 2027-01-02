#!/usr/bin/env bash
# Le premier quart d'heure d'un nouveau joueur, joué de bout en bout, avec une image par étape dans captures/quart/ (non suivies par git).
# Usage : GODOT=/chemin/vers/Godot godot/outils/premier_quart.sh [clavier|manette] [promotion|voiture|patron|panne|soiree|heure|premier_patron|avance|journee]      (RESOLUTION=1280x800 par défaut)
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
R="${RESOLUTION:-1280x800}"
XDG_DATA_HOME="$DONNEES" xvfb-run -a -s "-screen 0 ${R}x24" outils/godot.sh --path . --resolution "$R" --rendering-method "${RENDU:-gl_compatibility}" \
	--fixed-fps 60 --disable-vsync --audio-driver Dummy "res://tests/$([ -n "$2" ] && case "$2" in heure) echo premiere_heure;; premier_patron) echo premier_patron;; avance) echo joueur_avance;; journee) echo journee_manette;; *) echo suite_carriere;; esac || echo premier_quart).tscn" -- "${1:-clavier}" $2
CODE=$?
rm -rf "$DONNEES"
exit $CODE
