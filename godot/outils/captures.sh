#!/usr/bin/env bash
# Prend les captures 1280×720 dans godot/captures/ (affichage virtuel Xvfb ; Vulkan logiciel « lavapipe » si présent).
# Usage : godot/outils/captures.sh [--qualite=0..3] [--interface=0..2] [noms des captures…]   (réglage haut par défaut ; les autres ajoutent un suffixe au nom)
set -e
cd "$(dirname "$0")/.."
if [ -f /opt/lavapipe/lvp_icd.json ]; then export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json; fi
# lettres affichées dans l'aide : AZERTY par défaut (le clavier du joueur) ; l'affichage virtuel Xvfb ne transmet pas
# la disposition du clavier à Godot, on la choisit donc comme le ferait un joueur dans Réglages (CLAVIER=qwerty pour l'autre)
CLAVIER="${CLAVIER:-azerty}"
ARGS=""
if [ $# -gt 0 ]; then ARGS=$(printf ' %q' "$@"); fi
COMMANDE="outils/godot.sh --path . --resolution ${RESOLUTION:-1280x720} ${RENDU:+--rendering-method $RENDU} res://tests/captures.tscn -- --clavier=$CLAVIER$ARGS"
if [ -z "$DISPLAY" ]; then
	xvfb-run -a -s "-screen 0 ${RESOLUTION:-1280x720}x24" bash -c "$COMMANDE"
else
	bash -c "$COMMANDE"
fi
