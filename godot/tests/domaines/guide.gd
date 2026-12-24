extends SuiteTests
## Tests du domaine « guide » : le guide du mécanicien (scripts/atelier/guide_atelier.gd, guide_travaux.gd) dit les vrais gestes.


func _nouveau_jeu() -> void:
	await super._nouveau_jeu()
	(jeu.get_meta("carriere") as Carriere).embaucher("meca")


func tests() -> Array:
	return [
		["Le pas à pas de chaque travail dit les vrais gestes, comparés à ceux du mécanicien", _test_guide_gestes],
		["Pas à pas ouvert depuis chaque niveau, diagnostic, métier, retour au même onglet", _test_guide_pages],
	]


## Tests du domaine « atelier » : valeurs identiques à la version web (pièces selon la voiture, devis, factures, paie,
## notes : tests/domaines/atelier_references.json, produit par atelier_references.js depuis le jeu web), chaque modèle de
## travaux, stock et livraisons, scénarios complets en 3D (vidange par les gestes, plaquettes par les panneaux),
## travail automatique, sauvegarde.

const REFERENCES := "res://tests/domaines/atelier_references.json"



## Chaque test commence employé comme mécanicien au Garage du Coin (le lot carrière démarre sans emploi, comme le web).
func _nouveau_jeu() -> void:
	await super._nouveau_jeu()
	if jeu.has_meta("carriere"):
		(jeu.get_meta("carriere") as Carriere).embaucher("meca")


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
		["Travail automatique : anciennes pièces rendues au client, pièces neuves montées", _test_auto_pieces_rendues],
		["Travail automatique continu : gestes un par un, voitures à la suite, livraison attendue, J arrête", _test_auto_continu],
		["Travail automatique d'une voiture : gestes montrés, voiture laissée à rendre ; s'éloigner l'arrête", _test_auto_une],
		["Sauvegarde de l'atelier : ordres, stock, inventaire", _test_sauvegarde],
		["Diagnostic, valise, magasin, outils, ferraille (scénario web 12)", _test_scenario_12],
		["Stock par les panneaux : étagère, ordinateur, patron, livraison (scénario web 43)", _test_scenario_43],
		["Site de commande : courantes et rares, +1, +5, −1, vider le panier, sans perdre sa place", _test_catalogue],
		["Les garages de la ville : clientèle, taux, stock et paie par zone", _test_garages],
		["Garage du Coin à sa place web : deux ponts", _test_deux_ponts],
		["Touches H (guide) et J (travail automatique), à pied", _test_touches],
		["Revente des pièces usagées : ferraille, occasion, remise en état = web ; vente au marché", _test_occasion],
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


## Tests du domaine « atelier » : valeurs identiques à la version web (pièces selon la voiture, devis, factures, paie,
## notes : tests/domaines/atelier_references.json, produit par atelier_references.js depuis le jeu web), chaque modèle de
## travaux, stock et livraisons, scénarios complets en 3D (vidange par les gestes, plaquettes par les panneaux),
## travail automatique, sauvegarde.

const REFERENCES := "res://tests/domaines/atelier_references.json"



## Chaque test commence employé comme mécanicien au Garage du Coin (le lot carrière démarre sans emploi, comme le web).
func _nouveau_jeu() -> void:
	await super._nouveau_jeu()
	if jeu.has_meta("carriere"):
		(jeu.get_meta("carriere") as Carriere).embaucher("meca")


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
		["Travail automatique : anciennes pièces rendues au client, pièces neuves montées", _test_auto_pieces_rendues],
		["Travail automatique continu : gestes un par un, voitures à la suite, livraison attendue, J arrête", _test_auto_continu],
		["Travail automatique d'une voiture : gestes montrés, voiture laissée à rendre ; s'éloigner l'arrête", _test_auto_une],
		["Sauvegarde de l'atelier : ordres, stock, inventaire", _test_sauvegarde],
		["Diagnostic, valise, magasin, outils, ferraille (scénario web 12)", _test_scenario_12],
		["Stock par les panneaux : étagère, ordinateur, patron, livraison (scénario web 43)", _test_scenario_43],
		["Site de commande : courantes et rares, +1, +5, −1, vider le panier, sans perdre sa place", _test_catalogue],
		["Les garages de la ville : clientèle, taux, stock et paie par zone", _test_garages],
		["Garage du Coin à sa place web : deux ponts", _test_deux_ponts],
		["Touches H (guide) et J (travail automatique), à pied", _test_touches],
		["Revente des pièces usagées : ferraille, occasion, remise en état = web ; vente au marché", _test_occasion],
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
	Outillage.de(jeu).pris.assign(Outillage.NOMS.keys())      # la servante a ses propres tests (outillage)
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
	a.familles_gestes.erase(GestesFreins)   # ce scénario fait les plaquettes aux boutons du panneau (sans les gestes du lot 4b)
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


## Emploi du catalogue (emplois.json) au format de Atelier.employeur().
func _emploi(id: String) -> Dictionary:
	var m := Catalogues.emploi(id)
	return {"id": id, "nom": str(m.nom), "lieu": str(m.lieu), "zone": m.zone, "part": float(m.part), "paie": str(m.paie),
		"niveauxAutorises": int(m.niv), "net": bool(m.get("net", false))}


## Scénario web 12 (suite) : une panne de feu arrière, réparée d'abord avec la mauvaise pièce (le client ne paie rien,
## 1★), puis avec la bonne ; valise (batterie faible) ; achat au magasin, outil, ferraille.
func _test_scenario_12() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	a.stats.rendues = 5
	Partie.argent = 1000.0
	var o := a.faire_venir_client(true, {"symp": "feu", "rend": false})
	a.accepter(o)
	a.inventaire.objets.clear()
	a.inventaire.ajouter({"k": "neuve", "id": "essuie", "src": "etagere"})
	a.inventaire.ajouter({"k": "neuve", "id": "ampoules", "src": "etagere"})
	var panneau := PanneauxAtelier.point(a, o, "cabine")
	var cabine_ok := panneau.titre.begins_with("Habitacle")
	Interface.fermer_tout()
	var r1 := a.demonter(o, "essuie") + a.monter(o, "essuie")
	var ev1 := a.evaluer(o)
	PanneauxAtelier.rendre(a, o)
	var avertit := false
	for b: Button in _panneau().boutons():
		avertit = avertit or b.text == "Rendre les clés"
	var texte := ""
	for n: Node in _panneau().find_children("*", "RichTextLabel", true, false):
		texte += (n as RichTextLabel).get_parsed_text()
	Interface.fermer_tout()
	var mauvais: bool = r1 == "" and ev1.nonResolu and int(ev1.note) == 1 and float(ev1.facture) == 0.0 and texte.contains("n'est pas réparée")
	var r2 := a.demonter(o, "ampoules") + a.monter(o, "ampoules")
	var job := a.rendre(o)
	var bon: bool = r2 == "" and bool(job.get("resolu", false)) and int(job.get("note", 0)) >= 3 and float(job.competences.get("diagnostic", 0.0)) > 0.0
	# valise de diagnostic : à acheter, électricité niveau 2
	var o2 := a.faire_venir_client(true, {"symp": "sifflet"} if not ReglesAtelier.symptome("sifflet").is_empty() else {"tpl": "cr_acc"})
	a.accepter(o2)
	var sans_valise := a.lire_valise(o2)
	var argent0 := Partie.argent
	var achat_valise := a.acheter_outil("valise")
	a.xp["electricite"] = 60.0
	o2.parts.courroie_acc.u = 30
	o2.parts.batterie.u = 90
	var lu := a.lire_valise(o2)
	var batterie_faible: bool = lu == "" and (o2.codes as Array).any(func(t: String) -> bool: return t.contains("batterie faible"))
	var valise_ok: bool = sans_valise.contains("valise") and achat_valise == "" and _egal(argent0 - Partie.argent, 220.0) and batterie_faible
	# magasin et outils
	var m0 := Partie.argent
	var achat := a.acheter_piece("disq_av")
	var magasin_ok: bool = achat == "" and _egal(m0 - Partie.argent, 110.0) and a.inventaire.trouver("neuve", "disq_av") >= 0
	var dyn := a.acheter_outil("cle_dyn") == "" and a.inventaire.a_outil("cle_dyn")
	# ferraille : les pièces usagées déposées
	a.inventaire.ajouter({"k": "usagee", "id": "disq_av", "u": 85, "job": "ancien"})
	var f0 := Partie.argent
	var gain := a.vendre_ferraille()
	var ferraille_ok := gain > 0.0 and _egal(Partie.argent - f0, gain) and a.inventaire.nombre("usagee") == 0
	# carnet
	var carnet := PanneauxAtelier.carnet(a)
	var carnet_ok := carnet.nombre_onglets() == 3
	Interface.fermer_tout()
	var ok := cabine_ok and mauvais and not avertit == false and bon and valise_ok and magasin_ok and dyn and ferraille_ok and carnet_ok
	return [ok, "feu arrière : essuie-glaces changés à la place → « %s », %d★, facture %s ; ampoule changée → résolu, %d★, diagnostic +%d ; valise refusée sans l'outil, achetée 220 € : %s ; disques achetés 110 € : %s ; clé dynamométrique : %s ; ferraille %s ; carnet : %d onglets" % [
		"panne non réparée" if mauvais else "?", int(ev1.note), Partie.euros(float(ev1.facture)), int(job.get("note", 0)), int(job.get("competences", {}).get("diagnostic", 0)),
		" · ".join(o2.codes) if o2.codes is Array else "-", magasin_ok, dyn, Partie.euros(gain), carnet.nombre_onglets()]]


func _test_scenario_43() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	var z := "garage1"
	a.inventaire.objets.clear()
	# 1. étagère : quantités, « Prendre » retire du stock ; en rupture, le bouton est grisé
	var q0 := a.stock.qte(z, "huile")
	var p := PanneauxAtelier.etagere(a, z)
	p.choisir_onglet(1)
	var pris := p.appuyer("Prendre") and a.stock.qte(z, "huile") == q0 - 1 and a.inventaire.trouver("neuve", "huile") >= 0
	Interface.fermer_tout()
	a.stock.prendre(z, "huile", a.stock.qte(z, "huile"))
	p = PanneauxAtelier.etagere(a, z)
	p.choisir_onglet(1)
	await _images(1)
	var rupture := false
	for b: Button in p.boutons():
		if b.text == "En rupture":
			rupture = b.disabled
			break
	Interface.fermer_tout()
	# 2. ordinateur : l'employeur paie, livraison demain à 9 h
	var argent0 := Partie.argent
	p = PanneauxAtelier.ordinateur(a, z, {"embrayage": 1}, "next")
	var commande := p.appuyer("Commander")
	Interface.fermer_tout()
	var cmds := a.stock.commandes(z)
	var emp_ok: bool = commande and cmds.size() == 1 and int(cmds[0].items.embrayage) == 1 and float(cmds[0].cout) == 0.0 \
		and StockAtelier.texte_echeance(int(cmds[0].due), a.t_abs()).begins_with("demain à 9 h") and Partie.argent == argent0
	var e0 := a.stock.qte(z, "embrayage")
	a.stock.livrer(float(cmds[0].due))
	var livre := a.stock.qte(z, "embrayage") == e0 + 1 and a.stock.commandes(z).is_empty()
	# 3. patron : le compte du garage paie, express possible
	a.fournisseur_employeur = func() -> Dictionary: return _emploi("patron")
	Partie.argent = 5000.0
	var r := a.commander(z, {"huile": 2}, "express")
	var patron_ok: bool = r.ok and r.ord.mode == "express" and float(r.ord.cout) > 18.0 and _egal(5000.0 - Partie.argent, float(r.ord.cout))
	# 4. ce qu'on achète au magasin se range au stock
	var fa := a.stock.qte(z, "filtre_air")
	a.inventaire.ajouter({"k": "neuve", "id": "filtre_air", "src": "achat", "paye": 18.0})
	p = PanneauxAtelier.etagere(a, z)
	var range_ok := p.appuyer("Ranger mes pièces achetées (1)") and a.stock.qte(z, "filtre_air") == fa + 1
	Interface.fermer_tout()
	# 5. travail automatique : la pièce manquante est commandée à l'arrivée, la voiture attend sa livraison
	a.fournisseur_employeur = Callable()
	for c: Dictionary in a.stock.cmd.duplicate():
		a.stock.cmd.erase(c)
	a.stock.prendre(z, "embrayage", a.stock.qte(z, "embrayage"))
	a.xp["transmission"] = 5000.0
	a.inventaire.outils["cle_dyn"] = 1
	var o := a.faire_venir_client(true, {"travaux": ["embrayage"], "mdl": "clio4"})
	var commande_arrivee := a.stock.en_commande(z, "embrayage") == 1
	var r1 := a.travail_auto(o, false)
	var attend: bool = r1.contains("livraison") and not o.done.has("embrayage") and int(o.get("attendLivraison", -1)) > 0
	a.stock.livrer(float(a.stock.commandes(z)[0].due) if not a.stock.commandes(z).is_empty() else a.t_abs())
	var r2 := a.travail_auto(o, false)
	var fait: bool = r2 == "" and o.done.has("embrayage")
	var ok: bool = pris and rupture and emp_ok and livre and patron_ok and range_ok and commande_arrivee and attend and fait
	return [ok, "étagère : prendre retire du stock (%s), rupture grisée (%s) ; ordinateur : embrayage commandé par l'employeur, gratuit, demain à 9 h (%s), livré au stock (%s) ; patron : express %s payé par le compte (%s) ; achat rangé au stock (%s) ; travail auto : embrayage commandé à l'arrivée (%s), voiture en attente (« %s »), fait après la livraison (%s)" % [
		pris, rupture, emp_ok, livre, Partie.euros(float(r.get("ord", {}).get("cout", 0.0))), patron_ok, range_ok, commande_arrivee, r1.left(60), fait]]


## Tous les garages de la ville (lot monde, Garage.par_zone) sont enregistrés dans l'atelier. Employé dans chacun, un
## client y arrive avec la clientèle (js/41 MODELS, Garage du Coin par défaut), le taux horaire et le stock de ce garage ;
## chez Ventoux, la paie est de 50 % de la main-d'œuvre.
func _test_garages() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	a.xp = {"entretien": 2000.0, "freinage": 2000.0}
	var ecarts: Array[String] = []
	var vus: Array[String] = []
	var clienteles: Dictionary = Catalogues.donnees("travaux").modeles_clients
	for id: String in Garage.par_zone:
		if not id.begins_with("garage"):
			continue
		var g: GarageAtelier = a.garages.get(id)
		if g == null or g.ponts.is_empty() or g.ponts[0] != Garage.de_zone(id).ponts[0]:
			ecarts.append("%s non enregistré" % id)
			continue
		var gid := id
		a.fournisseur_employeur = func() -> Dictionary:
			var e := _emploi("ventoux") if gid == "garage2" else _emploi("meca")
			e.zone = gid
			return e
		var o := a.faire_venir_client(true, {"tpl": "vidange"})
		var pool: Array = clienteles.get(id, []) if not (clienteles.get(id, []) as Array).is_empty() else clienteles.garage1
		if o.is_empty() or o.zone != id or not _egal(float(o.taux), Catalogues.taux_horaire(id)) or not pool.map(func(m: Array) -> String: return str(m[3])).has(str(o.mdl)):
			ecarts.append("%s : client %s" % [id, o.get("mdl", "?")])
			continue
		vus.append("%s %s €/h %s" % [id, int(o.taux), o.mdl])
		if id == "garage2":
			a.accepter(o)
			for pid: String in o.ordre:
				o.done[pid] = 1
			o.promis = 1e9
			var job := a.rendre(o)
			if job.is_empty() or not _egal(float(job.part), ReglesAtelier.rond(float(job.mainOeuvre) * 0.5)) or int(job.partPct) != 50:
				ecarts.append("garage2 : paie %s" % job.get("part", "?"))
		else:
			a._faire_partir(o)
			a._fin_client(o)
		Interface.fermer_tout()
	a.fournisseur_employeur = Callable()
	var stock_ok := a.stock.capacite("garage2") == 150 and a.stock.qte("garage2", "courroie_dist") >= 1 and a.stock.qte("garage1", "courroie_dist") == 0
	return [ecarts.is_empty() and vus.size() >= 7 and stock_ok, "%d garages : %s ; stock de Ventoux 150 places avec pièces rares : %s ; paie Ventoux 50 %% ; écarts : %s" % [
		vus.size(), " · ".join(vus), stock_ok, "aucun" if ecarts.is_empty() else "; ".join(ecarts)]]


## Le Garage du Coin à sa place web a deux ponts : une 2e voiture se monte et se lève sur le 2e pont, et l'atelier y
## travaille (point « dessous », roues, panneau) comme sur le premier.
func _test_deux_ponts() -> Array:
	var a := jeu.atelier
	a.gestes_detailles = false
	a.xp = {"freinage": 60.0}
	var g: GarageAtelier = a.garages.garage1
	var deux := g.ponts.size() == 2 and g.capacite == 2
	var o1 := a.faire_venir_client(true, {"tpl": "essuie"})
	var o2 := a.faire_venir_client(true, {"tpl": "plaq_av", "mdl": "p208"})
	a.accepter(o1)
	a.accepter(o2)
	var places_ok := a.voiture_de(o1).global_position.distance_to(a.voiture_de(o2).global_position) > 2.0
	var v := a.voiture_de(o2)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.4, 0.0)
	await _images(2)
	await _appuyer("voiture")
	var chemin: Array[Vector3] = []
	chemin.assign(jeu.garage.chemin_vers_pont(1))
	# la voiture part de l'entrée du chemin, dans l'axe (depuis sa place de la cour, le joueur fait ce créneau lui-même)
	var d0 := chemin[1] - chemin[0]
	v.placer(chemin[0], atan2(d0.x, d0.z))
	await _images(5)
	await _conduire(v, chemin)
	await _images(20)
	var pont := g.ponts[1]
	var en_place := pont.voiture_en_place() == v and a.pont_de(v) == pont
	await _appuyer("voiture")
	var r := a.basculer_pont(o2)
	await _images(int(6.0 * 60))
	var leve := a.leve(o2) and r == ""
	var r2 := a.basculer_roues(o2, "av") + a.demonter(o2, "plaq_av")
	var travail: bool = r2 == "" and o2.rem.has("plaq_av")
	var bloque := pont.raison_baisser() != ""
	var ok: bool = deux and places_ok and en_place and leve and travail and bloque
	return [ok, "Garage du Coin : %d ponts, %d voitures à la fois ; 2 voitures garées à des places différentes : %s ; Peugeot 208 conduite sur le pont 2 : %s ; levée : %s ; roues déposées et plaquettes démontées : %s ; pont bloqué tant qu'une pièce est démontée : %s" % [
		g.ponts.size(), g.capacite, places_ok, en_place, leve, travail, bloque]]


func _test_touches() -> Array:
	var a := jeu.atelier
	jeu.voiture.placer(Vector3(-20.0, 0, Ville.VOIE), PI * 0.5)
	await _appuyer("voiture")
	await _appuyer("guide")
	var guide := _panneau() != null and _panneau().titre == "Guide du mécanicien"
	Interface.fermer_tout()
	await _images(2)
	await _appuyer("travail_auto")
	var garage := _panneau() != null and _panneau().titre == "Travail automatique" and _panneau().boutons().any(func(b: Button) -> bool: return b.text == "Mode automatique continu")
	Interface.fermer_tout()
	var o := a.faire_venir_client(true, {"tpl": "essuie"})
	a.accepter(o)
	var v := a.voiture_de(o)
	jeu.pieton.placer(v.global_position + v.global_transform.basis.x * 1.6, 0.0)
	await _images(3)
	await _appuyer("travail_auto")
	var voiture := _panneau() != null and _panneau().titre == "Travail automatique" and _panneau().boutons().any(func(b: Button) -> bool: return b.text == "Faire ce travail")
	Interface.fermer_tout()
	return [guide and garage and voiture, "%s : guide %s ; %s loin des voitures : mode « toutes les voitures » %s ; près de la voiture : « Faire ce travail » %s" % [
		Reglages.nom_touche("guide"), guide, Reglages.nom_touche("travail_auto"), garage, voiture]]


## js/48 : 45 pièces × 7 états (usure, remise en état, prix à la dépose, neuve du stock ou achetée) ; puis une remise en
## état et une vente d'occasion forcée en jeu.
func _test_occasion() -> Array:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/domaines/occasion_references.json"))
	var ecarts: Array[String] = []
	for r: Dictionary in ref.pieces:
		var it: Dictionary = r.it
		var m := {"ferraille": OccasionPieces.ferraille(it), "occ": OccasionPieces.valeur_occasion(it), "occOK": OccasionPieces.occasion_ok(it),
			"renOK": OccasionPieces.remise_ok(it) if it.k == "usagee" else false}
		for k: String in m:
			if (m[k] is bool and m[k] != r[k]) or (not m[k] is bool and not _egal(float(m[k]), float(r[k]))):
				ecarts.append("%s %s u=%s · %s : %s au lieu de %s" % [it.k, it.id, it.get("u"), k, m[k], r[k]])
	var a := jeu.atelier
	a.inventaire.objets.clear()
	a.xp["electricite"] = 900.0
	Partie.argent = 500.0
	a.inventaire.ajouter({"k": "usagee", "id": "alternateur", "u": 82, "job": "x", "pv": 260.0, "car": "Clio"})
	var v0 := OccasionPieces.valeur_occasion(a.inventaire.objets[0])
	var remise: bool = a.occasion.remettre_en_etat(a, 0) == "" and int(a.inventaire.objets[0].u) == 12 and a.inventaire.objets[0].get("ren", 0) == 1
	var v1 := OccasionPieces.valeur_occasion(a.inventaire.objets[0])
	var vente: bool = a.occasion.mettre_en_vente(a, 0, "bas") == "" and a.inventaire.objets.is_empty()
	var argent := Partie.argent
	var nb := a.occasion.heure_de_marche(a.reputation, true)
	var vendu: bool = nb == 1 and _egal(Partie.argent - argent, OccasionPieces.rond(v1 * 0.8))
	return [ecarts.is_empty() and remise and vente and vendu, "%d cas comparés au web (ferraille, occasion, remise en état possible) ; écarts : %s ; alternateur usé à 82 %% : %s → remis en état %s (usure 12 %%), mis en vente au prix bas, vendu %s : %s" % [
		(ref.pieces as Array).size(), ", ".join(ecarts.slice(0, 5)) if not ecarts.is_empty() else "aucun", Partie.euros(v0), Partie.euros(v1), Partie.euros(OccasionPieces.rond(v1 * 0.8)), remise and vente and vendu]]


## Avec chaque famille de gestes (vidange, freins, pneus, moteur) et sans : un client qui veut ses anciennes pièces les
## retrouve, et aucune pièce neuve prise au stock ne reste dans l'inventaire du joueur.
func _test_auto_pieces_rendues() -> Array:
	var a := jeu.atelier
	a.stats.rendues = 5
	for k: String in Catalogues.donnees("travaux").get("noms_competences", {}):
		a.xp[k] = 5000.0
	a.stock.places_en_plus = func(_lieu: String) -> int: return 500
	var defauts: Array[String] = []
	var faits: Array[String] = []
	for tpl: String in ["filtres", "vidange", "frein_av", "pneus", "bougies", "batterie", "embr", "distri", "amort", "rotules", "roulement",
			"liquide", "thermo", "pompe_eau", "bobines", "egr", "gazole", "radiateur", "cata", "joint_cc", "durites", "vid_boite", "supp_boite", "cables_boite", "soufflets",
			"spi_boite", "sonde", "alt", "dem", "cr_acc", "ampoule", "essuie"]:
		var t := ReglesAtelier.modele_travaux(tpl)
		if t.is_empty():
			continue
		for id: String in t[2]:
			a.stock.ajouter("garage1", id, 2)
		var o := a.faire_venir_client(true, {"tpl": tpl})
		o.rend = true
		var r := a.travail_auto(o, true)
		var h: Dictionary = a.hist[0] if not a.hist.is_empty() else {}
		var restes := a.inventaire.objets.map(func(it: Dictionary) -> String: return "%s %s" % [it.k, it.id])
		if r != "" or int(h.get("note", 0)) != 5 or not restes.is_empty():
			defauts.append("%s : %s %d★, reste %s" % [tpl, r, int(h.get("note", 0)), restes])
		faits.append(tpl)
		a.inventaire.objets.clear()
		await _images(3)
	return [defauts.is_empty() and faits.size() >= 5, "%d travaux (%s) : %s" % [faits.size(), ", ".join(faits), "5★, inventaire vide" if defauts.is_empty() else " | ".join(defauts)]]


## Avance jusqu'à ce que `fini` soit vrai (ou `s` secondes de jeu).
func _jusqua(fini: Callable, s: float) -> bool:
	for i in int(s * 60.0):
		if fini.call():
			return true
		await _images(1)
	return bool(fini.call())


## « Dévisser · Vis de la pompe (1/4) » → « Dévisser » : le libellé tel que le guide le cite.
static func _geste_nu(t: String) -> String:
	var x := t.get_slice(" · ", 0).get_slice(" : ", 0)
	for q: String in [" (1/", " (2/", " (3/", " (4/", " (5/", " (doucement", " (cale", " (schéma", " avant gauche", " avant droite", " arrière gauche", " arrière droite", " 5W-30", " 0W-", " 5W-", " 10W-"]:
		x = x.get_slice(q, 0)
	return x


## Libellés cités par le pas à pas d'un travail.
static func _cites(ids: Array) -> Array:
	var l := []
	for m in RegEx.create_from_string("« ([^»]+) »").search_all("\n".join(GuideTravaux.etapes(ids))):
		l.append(_geste_nu(m.get_string(1)))
	return l


func _test_guide_gestes() -> Array:
	var a := jeu.atelier
	var t := TravailContinu.de(jeu)
	t.rythme = 0.0
	a.arrivees_automatiques = false
	a.stats.rendues = 5
	Partie.minute = 600.0
	if jeu.mode == "volant":
		jeu.descendre()
	for k: String in ReglesAtelier.competences():
		a.xp[k] = 90000.0
	a.inventaire.outils["cle_dyn"] = 1
	a.stock.places_en_plus = func(_l: String) -> int: return 900
	# un poste sans limite de niveau : tous les gestes se font à la main
	var em: Dictionary = a.employeur().duplicate()
	em.niveauxAutorises = 5
	a.fournisseur_employeur = func() -> Dictionary: return em
	# le libellé change une fois le geste fait : on le lit sur la fiche du mécanicien, qui l'a noté avant
	var faux: Array[String] = []
	var n := 0
	for x: Array in Catalogues.modeles_travaux():
		var tpl := str(x[0])
		if tpl in ["revision", "rev_c"]:         # faits d'autres travaux
			continue
		var cites := _cites(x[2])
		var faits := {}
		for mdl: String in (["golf7", "clio5"] if tpl in ["bougies", "plaq_ar", "bobines", "distri"] else (["bmw320d"] if tpl == "vid_boite_auto" else ["golf7"])):
			var o := a.faire_venir_client(true, {"tpl": tpl, "mdl": mdl}, "garage1")
			if o.is_empty():
				continue
			for id: String in o.ordre:
				a.stock.ajouter("garage1", id, 2)
			t.voiture(o, false)
			await _jusqua(func() -> bool:
				if t._texte.begins_with("geste"):
					faits[_geste_nu(t._texte.trim_prefix("geste %d : " % t.gestes))] = true
				return not t.en_cours(), 240.0)
			a._vider()
			a.inventaire.objets.clear()
			await _images(4)
		for g: String in faits:
			n += 1
			if not cites.has(g):
				faux.append("%s : « %s » fait, pas dans le guide" % [tpl, g])
		if not faits.is_empty():
			for g: String in cites:
				# pas toujours vus : le pont ou le capot déjà en place, la protection
				if not faits.has(g) and not g in ["Baisser le pont élévateur", "Fermer le capot", "Lever le pont élévateur"]:
					faux.append("%s : « %s » dans le guide, jamais fait" % [tpl, g])
	return [faux.is_empty() and n > 100, "%d gestes comparés ; écarts : %s" % [n, "aucun" if faux.is_empty() else " | ".join(faux)]]


func _test_guide_pages() -> Array:
	var a := jeu.atelier
	var err: Array[String] = []
	var travaux := 0
	a.xp = {"freinage": 60.0}
	GuideAtelier.ouvrir(a)
	await _images(2)
	var g := _panneau()
	if g._onglets.get_tab_title(g.onglet_courant()) != "Niveau 2":
		err.append("ouvert sur « %s »" % g._onglets.get_tab_title(g.onglet_courant()))
	var par_niveau := {}
	for niv in range(1, 6):
		par_niveau[niv] = g.onglet("Niveau %d" % niv).find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Pas à pas").size()
		travaux += int(par_niveau[niv])
	var trouvees := 0
	for niv in range(1, 6):
		for id: String in GuideTravaux.pieces_du_diagnostic(niv):
			trouvees += 1
			if GuideTravaux.etapes([id]).size() < 5 or GuideTravaux.outils([id]).is_empty():
				err.append("%s : pas à pas incomplet" % id)
	if travaux != Catalogues.modeles_travaux().size() + trouvees or int(par_niveau[5]) == 0:
		err.append("%d pas à pas pour %d travaux et %d pièces" % [travaux, Catalogues.modeles_travaux().size(), trouvees])
	var texte := func(q: Panneau, o: String) -> String: return " ".join(q.onglet(o).find_children("*", "RichTextLabel", true, false).map(func(r: RichTextLabel) -> String: return r.get_parsed_text()))
	if not str(texte.call(g, "Diagnostic")).contains("dégâts en chaîne") or not str(texte.call(g, "Métier")).contains("Remise en état"):
		err.append("diagnostic ou métier absent")
	g.montrer_onglet("Niveau 3")
	await _images(2)
	g.appuyer("Pas à pas")
	await _images(2)
	var pas := _panneau()
	if pas == g or not pas.corps().find_children("*", "RichTextLabel", true, false)[0].get_parsed_text().begins_with("Outils à la servante"):
		err.append("pas à pas non ouvert")
	pas.appuyer("Retour au guide")
	await _images(2)
	if _panneau() == null or _panneau().titre != "Guide du mécanicien" or _panneau()._onglets.get_tab_title(_panneau().onglet_courant()) != "Niveau 3":
		err.append("retour au guide perdu")
	Interface.fermer_tout()
	return [err.is_empty(), "%d pas à pas, dont %d pièces trouvées au diagnostic ; erreurs : %s" % [travaux, trouvees, "aucune" if err.is_empty() else " | ".join(err)]]
