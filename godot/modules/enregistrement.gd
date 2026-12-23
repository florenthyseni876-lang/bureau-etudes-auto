extends ModuleDomaine
## Module « enregistrement » : la partie s'enregistre seule toutes les 30 s de jeu (js/40), sans message ni à-coup. Un plantage ou une
## coupure de courant ne coûte jamais plus. Pas au menu principal, ni en pause (rien ne change), ni au Bureau d'études libre, ni chez
## un hôte, ni pendant une nuit qui passe (Sauvegarde.differer).

const INTERVALLE := 30.0

var intervalle := INTERVALLE
var _t := 0.0


func _init() -> void:
	priorite = 97


func brancher() -> void:
	name = "ModuleEnregistrement"


## Est-ce le moment ? (les autres cas sont vus par Sauvegarde.enregistrer_en_fond)
func possible() -> bool:
	if not jeu.reprendre_sauvegarde or Fermeture.en_cours or jeu.has_node("MenuPrincipal"):
		return false                    # tests et captures : jamais tout seul
	var p := Interface.panneau_actif()
	return not (p is EcranConception and (p as EcranConception).e.libre)


func _process(delta: float) -> void:
	_t += delta
	if _t >= intervalle and possible() and Sauvegarde.enregistrer_en_fond():
		_t = 0.0
