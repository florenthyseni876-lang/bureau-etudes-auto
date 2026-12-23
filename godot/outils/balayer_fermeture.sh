#!/usr/bin/env bash
# Balayage complet, à la demande : quitter ou recommencer la partie à différents instants de la construction des régions.
# Un moteur par essai, quatre à la fois (environ 5 min) ; le test « fermeture » n'en garde que cinq.
# Usage : GODOT=/chemin/vers/godot godot/outils/balayer_fermeture.sh ["images…" ["actions…" ["unités…"]]]
cd "$(dirname "$0")/.."
export DOSSIER="$(mktemp -d)"
essayer() {
	local nom="$1_$2_$3" code
	XDG_DATA_HOME="$DOSSIER/$nom" timeout 90 outils/godot.sh --headless --path . --fixed-fps 60 --audio-driver Dummy \
		res://tests/fermeture.tscn -- "$1" "$2" "$3" > "$DOSSIER/$nom.txt" 2>&1
	code=$?
	if [ $code = 0 ] && grep -qa "^FERMETURE" "$DOSSIER/$nom.txt" && ! grep -qaE "SCRIPT ERROR|^ERROR|handle_crash" "$DOSSIER/$nom.txt"; then
		echo "OK    $nom"
	else
		echo "ÉCHEC $nom : code $code ($(grep -acE 'SCRIPT ERROR|^ERROR' "$DOSSIER/$nom.txt") erreurs), journal $DOSSIER/$nom.txt"
	fi
}
export -f essayer
for n in ${1:-0 1 2 4 8 15 25 40}; do for a in ${2:-quitter nouvelle}; do for u in ${3:-reg-montagne reg-banlieue reg-port reg-campagne}; do
	echo "$u $n $a"
done; done; done | xargs -P 4 -L1 bash -c 'essayer "$@"' _ > "$DOSSIER/bilan"
grep "^ÉCHEC" "$DOSSIER/bilan"
echo "$(grep -c '^OK' "$DOSSIER/bilan") fermetures propres sur $(wc -l < "$DOSSIER/bilan")"
! grep -q "^ÉCHEC" "$DOSSIER/bilan"
