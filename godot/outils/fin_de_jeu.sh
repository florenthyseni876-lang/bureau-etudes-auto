#!/usr/bin/env bash
# La fin du jeu, des conditions réunies jusqu'à trente jours après : fonder sa marque, premier modèle, usine, réseau, ventes, puis la vie en ville.
# Usage : GODOT=/chemin/vers/Godot godot/outils/fin_de_jeu.sh terrain|usine1|usine2|garages|1900|…|2000|partie=FICHIER [graine] [trimestres] [réputation]. Code 1 s'il y a quelque chose à voir.
cd "$(dirname "$0")/.."
DONNEES="$(mktemp -d)"
XDG_DATA_HOME="$DONNEES" outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy res://tests/fin_de_jeu.tscn -- "$@"
CODE=$?
rm -rf "$DONNEES"
exit $CODE
