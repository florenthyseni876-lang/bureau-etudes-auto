#!/usr/bin/env bash
# Un joueur simulé du jour 1 au jour 30, par la vraie simulation, sans image.
# Usage : GODOT=/chemin/vers/Godot godot/outils/parcours.sh employe|cumul|patron [graine] [mains|auto] [jours] [emprunt] [direct] [ventoux] [attend] [seul|un] [fonde]
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
XDG_DATA_HOME="$DONNEES" outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/parcours.tscn -- "$@"
CODE=$?
rm -rf "$DONNEES"
exit $CODE
