class_name ModuleDomaine
extends Node
## Point d'entrée d'un domaine dans la scène de jeu. Un domaine dépose UN fichier `modules/<domaine>.gd` :
##
##   extends ModuleDomaine
##   func brancher() -> void:
##       # `jeu` est la scène principale (Jeu) : on y ajoute ses nœuds, on écoute Partie.evenement, on déclare
##       # sa section de sauvegarde (Sauvegarde.enregistrer_section) et ses points d'interaction (jeu.interactions).
##       pass
##
## Jeu découvre seul tous les fichiers de modules/ (ordre : `priorite` croissante, puis nom) et appelle brancher()
## à la fin de son _ready : aucun domaine n'a besoin de modifier jeu.gd pour se brancher.

var jeu: Jeu
var priorite := 100   ## plus petit = branché plus tôt (le monde avant les métiers, par exemple)


## À redéfinir : installe le domaine dans la partie.
func brancher() -> void:
	pass


## Scripts .gd d'un dossier res://, aussi dans un jeu exporté (où Godot les liste sous les noms « .gd.remap » ou « .gdc »).
static func scripts_du_dossier(dossier: String) -> Array[String]:
	var noms: Array[String] = []
	for f in DirAccess.get_files_at(dossier):
		var base := f.trim_suffix(".remap")
		if base.ends_with(".gdc"):
			base = base.trim_suffix(".gdc") + ".gd"
		if base.ends_with(".gd") and not noms.has(base):
			noms.append(base)
	noms.sort()
	return noms
