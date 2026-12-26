#!/usr/bin/env bash
# La première heure à deux : l'hôte et l'invité, deux vrais jeux sur cet ordinateur, une image par étape et chaque texte montré.
# Usage : GODOT=/chemin/vers/Godot godot/outils/premier_a_deux.sh      (journaux HOTE | … et INVITE | … ; images dans captures/quart/, non suivies)
cd "$(dirname "$0")/.."
TRAVAIL="$(mktemp -d)"
R="${RESOLUTION:-1280x800}"
jouer() {
	XDG_DATA_HOME="$TRAVAIL/$1" xvfb-run -a -s "-screen 0 ${R}x24" outils/godot.sh --path . --resolution "$R" --rendering-method "${RENDU:-gl_compatibility}" \
		--max-fps 60 --disable-vsync --audio-driver Dummy res://tests/premier_a_deux.tscn -- clavier "$1" "--dossier=$TRAVAIL" 2>&1 | sed -u "s/^/${1^^} | /"
	return "${PIPESTATUS[0]}"
}
jouer hote & HOTE=$!
sleep 1
jouer invite & INVITE=$!
wait $HOTE; A=$?
wait $INVITE; B=$?
rm -rf "$TRAVAIL"
exit $((A || B))
