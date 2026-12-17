#!/usr/bin/env bash
# Trouve le binaire Godot : variable GODOT, sinon « godot » dans le PATH.
# Usage : outils/godot.sh [arguments de Godot]
if [ -n "$GODOT" ]; then exec "$GODOT" "$@"; fi
if command -v godot >/dev/null 2>&1; then exec godot "$@"; fi
echo "Godot introuvable : définissez GODOT=/chemin/vers/Godot_v4.7.2-stable_linux.x86_64" >&2
exit 1
