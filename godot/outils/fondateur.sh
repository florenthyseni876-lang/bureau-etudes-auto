#!/usr/bin/env bash
# Une marque fondée depuis la carrière, trimestre après trimestre, sans image.
# Usage : GODOT=/chemin/vers/Godot godot/outils/fondateur.sh simple|guide|cherche [graine] [réputation] [trimestres]
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
XDG_DATA_HOME="$DONNEES" outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/fondateur.tscn -- "$@"
CODE=$?
rm -rf "$DONNEES"
exit $CODE
