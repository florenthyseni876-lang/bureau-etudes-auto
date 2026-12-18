extends SuiteTests
## Tests du domaine « atelier » : valeurs identiques à la version web (pièces selon la voiture, devis, factures, paie,
## notes : tests/domaines/atelier_references.json, produit par atelier_references.js depuis le jeu web), chaque modèle de
## travaux, stock et livraisons, scénarios complets en 3D (vidange par les gestes, plaquettes par les panneaux),
## travail automatique, sauvegarde.

const REFERENCES := "res://tests/domaines/atelier_references.json"


func tests() -> Array:
	return [
		["Entrer au garage et lever le pont (E)", _test_pont],
		["Pièces selon la voiture : noms, prix, présence (js/44)", _test_pieces],
		["Devis identiques à MWJ.quote (37 travaux × 5 types × 4 garages)", _test_devis],
		["Factures sur voitures réelles identiques à evalJob", _test_factures],
		["Notes : travail incomplet, pièce inutile, retard", _test_notes],
		["Paie, réputation et expérience identiques à MWJ.done", _test_paie],
		["Chaque modèle de travaux : client, devis, facture", _test_modeles],
		["Stock : prise, commande, livraison le lendemain, capacité", _test_stock],
		["Vidange complète par les gestes, du client au paiement", _test_vidange],
		["Plaquettes avant par les panneaux, du comptoir à la facture", _test_plaquettes],
		["Travail automatique, file d'attente, client impatient", _test_auto],
		["Sauvegarde de l'atelier : ordres, stock, inventaire", _test_sauvegarde],
	]


var _refs := {}


func _ref(cle: String) -> Array:
	if _refs.is_empty():
		_refs = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES))
	return _refs.get(cle, [])


static func _egal(a: float, b: float, tol: float = 0.005) -> bool:
	return absf(a - b) <= tol


func _cap_pont() -> float:
	return float((Garage as Script).get_script_constant_map().get("CAP_PONT", PI))


## Avant de la voiture au cap donné (convention de la physique : (sin cap, cos cap)).
func _avant(cap: float) -> Vector3:
	return Vector3(sin(cap), 0, cos(cap))


# ═══════════ Pont ═══════════

## La voiture entre au garage (pilotée, en ligne droite, le long du cap du pont), s'arrête sur le pont ; le joueur
## descend, vise la commande, appuie sur E ; le pont monte ; on vérifie qu'on passe dessous.
func _test_pont() -> Array:
	var v := jeu.voiture
	var pont := jeu.garage.pont
	var centre := pont.global_position
	var cap := _cap_pont()
	var avant := _avant(cap)
	var depart: Vector3 = jeu.garage.call("approche_pont", 0) if jeu.garage.has_method("approche_pont") else centre - avant * (centre.z + 8.0) / avant.z
	v.placer(Vector3(depart.x, 0, depart.z), cap)
	v.commande_externe = {"gaz": 0.25, "volant": 0.0}
	var t := 0.0
	while (centre - v.position).dot(avant) > 0.45 and t < 20.0:
		v.commande_externe.gaz = 0.25 if v.vitesse_kmh() < 8.0 else 0.0
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {"gaz": -0.5, "volant": 0.0}
	while v.vitesse_kmh() > 0.1 and t < 25.0:
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {}
	await _images(10)
	var ecart := Vector2(v.position.x - centre.x, v.position.z - centre.z)
	if pont.voiture_en_place() != v:
		return [false, "voiture mal placée sur le pont (écart %.2f, %.2f m)" % [ecart.x, ecart.y]]
	await _appuyer("voiture")
	jeu.pieton.placer(pont.commande.global_position + Vector3(0.9, -pont.commande.global_position.y, 0.6), 0.0)
	jeu.pieton.regarder(pont.commande.global_position)
	await _images(3)
	var vise := jeu.interactions.cible != null and jeu.interactions.cible.nom == "pont"
	await _appuyer("interagir")
	var t_montee := 0.0
	while not pont.est_leve() and t_montee < 12.0:
		await _images(1)
		t_montee += 1.0 / 60.0
	var hauteur_voiture := v.position.y
	var lat := Vector3(avant.z, 0, -avant.x)
	var bloque := jeu.pieton.test_move(Transform3D(Basis(), v.position * Vector3(1, 0, 1) + lat * 1.2), -lat * 1.2)
	await _appuyer("interagir")
	var t_descente := 0.0
	await _images(2)
	while pont.en_mouvement() and t_descente < 12.0:
		await _images(1)
		t_descente += 1.0 / 60.0
	await _images(30)
	var ok := vise and pont.hauteur == 0.0 and hauteur_voiture > 1.7 and not bloque and t_montee < 7.0 and absf(v.position.y) < 0.01
	return [ok, "voiture posée à %.2f / %.2f m du centre du pont ; commande visée : %s ; montée à %.2f m en %.1f s ; passage dessous : %s ; redescendue en %.1f s" % [
		ecart.x, ecart.y, "oui" if vise else "non", hauteur_voiture, t_montee, "libre" if not bloque else "bloqué", t_descente]]


# ═══════════ Valeurs de référence (version web) ═══════════

func _test_pieces() -> Array:
	var ecarts: Array[String] = []
	var n := 0
	for r: Dictionary in _ref("noms"):
		n += 1
		var mdl := str(r.mdl)
		var id := str(r.id)
		var nom := PiecesAuto.nom(mdl, id) if PiecesAuto.applique(mdl, id) or id == "huile_boite" else str(Catalogues.piece(id).nom)
		if bool(r.applique) and nom != str(r.nom):
			ecarts.append("%s/%s nom « %s » ≠ « %s »" % [mdl, id, nom, r.nom])
		if not _egal(PiecesAuto.prix(mdl, id), float(r.prix), 0.001) and bool(r.applique):
			ecarts.append("%s/%s prix %.2f ≠ %.2f" % [mdl, id, PiecesAuto.prix(mdl, id), float(r.prix)])
		if PiecesAuto.applique(mdl, id) != bool(r.applique):
			ecarts.append("%s/%s présence %s ≠ %s" % [mdl, id, PiecesAuto.applique(mdl, id), r.applique])
	return [ecarts.is_empty() and n > 300, "%d pièces × voitures comparées (Clio IV, Golf VII, 911, Zoé, 320d, Kangoo, Tiguan) ; écarts : %d%s ; ex. « %s » %s" % [
		n, ecarts.size(), " — " + "; ".join(ecarts.slice(0, 4)) if not ecarts.is_empty() else "", PiecesAuto.nom("clio4", "huile"), Partie.euros(PiecesAuto.prix("clio4", "huile"))]]


func _test_devis() -> Array:
	var ecarts: Array[String] = []
	var n := 0
	for r: Dictionary in _ref("devis"):
		n += 1
		var t := ReglesAtelier.modele_travaux(str(r.tpl))
		var d := ReglesAtelier.devis(t[2], str(r.kind), float(r.taux))
		for k: String in ["pieces", "mo", "mainOeuvre", "facture", "cout"]:
			if not _egal(float(d[k]), float(r[k])):
				ecarts.append("%s/%s/%s %s %.2f ≠ %.2f" % [r.tpl, r.kind, r.zone, k, float(d[k]), float(r[k])])
	var ex := ReglesAtelier.devis(["huile", "filtre_huile"], "citadine", 62.0)
	return [ecarts.is_empty() and n == 740, "%d devis comparés, écarts : %d%s ; vidange d'une citadine au Garage du Coin : %s (pièces %s + main-d'œuvre %s)" % [
		n, ecarts.size(), " — " + "; ".join(ecarts.slice(0, 4)) if not ecarts.is_empty() else "", Partie.euros(ex.facture), Partie.euros(ex.pieces), Partie.euros(ex.mainOeuvre)]]


## Ordre « fabriqué » comme dans atelier_references.js : pièces demandées usées à 80 %, les autres à 20 %, travail fait.
func _ordre_test(tpl: String, mdl: String, zone: String, fp: float, taux: float, opts: Dictionary = {}) -> Dictionary:
	var t := ReglesAtelier.modele_travaux(tpl)
	var parts := {}
	for p: Dictionary in Catalogues.pieces():
		var ok := PiecesAuto.applique(mdl, p.id)
		parts[p.id] = {"u": 20 if ok else 0, "u0": 20 if ok else 0} if ok else {"u": 0, "u0": 0, "na": 1}
	for id: String in t[2]:
		parts[id] = {"u": 80, "u0": 80}
	var done := {}
	for id: String in t[2]:
		if not (opts.get("manque", []) as Array).has(id):
			done[id] = 1
	for id: String in opts.get("inut", []):
		done[id] = 1
	return {"id": "t", "zone": zone, "mdl": mdl, "kind": PiecesAuto.tuple(mdl)[2], "fp": fp, "taux": taux, "ordre": (t[2] as Array).duplicate(),
		"symp": null, "parts": parts, "done": done, "rem": {}, "reemp": {}, "comp": {}, "rend": false, "promis": 1e9, "type": "travaux"}


func _test_factures() -> Array:
	var ecarts: Array[String] = []
	var n := 0
	for r: Dictionary in _ref("factures"):
		n += 1
		var o := _ordre_test(str(r.tpl), str(r.mdl), str(r.zone), float(r.fp), float(r.taux))
		var ev := ReglesAtelier.evaluer(o, {"ot": 0.0})
		for k: String in ["pieces", "mainOeuvre", "facture"]:
			if not _egal(float(ev[k]), float(r[k])):
				ecarts.append("%s/%s/%s %s %.2f ≠ %.2f" % [r.tpl, r.mdl, r.zone, k, float(ev[k]), float(r[k])])
		if int(ev.note) != int(r.note):
			ecarts.append("%s/%s note %d ≠ %d" % [r.tpl, r.mdl, ev.note, r.note])
		for l: Dictionary in r.lignes:
			var trouve := false
			for m: Dictionary in ev.lignes:
				if m.id == l.id:
					trouve = true
					if str(m.nom) != str(l.nom) or not _egal(float(m.prix), float(l.prix)):
						ecarts.append("%s/%s ligne « %s » %.2f ≠ « %s » %.2f" % [r.tpl, r.mdl, m.nom, float(m.prix), l.nom, float(l.prix)])
			if not trouve:
				ecarts.append("%s/%s ligne %s absente" % [r.tpl, r.mdl, l.id])
		for k: String in r.comp:
			if not _egal(float(ev.comp.get(k, 0.0)), float(r.comp[k])):
				ecarts.append("%s/%s expérience %s %s ≠ %s" % [r.tpl, r.mdl, k, ev.comp.get(k, 0), r.comp[k]])
	var ex: Dictionary = _ref("factures")[0]
	return [ecarts.is_empty() and n >= 140, "%d factures (4 garages, voitures réelles) comparées, écarts : %d%s ; ex. vidange %s au %s : %s" % [
		n, ecarts.size(), " — " + "; ".join(ecarts.slice(0, 4)) if not ecarts.is_empty() else "", ex.mdl, ex.zone, Partie.euros(float(ex.facture))]]


func _test_notes() -> Array:
	var ecarts: Array[String] = []
	var bilan: Array[String] = []
	for r: Dictionary in _ref("notes"):
		var o := _ordre_test(str(r.tpl), str(r.mdl), "garage1", 1.0 if PiecesAuto.tuple(str(r.mdl))[2] == "citadine" else 1.2, 62.0, r.opts)
		var ot := 0.0
		if r.opts.has("retardMin"):
			o.promis = 1000.0
			ot = 1000.0 + float(r.opts.retardMin)
		var ev := ReglesAtelier.evaluer(o, {"ot": ot})
		bilan.append("%s %s → %d★" % [r.tpl, JSON.stringify(r.opts), ev.note])
		for k: String in ["note", "facture", "pieces", "mainOeuvre", "retard"]:
			if not _egal(float(ev[k]), float(r[k])):
				ecarts.append("%s %s %s %.2f ≠ %.2f" % [r.tpl, JSON.stringify(r.opts), k, float(ev[k]), float(r[k])])
		for k: String in r.comp:
			if not _egal(float(ev.comp.get(k, 0.0)), float(r.comp[k])):
				ecarts.append("%s expérience %s ≠ %s" % [r.tpl, ev.comp.get(k, 0), r.comp[k]])
	return [ecarts.is_empty(), "%s ; écarts : %s" % [" · ".join(bilan), "aucun" if ecarts.is_empty() else "; ".join(ecarts)]]


## Paie réelle par l'atelier : un client arrive (voiture du catalogue), le travail est fait, la voiture est rendue.
func _test_paie() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	var ecarts: Array[String] = []
	var bilan: Array[String] = []
	for r: Dictionary in _ref("paies"):
		a.reputation = 10.0
		a.xp = {}
		a.stats.rendues = 5
		var o := a.faire_venir_client(true, {"tpl": r.tpl, "mdl": r.mdl, "rend": false})
		a.accepter(o)
		for id: String in o.ordre:
			o.done[id] = 1
		o.promis = 1e9
		var argent0 := Partie.argent
		var job := a.rendre(o)
		if job.is_empty():
			ecarts.append("%s : la voiture n'a pas pu être rendue (%s)" % [r.tpl, a.pret_a_rendre(o)])
			continue
		var gain := Partie.argent - argent0
		bilan.append("%s %s : %s" % [r.tpl, r.mdl, Partie.euros(gain)])
		for k: String in ["facture", "mainOeuvre", "pay", "pourboire", "note", "rep"]:
			if not _egal(float(job[k]), float(r[k])):
				ecarts.append("%s %s %.2f ≠ %.2f" % [r.tpl, k, float(job[k]), float(r[k])])
		if not _egal(gain, float(r.gain)) or not _egal(a.reputation, 10.0 + float(r.rep)):
			ecarts.append("%s gain %.2f ≠ %.2f ou réputation %.1f" % [r.tpl, gain, float(r.gain), a.reputation])
		for k: String in r.xp:
			if not _egal(float(a.xp.get(k, 0.0)), float(r.xp[k])):
				ecarts.append("%s expérience %s : %s ≠ %s" % [r.tpl, k, a.xp.get(k, 0), r.xp[k]])
		Interface.fermer_tout()
		await _images(2)
	return [ecarts.is_empty() and bilan.size() == 6, "mécanicien du Garage du Coin (55 %%) : %s ; écarts : %s" % [" · ".join(bilan), "aucun" if ecarts.is_empty() else "; ".join(ecarts)]]


## Chaque modèle de travaux : un client arrive pour ce travail ; sur une voiture générique (prix de base), la facture
## du travail complet égale le devis MWJ.quote ; sur sa voiture réelle, le devis du comptoir égale la facture.
func _test_modeles() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	var ecarts: Array[String] = []
	var n := 0
	for t: Array in Catalogues.modeles_travaux():
		var o := a.faire_venir_client(true, {"tpl": t[0]})
		if o.is_empty() or o.ordre != t[2] or a.voiture_de(o) == null:
			ecarts.append("%s : pas de client" % t[0])
			continue
		n += 1
		var q := ReglesAtelier.devis(t[2], str(o.kind), float(o.taux))
		var generique := o.duplicate(true)
		generique.mdl = ""
		for id: String in t[2]:
			generique.done[id] = 1
			generique.parts[id].u0 = 80
		generique.promis = 1e9
		var ev := ReglesAtelier.evaluer(generique, {"ot": 0.0})
		if not _egal(float(ev.facture), float(q.facture)) or not _egal(float(ev.mainOeuvre), float(q.mainOeuvre)):
			ecarts.append("%s : facture %.2f ≠ devis %.2f" % [t[0], float(ev.facture), float(q.facture)])
		var reel := o.duplicate(true)
		for id: String in t[2]:
			reel.done[id] = 1
			reel.parts[id].u0 = 80
		reel.promis = 1e9
		var d := ReglesAtelier.devis_ordre(o)
		var ev2 := ReglesAtelier.evaluer(reel, {"ot": 0.0})
		if not _egal(float(d.facture), float(ev2.facture)):
			ecarts.append("%s : devis du comptoir %.2f ≠ facture %.2f" % [t[0], float(d.facture), float(ev2.facture)])
		a._faire_partir(o)
		a._fin_client(o)
	return [ecarts.is_empty() and n == Catalogues.modeles_travaux().size(), "%d modèles de travaux : un client arrive pour chacun ; facture = devis MWJ.quote ; devis du comptoir = facture sur la voiture réelle ; écarts : %s" % [
		n, "aucun" if ecarts.is_empty() else "; ".join(ecarts.slice(0, 5))]]


func _test_stock() -> Array:
	var s := StockAtelier.new()
	var z := "garage1"
	var total0 := s.total(z)
	var huile0 := s.qte(z, "huile")
	var pris := s.prendre(z, "huile") and s.qte(z, "huile") == huile0 - 1
	var rare0 := s.qte(z, "courroie_dist")
	var t := 1.0 * 1440.0 + 600.0          # jour 1, 10 h
	var r := s.commander(z, {"courroie_dist": 2}, "next", "emp", t)
	var due_ok: bool = r.ok and int(r.ord.due) == 2 * 1440 + 540
	var avant := s.livrer(2.0 * 1440.0 + 539.0).is_empty() and s.qte(z, "courroie_dist") == rare0
	var livre := s.livrer(2.0 * 1440.0 + 540.0).size() == 1 and s.qte(z, "courroie_dist") == rare0 + 2
	var express := s.commander(z, {"bougies": 1}, "express", "biz", t, func() -> float: return 1000.0, func(_m: float, _x: String) -> void: pass)
	var express_ok: bool = express.ok and int(express.ord.due) == int(t) + 90 and _egal(float(express.ord.cout), ReglesAtelier.r2(StockAtelier.prix_web("bougies") + 18.0))
	var trop := s.commander(z, {"pneus": 200}, "next", "emp", t)
	var cap_ok: bool = not trop.ok and str(trop.why).contains("place")
	for i in 3:
		s.prendre(z, "filtre_huile")
	var reappro := s.reapprovisionner(z)
	var ok := total0 > 0 and total0 <= s.capacite(z) and pris and due_ok and avant and livre and express_ok and cap_ok and s.qte(z, "filtre_huile") == 3 and reappro >= 4
	return [ok, "Garage du Coin : %d/%d pièces au départ ; prise à l'étagère : %s ; commande employeur livrée demain à 9 h : %s (rien avant : %s, livrée : %s) ; express %s : %s ; commande trop grosse refusée (« %s ») ; réapprovisionnement du matin : %d pièces" % [
		total0, s.capacite(z), pris, due_ok, avant, livre, Partie.euros(float(express.get("ord", {}).get("cout", 0.0))), express_ok, trop.get("why", ""), reappro]]


# ═══════════ Scénarios complets en 3D ═══════════

## Conduit la voiture du client de la cour jusqu'au centre du pont.
func _vers_pont(vc: Voiture) -> void:
	var pont := jeu.garage.pont
	var c := pont.global_position
	var chemin: Array[Vector3] = []
	if jeu.garage.has_method("chemin_vers_pont"):
		chemin.assign(jeu.garage.call("chemin_vers_pont", 0))
	else:
		chemin = [Vector3(c.x + 1.2, 0, -17.0), Vector3(c.x, 0, c.z + 3.0), Vector3(c.x, 0, c.z + 0.1)]
	await _conduire(vc, chemin)
	await _images(20)


## Ramène la voiture du pont dans la cour en marche arrière, puis descend.
func _vers_cour(vc: Voiture) -> void:
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	var cour: Rect2 = jeu.atelier.garages["garage1"].cour
	vc.commande_externe = {"gaz": -0.5, "volant": 0.0}
	var t := 0.0
	while not cour.grow(-0.8).has_point(Vector2(vc.position.x, vc.position.z)) and t < 20.0:
		await _images(1)
		t += 1.0 / 60.0
	vc.commande_externe = {"gaz": 0.6, "volant": 0.0}
	await _images(40)
	vc.commande_externe = {}
	await _images(20)
	await _appuyer("voiture")


func _panneau() -> Panneau:
	return Interface.panneau_actif() as Panneau


func _test_vidange() -> Array:
	var a := jeu.atelier
	var g := jeu.garage
	var j: Array[String] = []
	var argent0 := Partie.argent
	# 1. le premier client arrive en voiture (pilote automatique), se gare, va au comptoir : une vidange
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("voiture")
	var o := a.faire_venir_client()
	var t := 0.0
	while o.etat != "accueil" and t < 60.0:
		await _images(1)
		t += 1.0 / 60.0
	if o.etat != "accueil" or o.nom != "Vidange":
		return [false, "le client n'est pas arrivé (état %s, travail %s)" % [o.etat, o.nom]]
	var arrivee := "%s garé dans la cour en %.0f s" % [o.client, t]
	while a.client.en_marche() and t < 90.0:
		await _images(1)
		t += 1.0 / 60.0
	var vc := a.voiture_de(o)
	# 2. comptoir : le devis, accepter
	if not await _geste(g.comptoir, "atelier:garage1:comptoir", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "comptoir : " + "; ".join(j)]
	var devis := ReglesAtelier.devis_ordre(o)
	if _panneau() == null or not _panneau().appuyer("Accepter le travail"):
		return [false, "pas de bouton « Accepter le travail » au comptoir"]
	await _images(2)
	if o.etat != "travail":
		return [false, "le travail n'a pas été accepté"]
	# 3. étagère : prendre les pièces des ordres en cours (huile et filtre)
	if not await _geste(g.etagere, "atelier:garage1:etagere", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "étagère : " + "; ".join(j)]
	var huile0 := a.stock.qte("garage1", "huile")
	_panneau().choisir_onglet(0)
	if not _panneau().appuyer("Prendre les pièces des ordres en cours"):
		return [false, "pas de bouton « Prendre les pièces des ordres en cours »"]
	await _images(3)
	Interface.fermer_tout()
	await _images(3)
	if not a.e.fournitures or a.stock.qte("garage1", "huile") != huile0 - 1:
		return [false, "fournitures non prises (stock huile %d → %d)" % [huile0, a.stock.qte("garage1", "huile")]]
	# 4. monter dans la voiture du client et la conduire sur le pont
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	if jeu.voiture_conduite != vc:
		return [false, "impossible de monter dans la voiture du client"]
	await _vers_pont(vc)
	if g.pont.voiture_en_place() != vc:
		return [false, "voiture du client mal placée sur le pont"]
	await _appuyer("voiture")
	# 5. lever le pont
	if not await _geste(g.pont.commande, "pont", 0.0, j, Vector3(1, 0, 0.6)):
		return [false, "pont : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	var gv: GestesVidange = a.gestes_de(o)
	var pref := "vidange:%s:" % o.id
	# 6. bac : le prendre, le poser sous le carter
	if not await _geste(g.rangement_bac, pref + "bac_prendre", 0.0, j, Vector3(1, 0, 0)):
		return [false, "bac : " + "; ".join(j)]
	if not await _geste(gv.point("sous_carter"), pref + "bac_poser", 0.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bac : " + "; ".join(j)]
	# 7. bouchon (2 s), l'huile coule ; filtre (dévisser 1,8 s, huiler 0,7 s, visser 1,3 s)
	if not await _geste(gv.point("vidange"), pref + "bouchon", 2.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bouchon : " + "; ".join(j)]
	for geste: float in [1.8, 0.7, 1.3]:
		if not await _geste(gv.point("filtre"), pref + "filtre", geste, j, Vector3(-1, 0, 0.3), 1.0):
			return [false, "filtre : " + "; ".join(j)]
	t = 0.0
	while a.e.coule and t < 15.0:
		await _images(1)
		t += 1.0 / 60.0
	if not await _geste(gv.point("vidange"), pref + "bouchon", 1.6, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "bouchon (remontage) : " + "; ".join(j)]
	if not await _geste(gv.point("sous_carter"), pref + "bac_poser", 0.0, j, Vector3(1, 0, 0.3), 1.0):
		return [false, "retrait du bac : " + "; ".join(j)]
	# 8. baisser le pont, ouvrir le capot (point de l'atelier), remplir, jauge, refermer
	if not await _geste(g.pont.commande, "pont", 0.0, j, Vector3(1, 0, 0.6)):
		return [false, "pont (baisser) : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	var pc: Node3D = vc.carrosserie.suspendu.get_node("PointAtelier_capot")
	if not await _geste(pc, "atelier:%s:capot" % o.id, 0.0, j, _avant(vc.physique.ry), 1.4):
		return [false, "capot : " + "; ".join(j)]
	await _images(60)
	var dirc := _avant(vc.physique.ry)
	var pr := gv.point("remplissage")
	if not await _geste(pr, pref + "remplissage", 0.5, j, dirc + Vector3(0.3, 0, 0), 0.9):
		return [false, "bouchon de remplissage : " + "; ".join(j)]
	await _viser(pr, 0.9, dirc + Vector3(0.3, 0, 0))
	if _nom_cible() != pref + "verser":
		return [false, "on ne peut pas verser (cible %s)" % _nom_cible()]
	Input.action_press("interagir")
	t = 0.0
	while float(a.e.verse) < a.capacite and t < 15.0:
		await _images(1)
		t += 1.0 / 60.0
	Input.action_release("interagir")
	await _images(3)
	var verse := float(a.e.verse)
	if not await _geste(gv.point("jauge"), pref + "jauge", 0.0, j, dirc + Vector3(-0.3, 0, 0), 0.9):
		return [false, "jauge : " + "; ".join(j)]
	if not await _geste(pr, pref + "remplissage", 0.5, j, dirc + Vector3(0.3, 0, 0), 0.9):
		return [false, "refermer le remplissage : " + "; ".join(j)]
	# fermer le capot par le panneau du capot
	if not await _geste(pc, "atelier:%s:capot" % o.id, 0.0, j, dirc, 1.4):
		return [false, "panneau du capot : " + "; ".join(j)]
	if _panneau() == null or not _panneau().appuyer("Fermer le capot"):
		return [false, "pas de bouton « Fermer le capot »"]
	await _images(2)
	Interface.fermer_tout()
	# 9. ramener la voiture dans la cour, rendre au comptoir et encaisser
	await _vers_cour(vc)
	var raison := a.pret_a_rendre(o)
	if raison != "":
		return [false, "voiture pas prête : %s" % raison]
	if not await _geste(g.comptoir, "atelier:garage1:comptoir", 0.0, j, Vector3(0, 0, 1), 1.0):
		return [false, "comptoir (rendre) : " + "; ".join(j)]
	if not _panneau().appuyer("Rendre la voiture"):
		return [false, "pas de bouton « Rendre la voiture »"]
	await _images(2)
	var ev := a.evaluer(o)
	if not _panneau().appuyer("Rendre les clés"):
		return [false, "pas de bouton « Rendre les clés » (%s)" % _panneau().titre]
	await _images(2)
	var gain := Partie.argent - argent0
	var job: Dictionary = a.hist[0] if not a.hist.is_empty() else {}
	var ok: bool = gain > 19.0 and o.etat == "depart" and int(ev.note) == 5 and _egal(float(ev.facture), float(devis.facture)) and _panneau() != null and _panneau().titre == "Voiture rendue"
	return [ok, "%s ; devis %s accepté au comptoir ; huile et filtre pris au stock ; pont levé ; vidange, filtre, bouchon ; %s l versés (capacité %s l) ; jauge lue ; voiture rendue : facture %s, %d★, +%s (part 55 %% de %s + pourboire)" % [
		arrivee, Partie.euros(devis.facture), String.num(verse, 2), String.num(a.capacite if a.gestes_de(o) else verse, 2), Partie.euros(ev.facture), ev.note, Partie.euros(gain), Partie.euros(ev.mainOeuvre)]]


## Plaquettes avant d'une Peugeot 208 entièrement par les panneaux (menus de js/41) : facture et paie de la référence web.
func _test_plaquettes() -> Array:
	var a := jeu.atelier
	var g := jeu.garage
	var j: Array[String] = []
	a.stats.rendues = 5
	a.xp = {"freinage": 60.0}           # niveau 2 en freinage (plaquettes : niveau 2)
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("voiture")
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "p208", "rend": false})
	await _images(2)
	var cl := a.client
	cl.global_position = g.place_client
	cl.chemin.clear()
	await _images(2)
	var argent0 := Partie.argent
	# comptoir → accepter ; étagère → plaquettes
	if not await _geste(g.comptoir, "atelier:garage1:comptoir", 0.0, j, Vector3(0, 0, 1), 1.0) or not _panneau().appuyer("Accepter le travail"):
		return [false, "comptoir : " + "; ".join(j)]
	await _images(2)
	if not await _geste(g.etagere, "atelier:garage1:etagere", 0.0, j, Vector3(0, 0, 1), 1.0) or not _panneau().appuyer("Prendre les pièces des ordres en cours"):
		return [false, "étagère : " + "; ".join(j)]
	await _images(2)
	Interface.fermer_tout()
	# voiture sur le pont, pont levé par le panneau de la roue
	var vc := a.voiture_de(o)
	jeu.pieton.placer(vc.global_position + vc.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	await _vers_pont(vc)
	await _appuyer("voiture")
	var roue: Node3D = vc.carrosserie.get_node("PointAtelier_roue_av")
	var cote := vc.global_transform.basis.x
	if not await _geste(roue, "atelier:%s:roue_av" % o.id, 0.0, j, cote, 1.3) or not _panneau().appuyer("Lever le pont"):
		return [false, "lever le pont par le panneau : " + "; ".join(j)]
	await _images(int(6.0 * 60))
	if not a.leve(o):
		return [false, "le pont n'est pas levé"]
	# panneau des roues avant (la roue est maintenant en hauteur) : déposer, démonter, monter, reposer
	var etapes := ["Déposer les roues avant", "Démonter", "Monter la pièce neuve", "Reposer les roues avant", "Baisser le pont"]
	for b: String in etapes:
		Interface.fermer_tout()
		PanneauxAtelier.point(a, o, "av")
		await _images(1)
		if not _panneau().appuyer(b):
			return [false, "bouton « %s » absent ou inactif (%s)" % [b, a.raison_geste(o, "plaq_av")]]
		await _images(2)
	Interface.fermer_tout()
	await _images(int(6.0 * 60))
	if not o.done.has("plaq_av"):
		return [false, "plaquettes non montées"]
	await _vers_cour(vc)
	PanneauxAtelier.rendre(a, o)
	await _images(1)
	if not _panneau().appuyer("Rendre les clés"):
		return [false, "rendre : %s" % a.pret_a_rendre(o)]
	await _images(2)
	var ref: Dictionary = {}
	for r: Dictionary in _ref("paies"):
		if r.tpl == "plaq_av":
			ref = r
	var h: Dictionary = a.hist[0]
	var gain := Partie.argent - argent0
	var ok: bool = _egal(float(h.facture), float(ref.facture)) and _egal(gain, float(ref.gain)) and int(h.note) == 5
	return [ok, "Peugeot 208 : comptoir, étagère, pont levé par le panneau, roues déposées, plaquettes démontées puis montées, roues reposées, pont baissé ; facture %s (web %s), gain %s (web %s), %d★ ; horloge +%d min de gestes" % [
		Partie.euros(float(h.facture)), Partie.euros(float(ref.facture)), Partie.euros(gain), Partie.euros(float(ref.gain)), int(h.note), int(Partie.minute - 600.0)]]


func _test_auto() -> Array:
	var a := jeu.atelier
	a.stats.rendues = 5
	# pas encore débloqué au niveau 1
	var o := a.faire_venir_client(true, {"tpl": "filtres"})
	var refus := a.travail_auto(o, true)
	var bloque: bool = refus.contains("niveau 2") and o.etat != "depart"
	# niveau 2 en entretien : le mécanicien fait tout et rend la voiture ; expérience divisée par deux
	a.xp = {"entretien": 60.0}
	var argent0 := Partie.argent
	var xp0 := float(a.xp.entretien)
	var r := a.travail_auto(o, true)
	var fait: bool = r == "" and o.etat == "depart"
	var h: Dictionary = a.hist[0] if not a.hist.is_empty() else {}
	var xp_gagne := float(a.xp.entretien) - xp0
	var ev_main := ReglesAtelier.evaluer(_ordre_test("filtres", str(o.mdl), "garage1", float(o.fp), 62.0), {"ot": 0.0})
	var moitie := _egal(xp_gagne, float(ev_main.comp.entretien) * 0.5, 1.0)
	await _images(5)
	# pièce manquante : commandée, la voiture attend sa livraison
	while a.stock.qte("garage1", "batterie") > 0:
		a.stock.prendre("garage1", "batterie")
	a.xp["electricite"] = 60.0
	var o2 := a.faire_venir_client(true, {"tpl": "batterie"})
	var r2 := a.travail_auto(o2, true)
	var attend := r2.contains("commandée") or r2.contains("livraison")
	# file d'attente : plus de place → le client patiente, puis repart (réputation −1)
	a.arrivees_automatiques = true
	a.reputation = 20.0
	a.file.clear()
	a.file.append({"client": "Mme Test", "ot": a.t_ouvert() - ReglesAtelier.PATIENCE - 1.0, "zone": "garage1"})
	a._minute()
	var parti := a.file.is_empty() and _egal(a.reputation, 19.0)
	a.arrivees_automatiques = false
	var ok: bool = bloque and fait and moitie and attend and parti and Partie.argent > argent0
	return [ok, "niveau 1 : refusé (« %s ») ; entretien 2 : filtres faits et voiture rendue, %s, +%s, expérience +%d (moitié de %d) ; batterie en rupture : « %s » ; client de la file reparti au bout de 7 h, réputation 20 → %s" % [
		refus.left(60), "%d★" % int(h.get("note", 0)), Partie.euros(Partie.argent - argent0), int(xp_gagne), int(ev_main.comp.entretien), r2.left(70), String.num(a.reputation, 1)]]


func _test_sauvegarde() -> Array:
	var fichier := "user://test_sauvegarde_atelier.json"
	var a := jeu.atelier
	a.gestes_detailles = false
	var o := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "golf7"})
	a.accepter(o)
	a.xp = {"freinage": 260.0}
	a.reputation = 33.5
	a.stock.prendre("garage1", "huile", 2)
	a.stock.commander("garage1", {"disq_av": 1}, "next", "emp", a.t_abs())
	a.inventaire.ajouter({"k": "neuve", "id": "plaq_av", "src": "etagere", "lieu": "garage1"})
	o.st.capot = 1
	o.insp["plaq_av"] = 1
	var huile := a.stock.qte("garage1", "huile")
	Sauvegarde.sauvegarder(fichier)
	await _nouveau_jeu()
	Sauvegarde.charger(fichier)
	await _images(5)
	var a2 := jeu.atelier
	var o2 := a2.ordre_courant()
	var ok: bool = not o2.is_empty() and o2.id == o.id and o2.etat == "travail" and a2.voiture_de(o2) != null and int(o2.st.capot) == 1 \
		and o2.insp.has("plaq_av") and a2.niveau("freinage") == 3 and _egal(a2.reputation, 33.5) and a2.stock.qte("garage1", "huile") == huile \
		and a2.stock.en_commande("garage1", "disq_av") == 1 and a2.inventaire.nombre("neuve", "plaq_av") == 1 and o2.mdl == "golf7"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier))
	return [ok, "ordre %s relu (%s, %s, capot ouvert : %s) ; voiture remise en scène : %s ; freinage niveau %d ; réputation %s ; stock d'huile %d ; commande en cours : %d ; inventaire : %d plaquettes" % [
		o2.get("id", "?"), o2.get("nom", "?"), o2.get("marque", "") + " " + str(o2.get("modele", "")), int(o2.get("st", {}).get("capot", 0)) == 1, a2.voiture_de(o2) != null,
		a2.niveau("freinage"), String.num(a2.reputation, 1), a2.stock.qte("garage1", "huile"), a2.stock.en_commande("garage1", "disq_av"), a2.inventaire.nombre("neuve", "plaq_av")]]
