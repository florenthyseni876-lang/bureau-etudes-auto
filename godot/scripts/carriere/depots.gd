class_name Depots
extends RefCounted
## Voitures déposées : le patron qui travaille ailleurs trouve à son garage des voitures laissées dans la journée, clé au comptoir. Il les
## répare quand il veut (le soir, un autre jour) et garde toute la facture, comme s'il y travaillait. Règle voulue par le joueur, sans
## équivalent sur le web.
##   - une ou deux par jour selon la réputation du garage, jamais plus que les places libres de la cour ;
##   - seulement des travaux que le joueur sait faire, avec les outils qu'il a ;
##   - s'il a une équipe, elle sert les clients d'abord : seuls ceux qu'elle ne peut pas prendre laissent leur voiture ;
##   - une voiture dont il n'a pas pris la clé est reprise au bout de JOURS jours, sans rien perdre.
## L'ordre est celui de l'atelier, avec `depot` = {jour} et l'état « depot » tant que la clé est au comptoir (Atelier.deposer).
## Réglage et programme du jour dans l'état du patron : G(zone).depots = {on, jour, heures: [minutes]}.

const JOURS := 3
const OUVRE := 510        ## 8 h 30 à 18 h : le client passe avant ou après son travail
const FERME := 1080

var carriere: Carriere


func _init(car: Carriere) -> void:
	carriere = car


func _g(zone: String) -> Dictionary:
	var g := carriere.patron.G(zone)
	if not g.get("depots") is Dictionary:
		g.depots = {"on": true}
	return g.depots


func actif(zone: String) -> bool:
	return bool(_g(zone).get("on", true))


func basculer(zone: String) -> void:
	_g(zone).on = not actif(zone)


## Ce garage reçoit-il des dépôts ? Il est à soi, et l'on travaille ailleurs.
func ouvert(zone: String) -> bool:
	var e := carriere.employeur()
	return actif(zone) and carriere.possede(zone) and not str(e.id) in ["aucun", "fondateur"] and str(e.zone) != zone


## Dépôts attendus par jour : 1 avec une réputation nulle, 2 avec 100.
func par_jour(zone: String) -> float:
	return 1.0 + carriere.patron.reputation(zone) / 100.0


func en_attente(zone: String) -> Array:
	return carriere.jeu.atelier.ordres_de(zone).filter(func(o: Dictionary) -> bool: return o.get("etat", "") == "depot")


## Chaque minute : le programme du jour, puis les clients dont l'heure est passée (un long travail peut en sauter plusieurs).
func avancer() -> void:
	if Partie.invite or carriere.jeu == null or carriere.jeu.atelier == null or not carriere.jeu.atelier.arrivees_automatiques:
		return
	for zone: String in carriere.garages_possedes():
		if not ouvert(zone):
			continue
		var d := _g(zone)
		var rng := carriere.patron.rng
		if int(d.get("jour", -1)) != Partie.jour:
			d.jour = Partie.jour
			var n := par_jour(zone)
			d.heures = []
			for i in int(n) + (1 if rng.randf() < fmod(n, 1.0) else 0):
				(d.heures as Array).append(rng.randi_range(OUVRE, FERME))
			(d.heures as Array).sort()
		if carriere.employes.effectif(zone) == 0:
			while passer(zone):
				pass


## Le client dont l'heure est venue laisse sa voiture. Vrai s'il est passé (même sans place : il va ailleurs). Avec une équipe, appelé
## quand elle refuse un client faute de place (Employes._clients).
func passer(zone: String) -> bool:
	if not ouvert(zone) or not PrechauffageVoitures.pret(carriere.jeu):          # son heure est gardée
		return false
	var h: Array = _g(zone).get("heures", [])
	if h.is_empty() or int(_g(zone).get("jour", -1)) != Partie.jour or Partie.minute < float(h[0]):
		return false
	h.pop_front()
	var a := carriere.jeu.atelier
	var o := a.deposer(zone)
	if not o.is_empty():
		if not carriere.c.stats.has("depot_vu"):
			carriere.c.stats.depot_vu = Partie.jour      # le premier : PremiersPasPatron en parle quelques jours
		var n := en_attente(zone).size()
		Interface.notifier("%s a déposé sa voiture à votre garage (%s) : la clé est au comptoir%s." % [o.client, StockAtelier.nom_lieu(zone), "" if n < 2 else ", %d voitures vous attendent" % n], "info")
	return true


## Chaque matin : les clients qui ont assez attendu reprennent leur voiture. Aucune perte.
func nouveau_jour(d: int) -> void:
	var a := carriere.jeu.atelier if carriere.jeu else null
	if a == null:
		return
	for o: Dictionary in a.ordres.duplicate():
		if o.get("etat", "") == "depot" and d - int(o.depot.jour) >= JOURS:
			a._faire_partir(o)
			Interface.notifier(ReglesAtelier.accord(o.client, "%s est passé(e) reprendre sa voiture (%s). Ce n'est pas grave : ni frais, ni mauvaise note.") % [o.client, StockAtelier.nom_lieu(str(o.zone))], "info")


## Garage vendu : les clients reprennent leurs voitures.
func rendre_toutes(zone: String) -> void:
	var a := carriere.jeu.atelier if carriere.jeu else null
	if a == null:
		return
	for o: Dictionary in a.ordres_de(zone).duplicate():
		if o.has("depot") and o.get("etat", "") != "depart":
			a._faire_partir(o)


## « 2 voitures déposées vous attendent » ("" si aucune).
func texte(zone: String) -> String:
	var n := en_attente(zone).size()
	return "" if n == 0 else ("Une voiture déposée vous attend : sa clé est au comptoir." if n == 1 else "%d voitures déposées vous attendent : leurs clés sont au comptoir." % n)
