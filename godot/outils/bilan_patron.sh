#!/usr/bin/env bash
# Une semaine de patron en chiffres (jours 5 à 12), par la vraie simulation, sans image.
# Usage : GODOT=/chemin/vers/Godot godot/outils/bilan_patron.sh employe|patronsans|patron|patron1|patron2|cumul0|cumul1|cumul2 [graine] [niveau du joueur] [sans_depots|sans_express|place]
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
XDG_DATA_HOME="$DONNEES" outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/bilan_patron.tscn -- "$@"
CODE=$?
rm -rf "$DONNEES"
exit $CODE
