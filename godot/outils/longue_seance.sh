#!/usr/bin/env bash
# Longue séance de jeu automatique : 30 jours de carrière puis 40 trimestres de constructeur dans une seule ouverture du jeu.
# Usage : GODOT=/chemin/vers/Godot godot/outils/longue_seance.sh [--jours=30] [--trimestres=40]. Code 1 s'il y a quelque chose à voir.
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
XDG_DATA_HOME="$DONNEES" outils/godot.sh ${BAVARD:+--verbose} --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/longue_seance.tscn -- "$@"
CODE=$?
rm -rf "$DONNEES"
exit $CODE
