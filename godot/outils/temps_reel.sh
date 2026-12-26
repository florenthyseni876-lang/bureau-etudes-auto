#!/usr/bin/env bash
# Le temps qui passe sans aucun geste, et le coût d'une nuit, par la vraie simulation, sans image.
# Usage : GODOT=/chemin/vers/Godot godot/outils/temps_reel.sh immobile [images par minute] [graine] | nuit | ecrire <fichier> | relire <fichier>
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
XDG_DATA_HOME="$DONNEES" outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/temps_reel.tscn -- "$@"
CODE=$?
rm -rf "$DONNEES"
exit $CODE
