class_name Plateforme
extends RefCounted
## Interface neutre vers la boutique où le jeu est lancé (lot 14). Le jeu ne connaît que cette classe : sans boutique, elle ne
## fait rien et tout marche quand même (tests, version hors Steam). L'implémentation Steam (GodotSteam) en héritera et
## sera choisie dans `choisir()` quand l'identifiant de l'application existera.

## Pour les tests : -1 réglage de compilation, 0 version d'essai, 1 version publique.
static var publique_imposee := -1


## Version publique de la boutique : pas de mode administrateur. Réglage de compilation : fonctionnalité « boutique » dans
## les préréglages d'export (custom_features="boutique").
static func version_publique() -> bool:
	return OS.has_feature("boutique") if publique_imposee < 0 else publique_imposee == 1


func nom() -> String:
	return "aucune"


## Rend un succès visible dans la boutique (identifiant de Succes.CATALOGUE).
func debloquer(_id: String) -> void:
	pass


## Progression d'un succès à palier (« 37 voitures sur 100 »).
func progresser(_id: String, _valeur: int, _objectif: int) -> void:
	pass


## Appelée à chaque image (rappels de la boutique).
func avancer() -> void:
	pass


static func choisir() -> Plateforme:
	return Plateforme.new()
