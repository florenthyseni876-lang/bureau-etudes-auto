#!/usr/bin/env bash
# Exporte le jeu pour Linux et Windows dans godot/exports/ (modèles d'export Godot 4.7.2 installés au préalable),
# puis vérifie que l'exécutable Linux démarre (sans fenêtre, quelques secondes).
set -e
cd "$(dirname "$0")/.."
mkdir -p exports/linux exports/windows exports/boutique_linux exports/boutique_windows
# version affichée dans le jeu : date et commit de cette compilation (ignoré par git, retiré à la fin)
printf '{"date": "%s", "commit": "%s"}\n' "$(date +%d/%m/%Y)" "$(git rev-parse --short=7 HEAD 2>/dev/null || echo inconnu)" > donnees/compilation.json
trap 'rm -f donnees/compilation.json' EXIT
timeout 180 outils/godot.sh --headless --path . --import >/dev/null 2>&1 || true
outils/godot.sh --headless --path . --export-release "Linux" exports/linux/BureauEtudesAuto.x86_64
outils/godot.sh --headless --path . --export-release "Windows" exports/windows/BureauEtudesAuto.exe
# version publique de la boutique (sans mode administrateur) : BOUTIQUE=1
if [ "${BOUTIQUE:-0}" = 1 ]; then
	outils/godot.sh --headless --path . --export-release "Linux boutique" exports/boutique_linux/BureauEtudesAuto.x86_64
	outils/godot.sh --headless --path . --export-release "Windows boutique" exports/boutique_windows/BureauEtudesAuto.exe
fi
ls -la exports/*/
EXECUTABLES=(exports/linux/BureauEtudesAuto.x86_64)
if [ "${BOUTIQUE:-0}" = 1 ]; then EXECUTABLES+=(exports/boutique_linux/BureauEtudesAuto.x86_64); fi
# lancer <exécutable> <arguments…> ; le journal est dans exports/demarrage.txt. Rien ne doit être perdu à la fermeture, sauf les
# générateurs de son, gardés exprès (scripts/son/flux_genere.gd)
lancer() {
	local e="$1" code=0
	shift
	echo "── Démarrage de $e (sans fenêtre, $*) ──"
	timeout 120 "$e" --headless --verbose --audio-driver Dummy "$@" > exports/demarrage.txt 2>&1 || code=$?
	grep -E "Bureau d|Ville :|ERROR|WARNING|Leaked instance:" exports/demarrage.txt | head -30 || true
	echo "code de sortie : $code"
	if [ "$code" != 0 ] || grep -q "ERROR" exports/demarrage.txt || grep "Leaked instance:" exports/demarrage.txt | grep -qv "AudioStreamGenerator:"; then
		echo "::error::$e, $* : erreur ou objets perdus à la fermeture"
		exit 1
	fi
}
for e in "${EXECUTABLES[@]}"; do
	lancer "$e" --quit-after 40          # arrêté net pendant la lecture du jeu
	# partie prête, puis quittée comme le fait un joueur. Pas d'arrêt net ici : le moteur perd alors les sons en cours (Godot 4.7.2)
	lancer "$e" -- --essai-fermeture
	# le jeu doit s'être assemblé entièrement
	if ! grep -q "prêt en .* s (Godot" exports/demarrage.txt; then
		echo "::error::$e : la partie n'est pas prête"
		exit 1
	fi
	# et dire sa version, sans « développement »
	grep -q "$(git rev-parse --short=7 HEAD 2>/dev/null || echo inconnu) — prêt en" exports/demarrage.txt
done
