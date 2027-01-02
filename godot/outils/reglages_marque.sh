#!/usr/bin/env bash
# Combien gagne la marque selon le joueur : les vraies règles, celles du web, et chaque réglage seul ; la part versée au fondateur.
#   outils/reglages_marque.sh [ans] [courbes] [poche]     (15 ans ; une à deux minutes)
# Un réglage par ligne ci-dessous ; les valeurs sont expliquées en tête de tests/reglages_marque.gd. Trois graines par nombre.
set -u
cd "$(dirname "$0")/.."
G=${GODOT:-godot}
ANS=15; [[ "${1:-}" =~ ^[0-9]+$ ]] && { ANS=$1; shift; }
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
REGLAGES=(
  "{\"aujourd'hui\":{}}"
  '{"avant, comme le web":{"avant":true}}'
  '{"concurrents seuls":{"dominer":0.5}}'
  '{"vieillir seul":{"vieillir":2.0}}'
  '{"coûts seuls":{"fixes":2.5,"de":1,"a":3,"structure":0.05,"sursis":12}}'
  '{"mélange":{"dominer":0.5,"vieillir":2.0,"fixes":2.5,"de":1,"a":3,"structure":0.05,"sursis":12}}'
)
n=0
for r in "${REGLAGES[@]}"; do
  while [ "$(jobs -rp | wc -l)" -ge 4 ]; do sleep 0.5; done
  n=$((n + 1))
  timeout 900 "$G" --headless --path . res://tests/reglages_marque.tscn -- "$ANS" "$r" "$@" </dev/null > "$D/$n" 2>&1 &
done
wait
grep -hE "^(REG|COURBE|POCHE);|SCRIPT ERROR" "$D"/*
[ "$(grep -hc '^REG;' "$D"/* | paste -sd+ | bc)" = $((n * 8)) ]
