class_name GestesTravail
extends Node3D
## Gestes détaillés d'une famille de travaux, faits en 3D sur la voiture du client (comme js/46-meca-gestes.js).
## C'est ici que se branche le lot 4b : une classe par famille de gestes, qui hérite de GestesTravail et s'enregistre
## auprès de l'atelier : `jeu.atelier.enregistrer_gestes(MaClasse)`. Quand un client confie une voiture dont l'ordre
## contient des pièces prises en charge par une famille de gestes, l'atelier crée une instance de cette classe pour la
## voiture ; les pièces concernées ne se font plus par les boutons « Démonter / Monter » du panneau, mais par les gestes.
## La vidange du prototype (GestesVidange) est la première famille. Plusieurs familles peuvent travailler sur la même
## voiture (révision complète : vidange par les gestes, filtres par une autre famille…) : l'atelier additionne leurs
## malus, remarques, blocages et étapes. Chaque voiture a ses propres instances.
##
## Ce que l'atelier appelle (à redéfinir) :
##   static func pieces_prises() -> Array        pièces que cette famille prend en charge (« huile », « filtre_huile »)
##   func commencer() -> void                    points d'interaction sur la voiture, objets (bac…) : le travail commence
##   func completer() -> void                    une pièce de plus à changer (cause d'une panne trouvée, dégât en chaîne vu)
##   func prend(id) -> bool                      cette pièce se fait-elle vraiment par les gestes sur ce modèle ?
##   func tient_essieu(ax) -> bool               cette famille suit les roues « av » ou « ar », écrou par écrou
##   func regler_essieu(ax, deposer) -> String   le bouton du panneau dépose ou repose ces roues d'un coup ("" ou la raison)
##   func arreter() -> void                      voiture rendue ou partie : tout retirer
##   func manque() -> String                     prochaine étape à faire (vide si les gestes sont finis)
##   func suivant() -> Array[String]             prochains gestes utiles, pour l'aide « étape suivante »
##   func blocage() -> Array                     ce qui empêche de rendre la voiture (bouchon ouvert…) (js/46 MWG.blocage)
##   func raison_baisser() -> String             ce qui empêche de baisser le pont (bac sous la voiture…)
##   func malus() -> float                       points retirés à la note pour des gestes mal faits (js/46 MWG.malus)
##   func remarques() -> Array                   ce que dira le client (« niveau d'huile trop bas »)
##   func etapes() -> Array                      [[texte, fait]] pour la fiche de travail à l'écran
##   func faire_tout() -> void                   travail automatique : tous les gestes d'un coup (js/55)
##   func pieces_fournies() -> Array             pièces neuves déjà prises par les gestes (l'étagère ne les redemande pas)
##   func ecrire() -> Dictionary / lire(d)       état enregistré dans la sauvegarde
## Ce que la famille trouve : `atelier`, `ordre` (dictionnaire de l'ordre), `voiture` (Voiture du client).
## Quand une pièce est posée, la famille appelle `poser(id)` : l'ordre la compte comme faite (comme doPose de js/41).

var atelier: Atelier
var ordre: Dictionary
var voiture: Voiture


static func pieces_prises() -> Array:
	return []


func commencer() -> void:
	pass


func completer() -> void:
	pass


func prend(_id: String) -> bool:
	return true


func tient_essieu(_ax: String) -> bool:
	return false


func regler_essieu(_ax: String, _deposer: bool) -> String:
	return ""


func arreter() -> void:
	queue_free()


## Cette pièce est-elle à changer par les gestes : demandée, ou en cause dans la panne une fois celle-ci trouvée ? (une pièce que
## le joueur a commencé à démonter au panneau, avant d'avoir trouvé, se finit au panneau : `ordre.boutons`)
func demande(id: String) -> bool:
	return Diagnostic.a_changer(ordre, id) and not (ordre.get("boutons", {}) as Dictionary).has(id)


func manque() -> String:
	return ""


## Prochains gestes utiles, le premier d'abord : débuts de noms de points (« ecrou:0 », « piece:batterie »), ou « @lever », « @baisser »,
## « @ouvrir », « @fermer » (capot), « @etagere ». L'aide montre le premier qui est visible et possible (EtapeSuivante).
func suivant() -> Array[String]:
	return []


## Un geste que rien n'impose, mais qui compte dans la note, reste à faire (lire la jauge) : l'aide le montre quand même.
func conseil() -> bool:
	return false


func blocage() -> Array:
	return []


func raison_baisser() -> String:
	return ""


func malus() -> float:
	return 0.0


func remarques() -> Array:
	return []


func etapes() -> Array:
	return []


func faire_tout() -> void:
	pass


func pieces_fournies() -> Array:
	return []


## Rien n'a été touché depuis le début (l'état est celui d'un travail neuf) : on peut repasser aux boutons.
func intact() -> bool:
	var neuf: GestesTravail = (get_script() as GDScript).new()
	neuf.ordre = ordre
	var a := _etat_compare(ecrire())
	var b := _etat_compare(neuf.ecrire())
	neuf.free()
	return a == b


static func _etat_compare(d: Dictionary) -> String:
	var c := d.duplicate(true)
	c.erase("phase")
	return JSON.stringify(c)


func ecrire() -> Dictionary:
	return {}


func lire(_d: Dictionary) -> void:
	pass


## Remet dans `ici` l'état `lu` (sauvegarde, ou envoi de l'hôte) SANS remplacer les dictionnaires ni les listes qu'il contient :
## les points d'interaction gardent celui de leur pièce ou de leur roue, et un remplacement les laisserait sur l'ancien état.
static func reprendre(ici: Dictionary, lu: Dictionary, dedans := false) -> void:
	if dedans:      # ce qui n'y est plus (vis du bac…) s'en va ; une pièce entière reste
		for k: Variant in ici.keys():
			if not lu.has(k) and not ici[k] is Dictionary:
				ici.erase(k)
	for k: Variant in lu:
		var a: Variant = ici.get(k)
		var b: Variant = lu[k]
		if a is Dictionary and b is Dictionary:
			reprendre(a, b, true)
		elif a is Array and b is Array:
			_reprendre_liste(a, b)
		else:
			ici[k] = _comme(a, b)


## Un nombre lu dans un texte JSON est toujours à virgule : un entier d'ici le reste, sinon `[3.0].has(3)` ne le trouve plus (étape
## suivante fausse après un chargement, et chez l'invité).
static func _comme(ici: Variant, lu: Variant) -> Variant:
	return int(lu) if ici is int and lu is float and lu == floorf(lu) else lu


static func _reprendre_liste(ici: Array, lu: Array) -> void:
	if ici.size() != lu.size():
		ici.assign(lu)
		return
	for i in lu.size():
		if ici[i] is Dictionary and lu[i] is Dictionary:
			reprendre(ici[i], lu[i], true)
		elif ici[i] is Array and lu[i] is Array:
			_reprendre_liste(ici[i], lu[i])
		else:
			ici[i] = _comme(ici[i], lu[i])


## La pièce est posée (neuve) : l'ordre la compte comme remplacée, son usure repart à zéro.
func poser(id: String) -> void:
	ordre.done[id] = 1
	ordre.rem.erase(id)
	if ordre.parts.has(id):
		ordre.parts[id].u = 0
	atelier.piece_posee(ordre, id)


## Pont sur lequel est la voiture (ou null) et voiture levée en haut.
func pont() -> PontElevateur:
	return atelier.pont_de(voiture)


func leve() -> bool:
	var p := pont()
	return p != null and p.voiture == voiture and p.hauteur > float(p.get_meta("haut", PontElevateur.HAUT)) - 0.05   # chandelles : moins haut


func pont_bas() -> bool:
	var p := pont()
	return p == null or p.hauteur <= 0.0
