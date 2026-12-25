class_name VersionJeu
extends RefCounted
## Nom et version du jeu, dits partout de la même façon (menu, réglages, journal, partie à deux, signalement d'un problème).
## Le nom et le numéro s'écrivent à UN seul endroit : project.godot (`config/name`, `config/version`). La date et le commit sont posés par
## `outils/exporter.sh` dans `donnees/compilation.json` ; lancé depuis les sources, le jeu dit « développement ».

const COMPILATION := "res://donnees/compilation.json"


static func nom() -> String:
	return str(ProjectSettings.get_setting("application/config/name", ""))


static func numero() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))


## « 0.9.0 · 24/12/2026 · 59d8558 »
static func texte() -> String:
	var c: Variant = JSON.parse_string(FileAccess.get_file_as_string(COMPILATION)) if FileAccess.file_exists(COMPILATION) else null
	return "%s · %s · %s" % [numero(), c.date, c.commit] if c is Dictionary and c.has("date") and c.has("commit") else numero() + " · développement"
