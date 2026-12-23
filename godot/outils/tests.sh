#!/usr/bin/env bash
# Lance TOUS les tests automatiques (sans fenêtre). Code de sortie 0 si tout passe.
# Usage : GODOT=/chemin/vers/Godot_v4.7.2-stable_linux.x86_64 godot/outils/tests.sh [domaine…]
#   PARALLELE    : domaines testés en même temps (3 par défaut)
#   LIMITE_TESTS : durée maximale d'un domaine, en secondes (600 par défaut)
# Chaque domaine (tests/domaines/<domaine>.gd) tourne dans son propre moteur, avec ses propres données utilisateur.
# Un domaine échoue si un test échoue, s'il n'y a pas de bilan (blocage) ou si le moteur plante, même à la fermeture.
# Résultats : console et godot/tests/resultats.txt.
cd "$(dirname "$0")/.."
DOSSIER="$(mktemp -d)"
DOMAINES_MESURES="circulation regions mesures"
export DOSSIER LIMITE="${LIMITE_TESTS:-600}"

# Lance un domaine ; code 200 si le moteur est toujours là 30 s après le bilan (arrêt bloqué) : sa pile est dans le journal.
lancer_domaine() {
	local journal="$DOSSIER/$1.txt" depuis_bilan=0 debut=$SECONDS pid
	XDG_DATA_HOME="$DOSSIER/donnees_$1" outils/godot.sh --headless --path . --fixed-fps 60 \
		--audio-driver Dummy res://tests/lancer.tscn -- "$1" > "$journal" 2>&1 &
	pid=$!
	while kill -0 "$pid" 2>/dev/null; do
		sleep 1
		grep -qaE '^[0-9]+ test\(s\)' "$journal" && depuis_bilan=$((depuis_bilan + 1))
		if [ $depuis_bilan -ge 30 ]; then
			for t in /proc/"$pid"/task/*; do echo "fil $(cat "$t/comm") : $(cat "$t/wchan" 2>/dev/null)"; done >> "$journal"
			command -v gdb >/dev/null && gdb -q -batch -p "$pid" -ex "thread apply all bt 25" >> "$journal" 2>&1
			kill -SEGV "$pid"; sleep 3; kill -9 "$pid" 2>/dev/null   # SEGV : Godot écrit sa pile, scripts compris
			return 200
		fi
		if [ $((SECONDS - debut)) -ge "$LIMITE" ]; then kill -9 "$pid"; return 124; fi
	done
	wait "$pid"
}

tester_domaine() {
	local journal="$DOSSIER/$1.txt" debut=$SECONDS code bilan
	mkdir -p "$DOSSIER/donnees_$1"
	lancer_domaine "$1"; code=$?
	if [ "$code" = 200 ]; then
		cp "$journal" "tests/arret_bloque_$1.txt"
		echo "AVERTISSEMENT $1 : le moteur ne s'est pas arrêté après le bilan (pile dans tests/arret_bloque_$1.txt), domaine refait"
		lancer_domaine "$1"; code=$?
	fi
	bilan="$(grep -aE '^[0-9]+ test\(s\)' "$journal")"
	if [ "$code" = 0 ] && [[ "$bilan" =~ ^[1-9][0-9]*\ test\(s\),\ 0\ échec ]]; then
		echo "$1 : $bilan, $((SECONDS - debut)) s"
	elif [ "$code" = 124 ]; then
		echo "ÉCHEC $1 : arrêté au bout de $LIMITE s (blocage ?) ${bilan}"
	else
		echo "ÉCHEC $1 : ${bilan:-aucun bilan}, code du moteur $code"
	fi
}
export -f lancer_domaine tester_domaine

timeout 180 outils/godot.sh --headless --path . --import >/dev/null 2>&1 || true
echo "── Physique seule (fiche technique) ──"
timeout 120 outils/godot.sh --headless --path . --script res://tests/test_physique.gd 2>&1 | grep -v "^Godot Engine\|^$"
echo "── Tests dans la scène du jeu ──"
if [ $# -gt 0 ]; then DOMAINES=("$@"); else DOMAINES=($(basename -s .gd tests/domaines/*.gd)); fi
# les domaines qui mesurent un temps par image passent seuls, après les autres : la mesure serait faussée
ENSEMBLE=(); SEULS=()
for d in "${DOMAINES[@]}"; do
	if [[ " $DOMAINES_MESURES " == *" $d "* ]]; then SEULS+=("$d"); else ENSEMBLE+=("$d"); fi
done
{
	[ ${#ENSEMBLE[@]} -gt 0 ] && printf '%s\n' "${ENSEMBLE[@]}" | xargs -P "${PARALLELE:-3}" -I{} bash -c 'tester_domaine {}'
	for d in "${SEULS[@]}"; do tester_domaine "$d"; done
} > "$DOSSIER/bilans" 2>/dev/null

for d in "${DOMAINES[@]}"; do grep -aE "^(OK|ÉCHEC)|SCRIPT ERROR|Parse Error" "$DOSSIER/$d.txt"; done | tee tests/resultats.txt
echo "── Bilan par domaine ──"
sort "$DOSSIER/bilans" | tee -a tests/resultats.txt
TOTAL="$(grep -ahoE '^[0-9]+ test' "$DOSSIER"/*.txt | awk '{n += $1} END {print n + 0}')"
if [ "$(grep -vc "^AVERTISSEMENT" "$DOSSIER/bilans")" = "${#DOMAINES[@]}" ] && ! grep -q "^ÉCHEC" "$DOSSIER/bilans"; then
	echo "$TOTAL test(s), 0 échec(s)" | tee -a tests/resultats.txt
	rm -rf "$DOSSIER"
	exit 0
fi
echo "$TOTAL test(s), des échecs : journaux complets dans $DOSSIER" | tee -a tests/resultats.txt
exit 1
