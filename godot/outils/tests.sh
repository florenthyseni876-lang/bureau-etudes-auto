#!/usr/bin/env bash
# Lance TOUS les tests automatiques (sans fenêtre). Code de sortie 0 si tout passe.
# Usage : GODOT=/chemin/vers/Godot_v4.7.2-stable_linux.x86_64 godot/outils/tests.sh [domaine…]
#   PARALLELE    : domaines testés en même temps (3 par défaut)
#   LIMITE_TESTS : durée maximale d'un domaine, en secondes (900 par défaut : « police » a pris de 320 à plus de 600 s selon la machine)
#   PARTIE       : « 2/3 » ne lance que la deuxième de trois parts, à faire tourner sur trois machines (GitHub) ; vide : tout
# Chaque domaine (tests/domaines/<domaine>.gd) tourne dans son propre moteur, avec ses propres données utilisateur.
# Un domaine échoue si un test échoue, si un script s'est arrêté sur une erreur, s'il n'y a pas de bilan (blocage) ou si le moteur plante, même à la fermeture.
# Résultats : console et godot/tests/resultats.txt.
cd "$(dirname "$0")/.."
DOSSIER="$(mktemp -d)"
# les domaines les plus longs partent les premiers (l'ordre ne change que la durée totale)
LONGS="reseau_atelier bureau carriere police reseau_garage regions atelier reseau_tuning aide_pannes gestes circulation aide_niveaux pieces_posees voitures conduite habitacles arrivees_garages outillage depannage aide_niveaux_2 demarrage reseau guide aide reseau_associes reseau_semaine"
export DOSSIER LIMITE="${LIMITE_TESTS:-900}"

# Lance un domaine : lancer_domaine <nom> <arguments du lanceur…> ; code 200 si le moteur est toujours là 30 s après le bilan (arrêt bloqué) : sa pile est dans le journal.
lancer_domaine() {
	local nom="$1" journal="$DOSSIER/$1.txt" depuis_bilan=0 debut=$SECONDS pid
	shift
	local ecran=(outils/godot.sh --headless)
	[ "$nom" = affichage ] && ecran=(xvfb-run -a -s "-screen 0 1280x720x24" outils/godot.sh --rendering-method gl_compatibility --disable-vsync)
	XDG_DATA_HOME="$DOSSIER/donnees_$nom" "${ecran[@]}" --path . --fixed-fps 60 \
		--audio-driver Dummy res://tests/lancer.tscn -- "$@" > "$journal" 2>&1 &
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
		if [ $((SECONDS - debut)) -ge "$LIMITE" ]; then pkill -9 -P "$pid"; kill -9 "$pid"; return 124; fi          # -P : le moteur lancé par xvfb-run
	done
	wait "$pid"
}

tester_domaine() {
	local journal="$DOSSIER/$1.txt" debut=$SECONDS code bilan attendu="[1-9][0-9]*"
	[[ " $* " == *" --sans-mesures "* ]] && attendu="[0-9]+"   # un domaine peut n'avoir que des mesures
	mkdir -p "$DOSSIER/donnees_$1"
	lancer_domaine "$@"; code=$?
	if [ "$code" = 200 ]; then
		cp "$journal" "tests/arret_bloque_$1.txt"
		echo "AVERTISSEMENT $1 : le moteur ne s'est pas arrêté après le bilan (pile dans tests/arret_bloque_$1.txt), domaine refait"
		lancer_domaine "$@"; code=$?
	fi
	bilan="$(grep -aE '^[0-9]+ test\(s\)' "$journal")"
	if [ "$code" = 0 ] && grep -qa "^SCRIPT ERROR" "$journal"; then      # même si les tests passent : une ligne du jeu s'est arrêtée en route
		echo "ÉCHEC $1 : erreur de script ($bilan)"
	elif [ "$code" = 0 ] && [[ "$bilan" =~ ^$attendu\ test\(s\),\ 0\ échec ]]; then
		echo "$1 : $bilan, $((SECONDS - debut)) s"
	elif [ "$code" = 124 ]; then
		echo "ÉCHEC $1 : arrêté au bout de $LIMITE s (blocage ?) ${bilan}"
	else
		echo "ÉCHEC $1 : ${bilan:-aucun bilan}, code du moteur $code"
	fi
	[ "$code" = 0 ] || tail -n 12 "$journal" | cut -c1-400 | sed "s/^/    [$1] /" >&3
}
export -f lancer_domaine tester_domaine

timeout 180 outils/godot.sh --headless --path . --import >/dev/null 2>&1 || true
# un fichier de tests illisible ferait échouer tous les domaines, un quart d'heure plus tard : on le dit tout de suite
LECTURE="$(XDG_DATA_HOME="$DOSSIER/donnees_lecture" timeout 120 outils/godot.sh --headless --path . --audio-driver Dummy res://tests/lancer.tscn -- aucun_domaine 2>&1)"
if grep -qa "Parse Error\|Compile Error" <<< "$LECTURE"; then
	echo "ÉCHEC : script illisible"
	grep -aA1 "Parse Error\|Compile Error" <<< "$LECTURE" | sort -u
	exit 1
fi
echo "── Physique seule (fiche technique) ──"
timeout 120 outils/godot.sh --headless --path . --script res://tests/test_physique.gd 2>&1 | grep -v "^Godot Engine\|^$"
echo "── Tests dans la scène du jeu ──"
exec 3>&1          # pour la fin du journal d'un domaine en échec, hors du bilan
if [ $# -gt 0 ]; then DOMAINES=("$@"); else DOMAINES=($(basename -s .gd tests/domaines/*.gd)); fi
# « affichage » demande un écran, réel ou virtuel
if [[ " ${DOMAINES[*]} " == *" affichage "* ]] && ! command -v xvfb-run >/dev/null; then
	echo "affichage : ignoré, xvfb-run absent"
	RESTE=(); for d in "${DOMAINES[@]}"; do [ "$d" != affichage ] && RESTE+=("$d"); done; DOMAINES=("${RESTE[@]}")
fi
ORDRE=()
for d in $LONGS "${DOMAINES[@]}"; do
	if [[ " ${DOMAINES[*]} " == *" $d "* && " ${ORDRE[*]} " != *" $d "* ]]; then ORDRE+=("$d"); fi
done
# les tests qui mesurent un temps de calcul (MESURE dans leur suite) passent seuls, après les autres : des moteurs lancés
# en parallèle fausseraient la mesure
MESURES=(); for d in "${DOMAINES[@]}"; do grep -q ", MESURE\]" "tests/domaines/$d.gd" && MESURES+=("$d"); done
# une part sur plusieurs : un domaine sur N dans l'ordre des durées, pour des parts égales ; les mesures vont à la dernière
if [ -n "${PARTIE:-}" ]; then
	RANG="${PARTIE%/*}"; PARTS="${PARTIE#*/}"; PART=()
	if ! [[ "$PARTIE" =~ ^[1-9]/[1-9]$ ]] || [ "$RANG" -gt "$PARTS" ]; then echo "ÉCHEC : PARTIE=$PARTIE illisible (attendu : 2/3)"; exit 1; fi
	for i in "${!ORDRE[@]}"; do [ $((i % PARTS + 1)) = "$RANG" ] && PART+=("${ORDRE[$i]}"); done
	ORDRE=("${PART[@]}"); DOMAINES=("${PART[@]}")
	[ "$RANG" = "$PARTS" ] || MESURES=()
fi
{
	printf '%s\n' "${ORDRE[@]}" | xargs -P "${PARALLELE:-3}" -I{} bash -c 'tester_domaine {} {} --sans-mesures'
	[ ${#MESURES[@]} -gt 0 ] && tester_domaine mesures "${MESURES[@]}" --mesures
} 2>/dev/null | tee "$DOSSIER/bilans"          # au fur et à mesure : si la suite est coupée, on sait ce qui restait
[ ${#MESURES[@]} -gt 0 ] && DOMAINES+=(mesures)

for d in "${DOMAINES[@]}"; do
	grep -aE "^(OK|ÉCHEC)|Parse Error" "$DOSSIER/$d.txt"
	grep -aA8 "^SCRIPT ERROR" "$DOSSIER/$d.txt" | head -40        # avec la pile : fichier et ligne
done | tee tests/resultats.txt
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
