class_name InventaireAtelier
extends RefCounted
## Inventaire du mécanicien (12 places, js/41 MWJ.inv) et caisse à outils (js/41 OUTILS : clés, clé dynamométrique, valise).
## Un objet est un dictionnaire JSON : {k: "neuve" | "usagee", id, src: "etagere" | "achat", lieu, paye, u (usure),
## job (ordre d'origine d'une pièce déposée), car (voiture), rend (le client veut la récupérer)}.

signal change

var objets: Array = []
var outils := {"cles": 1}


func plein() -> bool:
	return objets.size() >= ReglesAtelier.INV_MAX


func ajouter(it: Dictionary) -> bool:
	if plein():
		return false
	objets.append(it)
	change.emit()
	return true


func retirer(i: int) -> Dictionary:
	if i < 0 or i >= objets.size():
		return {}
	var it: Dictionary = objets[i]
	objets.remove_at(i)
	change.emit()
	return it


## Au bac : toutes les pièces usagées, sauf celles que le client veut récupérer (js/41 « bac »).
func jeter_usagees(ordres_en_cours: Array) -> void:
	for i in range(objets.size() - 1, -1, -1):
		if objets[i].k == "usagee" and not bloquee(objets[i], ordres_en_cours):
			retirer(i)


## Indice du premier objet de ce genre (« neuve », « usagee ») et de cette pièce, éventuellement d'un ordre donné ; -1 sinon.
func trouver(k: String, id: String, job: String = "") -> int:
	for i in objets.size():
		var it: Dictionary = objets[i]
		if it.k == k and it.id == id and (job == "" or str(it.get("job", "")) == job):
			return i
	return -1


func nombre(k: String, id: String = "") -> int:
	return objets.filter(func(it: Dictionary) -> bool: return it.k == k and (id == "" or it.id == id)).size()


## Pièce usagée qu'un client veut récupérer et dont la voiture est encore à l'atelier (js/41 rendBloq).
static func bloquee(it: Dictionary, ordres_en_cours: Array) -> bool:
	if not it.get("rend", false):
		return false
	for c: Dictionary in ordres_en_cours:
		if c.id == it.get("job", ""):
			return true
	return false


## Pièce de réemploi possible pour la voiture `c` : pièce durable d'une AUTRE voiture, usée à 60 % au plus (js/41 reempFind).
func trouver_reemploi(c: Dictionary, id: String, ordres_en_cours: Array) -> int:
	if not ReglesAtelier.REEMPLOI.has(id):
		return -1
	for i in objets.size():
		var it: Dictionary = objets[i]
		if it.k == "usagee" and it.id == id and str(it.get("job", "")) != str(c.id) and not bloquee(it, ordres_en_cours) \
				and (it.get("ren", false) or float(it.get("u", 100)) <= 60.0):
			return i
	return -1


## Pièce à monter : une neuve d'abord, sinon une pièce de réemploi (js/41 newFind).
func trouver_a_monter(c: Dictionary, id: String, ordres_en_cours: Array) -> int:
	var i := trouver("neuve", id)
	return i if i >= 0 else trouver_reemploi(c, id, ordres_en_cours)


## Valeur à la ferraille d'une pièce usagée (js/41 scrapV avec js/48 : selon la matière, voir OccasionPieces).
static func valeur_ferraille(it: Dictionary) -> float:
	return OccasionPieces.ferraille(it)


func a_outil(k: String) -> bool:
	return k == "cles" or outils.get(k, 0) == 1


func ecrire() -> Dictionary:
	return {"objets": objets.duplicate(true), "outils": outils.duplicate()}


func lire(d: Dictionary) -> void:
	objets = (d.get("objets", []) as Array).duplicate(true)
	outils = {"cles": 1}
	var o: Variant = d.get("outils", {})
	if o is Dictionary:
		for k: String in o:
			outils[k] = int(o[k])
	change.emit()
