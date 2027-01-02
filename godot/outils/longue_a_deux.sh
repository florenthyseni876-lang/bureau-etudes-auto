#!/usr/bin/env bash
# Longue séance à deux : deux vrais jeux, cinq jours de travail, départs, fermetures et coupures ; puis les erreurs des journaux.
# Usage : GODOT=/chemin/vers/Godot godot/outils/longue_a_deux.sh [--jours=5] [--metier=meca|patron]
#        [--theme=travail|garage|tuning|police|reprise --parties=DOSSIER] [--reseau=degrade]. Code 1 s'il y a quelque chose à voir.
cd "$(dirname "$0")/.."
TRAVAIL="$(mktemp -d)"
for a in "$@"; do case "$a" in --parties=*) cp -r "${a#*=}/hote" "${a#*=}/invite" "$TRAVAIL/";; esac; done
XDG_DATA_HOME="$TRAVAIL/arbitre" outils/godot.sh --headless --path . --max-fps 30 --audio-driver Dummy res://tests/longue_a_deux.tscn -- "--dossier=$TRAVAIL" "$@"
CODE=$?
for j in "$TRAVAIL"/*.log; do
	grep -E "ERROR|WARNING|À deux|leaked" -A2 "$j" | grep -v "^--" | sed "s/^/$(basename "$j" .log) | /"
	grep -qE "ERROR" "$j" && CODE=1
done
[ -f "$TRAVAIL/relais.txt" ] && tail -1 "$TRAVAIL/relais.txt"
[ -n "$GARDER" ] && cp -r "$TRAVAIL" "$GARDER"
rm -rf "$TRAVAIL"
exit $CODE
