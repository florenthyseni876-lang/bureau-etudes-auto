extends "res://tests/premier_patron.gd"
## Deux jours d'un joueur déjà avancé, dans une nouvelle place : mécanicien chez Ventoux ou à la Maison Aurèle, préparateur (clients de tuning) ou
## carrossier. Il se présente un matin, passe l'entretien, puis lit tout et ne suit que l'écran. Même lecteur et même journal que la première heure.
##   GRAINE=21 LIEU=ventoux|aurele|prepa|style outils/premier_quart.sh clavier avance

## LIEU → [emploi, zone, niveaux, réputation, diplômes, voitures rendues, pannes trouvées, argent]
const LIEUX := {
	"ventoux": ["ventoux", "garage2", {"entretien": 6, "freinage": 5, "electricite": 4, "liaison": 3, "moteur": 3, "diagnostic": 3, "transmission": 2}, 38.0, ["cap"], 45, 5, 2500.0],
	"aurele": ["aurele", "garage3", {"entretien": 7, "freinage": 6, "electricite": 5, "liaison": 5, "moteur": 5, "diagnostic": 5, "transmission": 3}, 45.0, ["cap", "bts"], 110, 14, 6000.0],
	"prepa": ["prepa", "tune1", {"entretien": 5, "freinage": 4, "electricite": 3, "liaison": 4, "moteur": 3, "diagnostic": 2, "transmission": 1}, 30.0, ["cap"], 35, 4, 2000.0],
	"style": ["style", "tune2", {"entretien": 5, "freinage": 4, "electricite": 3, "liaison": 4, "moteur": 3, "diagnostic": 2, "transmission": 1}, 30.0, ["cap"], 35, 4, 2000.0],
}
const DEJA_FAITS := ["huile", "filtre_huile", "filtre_air", "filtre_hab", "batterie", "essuie", "ampoules", "pneus", "plaq_av", "plaq_ar", "disq_av", "bougies"]
## Ce qu'il aurait en plus appris chez Ventoux, avant la Maison Aurèle.
const FAITS_APRES := ["disq_ar", "liquide_frein", "courroie_acc", "alternateur", "demarreur", "amort", "thermostat", "bobines", "durite", "joint_cc"]

var _preparees := 0
var _dit := ""


func _partie() -> bool:
	var a := jeu.atelier
	var graine := int(OS.get_environment("GRAINE")) if OS.has_environment("GRAINE") else 21
	var lieu := OS.get_environment("LIEU") if LIEUX.has(OS.get_environment("LIEU")) else "ventoux"
	var L: Array = LIEUX[lieu]
	_ecouter()
	await _images(60)
	if not await _presser("Nouvelle partie"):
		return false
	await _images(60)
	var car := _car()
	seed(graine)
	a._rng.seed = graine
	Tuning.de(jeu).clients._rng.seed = graine
	car.embaucher("meca")
	car.c.stats.merge({"jobs": L[5], "vid": 9, "paid": L[5]}, true)
	a.stats.rendues = L[5]
	a.stats.note = int(L[5]) * 4.6
	a.stats.pannes = L[6]
	a.reputation = L[3]
	a.vidange_vue = true
	for k: String in ReglesAtelier.competences():
		a.xp[k] = ReglesCarriere.xp_niveau(int((L[2] as Dictionary).get(k, 1))) + 5.0
	a.stats.faits = {}
	for id: String in DEJA_FAITS + (FAITS_APRES if lieu == "aurele" else []):
		a.stats.faits[id] = 1
	a.stats.aide_dite = true
	for d: String in L[4]:
		car.c.dipl[d] = 1
	Partie.argent = L[7]
	Partie.jour = 30
	Partie.minute = 480.0
	_depart = Partie.jour
	jeu.voiture.placer(Vector3(-37.5, 0, Ville.STATIONNEMENT), -PI * 0.5)      # au bord, pas au milieu de la voie
	await _images(10)
	if jeu.mode == "volant":
		jeu.descendre()
	dire("PRÉPARÉ : %s, graine %d, %d voitures rendues, réputation %d, niveaux %s, %s en poche" % [lieu, graine, L[5], int(a.reputation), L[2], Partie.euros(Partie.argent)])
	await _images(30)
	await _lire("avant l'embauche")
	if not await _se_faire_embaucher(str(L[0]), str(L[1])):
		dire("PAS EMBAUCHÉ")
		return false
	await _boucle(func() -> bool: return Partie.jour >= _depart + JOURS or _image > 60 * 5400)
	_retours()
	for t: String in _fenetres:
		print("FENÊTRE;%d;%d;%d;%s" % [_fenetres[t].vus, _fenetres[t].tout, _fenetres[t].fois, t])
	dire("BILAN %d voitures réparées, %d préparées, jour %d, argent %s → %s, réputation %.1f" % [_clients, _preparees, Partie.jour, Partie.euros(L[7]), Partie.euros(Partie.argent), a.reputation])
	return true


func _se_faire_embaucher(emploi: String, zone: String) -> bool:
	if not await _agir(_accueil(zone)):
		return false
	await _images(20)
	await _lire("candidature")
	var direct := Tuning.EMPLOIS.has(emploi)          # préparateur, carrossier : pas de questions
	if not await _presser("Se faire embaucher" if direct else "Passer l'entretien"):
		return false
	await _images(20)
	while Qcm.courant:
		if not await _presser("Réponse %s" % "ABCD"[int(Qcm.courant.items[Qcm.courant.i].a)]):
			return false
		await _images(20)
	await _lire("embauché")
	await _presser("Au travail")
	Interface.fermer_tout()
	await _images(20)
	await _lire("premier matin dans la place")
	dire("EMBAUCHÉ · %s" % _car().employeur().nom)
	return _car().c.emp == emploi


func _accueil(zone: String) -> Interactif:
	var i := _point("atelier:%s:comptoir" % zone)
	return i if i else _point("monde:porte:" + zone)


func _suivre(t: String, but: Dictionary) -> bool:
	if _trouver("Coopérer"):                   # la police l'a arrêté : il lit, paie et continue
		await _presser("Coopérer")
		await _images(30)
		await _lire("après la police")
		dire("POLICE : il coopère ; boutons ensuite %s" % [_boutons_vus()])
		for b: String in ["Payer", "Continuer", "Fermer", "Repartir"]:
			if Interface.panneau_actif() and _trouver(b):
				await _presser(b)
				await _images(30)
		return true
	var z: Variant = Tuning.EMPLOIS.get(_car().c.emp)
	if z == null or jeu.mode != "pieton" or t.contains("allez dormir"):
		return await super(t, but)
	return await _preparer(str(z))


## Préparateur : les commandes dans l'ordre où l'écran les montre ; les gestes que l'anneau montre, sinon le bouton de la fenêtre du poste.
func _preparer(z: String) -> bool:
	var c := Tuning.de(jeu).clients
	var etape := jeu.get_node("EtapeSuivante") as EtapeSuivante
	var l := c.de_zone(z)
	var en_cours := l.filter(func(o: Dictionary) -> bool: return o.status == "wip" and not c.en_manoeuvre(o))
	for o: Dictionary in en_cours:
		if c.finie(o):
			await _agir(_point("tuning:%s" % o.id))
			await _images(20)
			if not await _presser("Rendre la voiture"):
				Interface.fermer_tout()
				return false
			await _images(20)
			await _lire("voiture préparée rendue")
			await _presser("Très bien")
			Interface.fermer_tout()
			_preparees += 1
			dire("PRÉPARÉE n° %d · %s · attente et travail %d min d'ouverture" % [_preparees, o.label, int(jeu.atelier.t_ouvert() - float(o.ot0))])
			return true
	for o: Dictionary in l:
		if o.status == "new":
			await _agir(_point("tuning:%s" % o.id))
			await _images(20)
			if not await _presser("Accepter la commande"):
				Interface.fermer_tout()
				return false
			await _images(20)
			await _lire("commande acceptée")
			Interface.fermer_tout()
			dire("ACCEPTÉE · %s · %d étapes" % [o.label, (o.steps as Array).size()])
			return true
	for o: Dictionary in en_cours:
		var s: Dictionary = o.steps[int(o.step)]
		if s.has("piece") and jeu.atelier.stock.qte(z, Catalogues.TUNE + str(s.piece)) < 1 and _essais.get(o.id + str(o.step), 0) >= 1:
			continue                            # on lui a déjà dit d'attendre la livraison
		var v := c.voiture_de(o)
		if v.global_position.distance_to(jeu.pieton.global_position) > 4.0:
			jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.9, 0.0)
			jeu.pieton.regarder(v.global_position + Vector3(0, 0.9, 0))
			await _images(60)
			await _lire("devant la voiture à préparer")
		await _images(30)
		var ou := "%s étape %d/%d « %s »" % [o.label, int(o.step) + 1, (o.steps as Array).size(), s.txt]
		var avant := int(o.step)
		var geste := etape.cible
		var montre := geste != null
		if geste == null:                       # pas d'anneau : la fiche nomme le geste suivant, il le cherche sur la voiture
			for i: Interactif in jeu.interactions.liste:
				if i.nom.begins_with("%s%s:" % [GestesTuning.PREFIXE, o.id]) and i.est_visible() and i.pourquoi_pas() == "":
					geste = i
					break
		if geste:
			var phrase := etape.phrase if montre else geste.texte()
			if _dit != ou:
				_dit = ou
				dire("À LA MAIN (%s) · %s · « %s »" % ["anneau" if montre else "fiche", ou, phrase])
			if not await _agir(geste):
				dire("GESTE INATTEIGNABLE · %s · %s" % [ou, geste.nom])
				_essais[geste.nom] = int(_essais.get(geste.nom, 0)) + 1
				return int(_essais[geste.nom]) < 5
			await _images(20)
			if Interface.panneau_actif():
				await _panneau_de_preparation(ou)
			return true
		if s.has("piece"):
			_essais[o.id + str(o.step)] = 1
		dire("L'AIDE SE TAIT · %s · fiche « %s »" % [ou, _fiche()])
		await _agir(_point("tuning:%s" % o.id))
		await _images(20)
		var ok := await _presser("Faire : ")
		await _images(30)
		await _lire("après « Faire »")
		await _panneau_de_preparation(ou)
		Interface.fermer_tout()
		if ok and int(o.step) > avant:
			dire("AU BOUTON · %s" % ou)
			return true
		dire("SANS EFFET · %s" % ou)
	return false


func _fiche() -> String:
	return jeu.hud.lbl_fiche.get_parsed_text().replace("\n", " / ").left(260)


## Cartographie au banc : trois essais, puis valider.
func _panneau_de_preparation(ou: String) -> void:
	if _trouver("Lancer un essai au banc"):
		for k in 3:
			await _presser("Lancer un essai au banc")
			await _images(20)
		await _presser("Valider la cartographie")
		await _images(20)
	elif Interface.panneau_actif():
		await _lire("fenêtre pendant la préparation")
		dire("FENÊTRE pendant %s : %s" % [ou, _boutons_vus()])
	Interface.fermer_tout()
