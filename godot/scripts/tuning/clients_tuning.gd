class_name ClientsTuning
extends Node
## Les clients de la personnalisation (portage de js/58 §8) : ils arrivent en voiture chez le préparateur ou le carrossier où vous
## travaillez, ou dans votre garage équipé. On accepte la commande, la voiture passe au poste (banc, cabine, pont), on fait les étapes
## dans l'ordre, les pièces viennent du stock (commandées s'il en manque), puis on rend la voiture : facture, note, expérience.
##
## Emploi et garage à soi se cumulent : les clients viennent là où vous travaillez, et aussi dans votre garage équipé quand vous y êtes.
## Un client que vous n'avez pas pu prendre dans un garage où vous ne travaillez pas repart sans vous en vouloir.
##
## ═══ API (`Tuning.de(jeu).clients`) ═══
##   commandes · creer({zone, tpl, model, instantane}) → commande · accepter(o) · refuser(o) · etape(o, i) → {ok, wait, q, mo}
##   rendre(o) → facture · qualite(o) · voiture_de(o) · hasard (faux : personne n'arrive, pour les tests)
## Événements : tuning:commande {commande}, tuning:rendue {facture}. État : dans la section « tuning » (commandes, seq, prochain).

const PRENOMS := [["M.", "Lucas"], ["M.", "Maël"], ["Mme", "Inès"], ["Mlle", "Nina"], ["M.", "Yanis"], ["Mme", "Camille"], ["M.", "Théo"], ["Mlle", "Léa"],
	["M.", "Hugo"], ["Mlle", "Jade"], ["M.", "Noé"], ["Mme", "Manon"], ["M.", "Enzo"], ["Mme", "Louise"], ["M.", "Karim"], ["Mlle", "Zoé"]]
const NOMS := ["Dupuis", "Lambert", "Moreau", "Fabre", "Garnier", "Roux", "Lefèvre", "Marchand", "Perrin", "Collet", "Masson", "Vidal", "Girard", "Noël", "Blanc", "Rey"]
const COULEURS := [0xb03030, 0x2f5da8, 0xe8e8e8, 0x2a2a2e, 0x3f8a4a, 0xd8b22a, 0x7a7f88, 0xc86a1c, 0x6a3a8a]
const PATIENCE := 420.0        ## minutes d'ouverture avant qu'une commande pas acceptée reparte
const ABANDON := 2600.0        ## … et une commande acceptée

var t: Tuning
var jeu: Jeu
var hasard := true
var commandes: Array = []
var seq := 0
var prochain := 0.0
var payer_ami: Callable         ## pendant que l'hôte rend une voiture pour l'invité : payer_ami.call(paie, main-d'œuvre, garage à soi) → la part de l'invité
var _rng := RandomNumberGenerator.new()
var _scene := {}               ## id → {voiture, conducteur, client, point}
var _minute := -1.0
var _postes := {}              ## zone|équipement → postes


func _ready() -> void:
	_rng.randomize()
	Partie.evenement.connect(_sur_evenement)
	jeu.atelier.textes_fiche.append(texte_fiche)
	for z: String in Tuning.TAUX:
		postes.call_deferred(z)


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)


func _sur_evenement(nom: String, _d: Dictionary) -> void:
	if nom == "carriere:emploi":
		# on ne travaille plus là : l'atelier garde ses clients
		for o: Dictionary in commandes.duplicate():
			if not t.capacites(o.zone).diy:
				_partir(o)


## Minutes avant le client suivant (js/58 ordersMinute).
func delai_suivant() -> int:
	return _rng.randi_range(16, 34)


# ═══════════ Lieux ═══════════

## Où des clients peuvent venir maintenant : le lieu de travail, et le garage équipé à soi où l'on se trouve.
func lieux() -> Array[String]:
	var l: Array[String] = []
	var wz := t.zone_travail()
	if wz != "" and t.capacites(wz).any:
		l.append(wz)
	for z: String in t.etat.equip.keys() + Tuning.TAUX.keys():
		if not l.has(z) and t.capacites(z).owner and t.capacites(z).any and _sur_place(z):
			l.append(z)
	return l


func _sur_place(zone: String) -> bool:
	var g: GarageAtelier = jeu.atelier.garages.get(zone)
	var gm := Garage.de_zone(zone)
	var p := jeu.pieton.global_position if jeu.mode == "pieton" else jeu.voiture_conduite.global_position
	return g != null and (g.dans_la_cour(p) or (gm != null and gm.contient(p)))


func postes(zone: String) -> Array:
	var eq: Dictionary = t.etat.equip.get(zone, {})
	var k := zone + "|" + ",".join(eq.keys())
	if not _postes.has(k):
		var l := EquipementsTuning.postes(jeu, zone, eq)
		if l.is_empty():
			return []
		_postes[k] = l
		_viser_postes(zone, l)
	return _postes[k]


func oublier_postes() -> void:
	_postes.clear()
	for z: String in jeu.atelier.garages:
		jeu.interactions.retirer_par_nom("poste:%s:" % z)
	for n in find_children("Poste_*", "Node3D", false, false):
		n.queue_free()


## Sans voiture de client, le banc mesure votre voiture et les autres postes servent à la modifier (js/58 regSpots).
func _viser_postes(zone: String, l: Array) -> void:
	jeu.interactions.retirer_par_nom("poste:%s:" % zone)
	for k in l.size():
		var p: Dictionary = l[k]
		var n := Node3D.new()
		n.name = "Poste_%s_%d" % [zone, k]
		add_child(n)
		n.global_position = p.point
		var banc: bool = p.genre == "banc"
		var i := Interactif.creer("poste:%s:%d" % [zone, k], n, "Banc de puissance · mesurer ma voiture" if banc else "Poste de préparation · modifier ma voiture", func() -> void:
			var non := t.absente(zone)
			if non != "":
				Interface.notifier(non, "attention")
			elif banc:
				PanneauxTuning.banc(t)
			else:
				PanneauxTuning.menu(t, zone))
		i.visible = func() -> bool: return not de_zone(zone).any(func(o: Dictionary) -> bool: return int(o.slot) == k and o.status == "wip")
		i.rayon = 0.5
		jeu.interactions.ajouter(i)


## Qui paie les pièces ici : le compte de votre garage, l'employeur, ou personne.
func payeur(zone: String) -> String:
	return "biz" if t.capacites(zone).owner else ("emp" if t.zone_travail() == zone else "")


# ═══════════ Commandes ═══════════

func de_zone(zone: String) -> Array:
	return commandes.filter(func(o: Dictionary) -> bool: return o.zone == zone)


func par_id(id: String) -> Dictionary:
	for o: Dictionary in commandes:
		if o.id == id:
			return o
	return {}


## Voitures qu'on amène pour ce genre de travail (js/58 poolFor).
static func voitures_pour(genre: String) -> Array:
	return Catalogues.voitures().filter(func(c: Dictionary) -> bool:
		if genre == "sport":
			return c.cat == "sport" or c.cat == "gen" or (c.cat == "pop" and c.kind != "utilitaire")
		return c.kind != "utilitaire")


## Adapte les jantes à la voiture et vérifie que tout se monte, dans l'ordre ; [] si c'est impossible (js/58 fixItems).
static func adapter(modele: String, elements: Array) -> Array:
	var cfg := ReglesTuning.config_vide()
	var l := []
	for e: Dictionary in elements:
		var it := e.duplicate()
		for k: String in ["i", "c", "c2"]:
			if it.get(k) != null:
				it[k] = int(it[k])
		if it.k == "wheels":
			var inch := int(ReglesTuning.base(modele).inch)
			var maxi_ := ReglesTuning.jante_max(modele)
			it.i = clampi(mini(int(it.i), maxi_), maxi(14, inch), 20)
			if int(it.i) <= inch:
				it.i = mini(maxi_, inch + 1)
		if not ReglesTuning.devis(modele, cfg, it).ok:
			return []
		cfg = ReglesTuning.appliquer(cfg, it)
		l.append(it)
	return l


## Un client arrive ; {} si aucun poste n'est libre ou si rien n'est à votre niveau.
func creer(opt := {}) -> Dictionary:
	var zone := str(opt.get("zone", t.zone_travail()))
	var cp := t.capacites(zone)
	var g: GarageAtelier = jeu.atelier.garages.get(zone)
	if not cp.any or g == null:
		return {}
	var pris := de_zone(zone).map(func(o: Dictionary) -> int: return int(o.slot))
	var slot := -1
	for i in postes(zone).size():
		if not pris.has(i) and not _occupe(postes(zone)[i]):
			slot = i
			break
	var place := g.place_libre(jeu.voitures)
	if slot < 0 or place < 0:
		return {}
	var liste: Array = Catalogues.tuning().modeles.filter(func(x: Array) -> bool:
		return x[0] == opt.tpl if opt.has("tpl") else (cp.sport if x[2] == "sport" else (cp.style if x[2] == "style" else cp.any)))
	if liste.is_empty():
		return {}
	for essai in 20:
		var tp: Array = liste[_rng.randi() % liste.size()]
		var genre: String = tp[2] if tp[2] != "both" else ("sport" if cp.sport else "style")
		var choix := voitures_pour(genre)
		var mdl: String = opt.model if opt.has("model") else str(choix[_rng.randi() % choix.size()].id)
		var items := adapter(mdl, tp[3])
		if items.is_empty():
			continue
		var devis := items.map(func(it: Dictionary) -> Dictionary: return ReglesTuning.devis(mdl, ReglesTuning.config_vide(), it))
		# jamais au-dessus du niveau du joueur, ni une peinture sans cabine
		if not opt.has("tpl") and not opt.has("model") and devis.any(func(q: Dictionary) -> bool: return int(q.niv) > t.carriere.niveau("preparation")):
			continue
		if devis.any(func(q: Dictionary) -> bool: return q.booth and not cp.booth):
			continue
		var pieces := 0.0
		var minutes := 0.0
		for q: Dictionary in devis:
			pieces += float(q.price)
			minutes += float(q.mo)
		var mo := ReglesTuning.rond(minutes / 60.0 * float(cp.taux) / 5.0) * 5.0
		var f: Array = PRENOMS[_rng.randi() % PRENOMS.size()]
		var fiche := Catalogues.voiture(mdl)
		seq += 1
		var o := {"id": "t%d" % seq, "zone": zone, "slot": slot, "client": "%s %s %s" % [f[0], f[1], NOMS[_rng.randi() % NOMS.size()]], "mdl": mdl,
			"nom": "%s %s" % [fiche.get("mk", ""), fiche.get("mo", mdl)], "color": int(opt.get("color", COULEURS[_rng.randi() % COULEURS.size()])),
			"label": tp[1], "items": items, "cfg": ReglesTuning.config_vide(), "step": 0, "steps": [], "status": "arrive", "q": [],
			"ot0": jeu.atelier.t_ouvert(), "devis": ReglesTuning.rond((pieces * 1.12 + mo) / 5.0) * 5.0, "parts": ReglesTuning.rond(pieces), "labor": mo,
			"taux": float(cp.taux), "spent": 0.0}
		commandes.append(o)
		_amener(o, place, bool(opt.get("instantane", false)))
		Interface.notifier("%s arrive %s avec sa %s : %s" % [o.client, StockAtelier.au(StockAtelier.nom_lieu(zone)), o.nom, o.label], "info")
		Partie.emettre("tuning:commande", {"commande": o})
		return o
	return {}


func _occupe(poste: Dictionary) -> bool:
	return jeu.voitures.any(func(v: Voiture) -> bool: return is_instance_valid(v) and v.global_position.distance_to(poste.pos) < 2.6)


## Étapes d'une commande, dans l'ordre (js/58 stepsFor) : [{txt, mo, kind, i, piece?, booth?}].
static func etapes_de(o: Dictionary) -> Array:
	var l := []
	var rond := func(x: float) -> int: return int(ReglesTuning.rond(x))
	for i in (o.items as Array).size():
		var it: Dictionary = o.items[i]
		var q := ReglesTuning.devis(o.mdl, ReglesTuning.config_vide(), it)
		match str(it.k):
			"part":
				var p := ReglesTuning.piece(it.id)
				var mo := float(p.mo)
				l.append({"txt": "Déposer l’ancien équipement (%s)" % str(Catalogues.tuning().emplacements[p.slot]).to_lower(), "mo": maxi(10, rond.call(mo * 0.2)), "kind": "dep", "i": i})
				l.append({"txt": "Monter : " + str(p.nom), "mo": rond.call(mo * 0.55), "kind": "pose", "i": i, "piece": it.id})
				if p.slot == "ecu":
					l.append({"txt": "Cartographie sur le banc de puissance", "mo": rond.call(mo * 0.25), "kind": "bench", "i": i})
				else:
					l.append({"txt": "Réglages et contrôle", "mo": maxi(10, rond.call(mo * 0.2)), "kind": "reg", "i": i})
			"paint":
				l.append({"txt": "Poncer et appliquer l’apprêt", "mo": 100, "kind": "prep", "i": i})
				l.append({"txt": "Peindre en cabine", "mo": rond.call(float(q.mo) * 0.35), "kind": "paint", "i": i, "booth": true})
				l.append({"txt": "Cuisson et séchage", "mo": 70, "kind": "dry", "i": i, "booth": true})
				l.append({"txt": "Polir et contrôler la teinte" if str(it.f) in ["mat", "satin"] else "Polir et rendre brillante", "mo": 70, "kind": "reg", "i": i})
			"wrap":
				l.append({"txt": "Nettoyer et dégraisser", "mo": 30, "kind": "prep", "i": i})
				l.append({"txt": "Poser le film (%s)" % str(Catalogues.tuning().films[it.t].nom).to_lower(), "mo": rond.call(float(q.mo) * 0.7), "kind": "paint", "i": i})
			"wheels":
				l.append({"txt": "Déposer les 4 roues", "mo": 25, "kind": "dep", "i": i})
				l.append({"txt": "Monter les jantes et les pneus (%d pouces)" % int(it.i), "mo": 45, "kind": "pose", "i": i})
				l.append({"txt": "Équilibrer et serrer", "mo": 25, "kind": "reg", "i": i})
	return l


## La commande est prise : la voiture passe à son poste ; les pièces qui manquent au stock sont commandées tout de suite.
func accepter(o: Dictionary) -> bool:
	if o.get("status", "") != "new":
		return false
	o.steps = etapes_de(o)
	prendre_en_charge(o)
	o.status = "wip"
	o.step = 0
	_au_poste(o)
	var besoin := {}
	for s: Dictionary in o.steps:
		if s.has("piece"):
			var id := Catalogues.TUNE + str(s.piece)
			if _pieces_prevues(o.zone, id) < _pieces_voulues(o.zone, str(s.piece)):
				besoin[id] = 1
	if not besoin.is_empty():
		var r := _commander(o.zone, besoin, "next")
		Interface.notifier("Pièces commandées pour %s : livraison %s." % [o.client, StockAtelier.texte_echeance(int(r.ord.due), jeu.atelier.t_abs())] if r.ok else str(r.why), "info" if r.ok else "attention")
	return true


func _commander(zone: String, items: Dictionary, mode: String) -> Dictionary:
	var s := t.carriere.societe(zone) if payeur(zone) == "biz" else {}
	return jeu.atelier.stock.commander(zone, items, mode, payeur(zone), jeu.atelier.t_abs(), func() -> float: return float(s.compte),
		func(m: float, motif: String) -> void: Societe.op(s, -m, motif, "ch"))


## Dans ce lieu : pièces en stock ou en route.
func _pieces_prevues(zone: String, id: String) -> int:
	return jeu.atelier.stock.qte(zone, id) + jeu.atelier.stock.en_commande(zone, id)


## … et pièces que les commandes acceptées doivent encore monter : deux clients qui veulent la même en demandent deux (le web n'en commandait
## qu'une, et le deuxième attendait un jour de plus).
func _pieces_voulues(zone: String, piece: String) -> int:
	var n := 0
	for o: Dictionary in de_zone(zone):
		if o.status == "wip":
			for i in range(int(o.step), (o.steps as Array).size()):
				if str(o.steps[i].get("piece", "")) == piece:
					n += 1
	return n


## Cette voiture attend une pièce déjà en route : quand elle arrive (minute absolue), sinon -1 (il y a quelque chose à faire, ou rien en route).
func livraison(o: Dictionary) -> int:
	if Partie.invite or o.get("status", "") != "wip" or finie(o) or not (o.steps[int(o.step)] as Dictionary).has("piece"):
		return -1
	var id := Catalogues.TUNE + str(o.steps[int(o.step)].piece)
	if jeu.atelier.stock.qte(o.zone, id) > 0:
		return -1
	var due := -1
	for cm: Dictionary in jeu.atelier.stock.cmd:
		if cm.lieu == o.zone and int(cm.items.get(id, 0)) > 0 and (due < 0 or int(cm.due) < due):
			due = int(cm.due)
	return due


## La pièce d'une étape sort du stock de l'atelier ; sinon elle est commandée et le client attend (js/58 takePiece).
func _prendre_piece(o: Dictionary, piece: String) -> String:
	var id := Catalogues.TUNE + piece
	var stock := jeu.atelier.stock
	var nom := str(ReglesTuning.piece(piece).nom)
	if stock.prendre(o.zone, id):
		if payeur(o.zone) == "biz":
			o.spent = float(o.spent) + ReglesTuning.rond(ReglesTuning.prix_piece(o.mdl, piece) * 0.72)
		return ""
	if stock.en_commande(o.zone, id) >= _pieces_voulues(o.zone, piece):
		return "Pièce « %s » déjà commandée : en attente de livraison. %s patiente." % [nom, o.client]
	var r := _commander(o.zone, {id: 1}, "express" if payeur(o.zone) == "biz" else "next")
	return "Pièce « %s » absente du stock : commandée, livraison %s. %s patiente." % [nom, StockAtelier.texte_echeance(int(r.ord.due), jeu.atelier.t_abs()), o.client] if r.ok else str(r.why)


static func _niveau_de(o: Dictionary, i: int) -> int:
	return int(ReglesTuning.devis(o.mdl, ReglesTuning.config_vide(), o.items[i]).niv)


## À deux, chez l'hôte : le premier qui accepte la commande ou y travaille s'en occupe (`resp` : "h" hôte, "g" invité), jusqu'au départ de l'invité.
func prendre_en_charge(o: Dictionary) -> void:
	if jeu.atelier.qui != "" and str(o.get("resp", "")) == "":
		o.resp = jeu.atelier.qui


## Fait l'étape i, la suivante de la liste : {ok, wait, msg, q, mo, banc}.
func etape(o: Dictionary, i: int) -> Dictionary:
	if en_manoeuvre(o):
		return {"ok": false, "msg": "La voiture n’est pas encore à son poste."}
	if o.get("status", "") != "wip" or i != int(o.step) or i >= (o.steps as Array).size():
		return {"ok": false, "msg": "Les étapes se font dans l’ordre."}
	var s: Dictionary = o.steps[i]
	if s.get("booth", false) and not t.capacites(o.zone).booth:
		return {"ok": false, "msg": "Cette étape demande une cabine de peinture."}
	if s.has("piece"):
		var non := _prendre_piece(o, s.piece)
		if non != "":
			return {"ok": false, "wait": true, "msg": non}
	var ecart := t.carriere.niveau("preparation") - _niveau_de(o, int(s.i))
	var mo := maxi(5, int(ReglesTuning.rond(float(s.mo) * maxf(0.55, 1.0 - 0.06 * ecart))))
	var q := clampf(0.62 + 0.07 * ecart + _rng.randf() * 0.28, 0.3, 1.0)
	jeu.atelier.avancer_minutes(mo)
	prendre_en_charge(o)
	(o.q as Array).append(q)
	o.step = i + 1
	if s.kind == "pose" or s.kind == "paint":     # la modification apparaît sur la voiture
		o.cfg = ReglesTuning.appliquer(o.cfg, o.items[int(s.i)])
		_dessiner(o)
	return {"ok": true, "q": q, "mo": mo, "banc": s.kind == "bench"}


static func qualite(o: Dictionary) -> float:
	if (o.q as Array).is_empty():
		return 0.7
	var s := 0.0
	for x: float in o.q:
		s += x
	return s / (o.q as Array).size()


func finie(o: Dictionary) -> bool:
	return o.get("status", "") == "wip" and int(o.step) >= (o.steps as Array).size()


## Rend la voiture (js/58 deliver) : facture, pourboire, paie ou bénéfice, expérience, réputation. {} si le travail n'est pas fini.
func rendre(o: Dictionary) -> Dictionary:
	if not finie(o):
		return {}
	var q := qualite(o)
	var retard := maxf(0.0, jeu.atelier.t_ouvert() - float(o.ot0) - 1100.0) / 660.0
	var etoiles := clampi(int(ReglesTuning.rond(1.0 + q * 4.0 - retard * 1.2)), 1, 5)
	var a_moi: bool = t.capacites(o.zone).owner
	var facture := ReglesTuning.rond((float(o.parts) * 1.12 + float(o.labor)) * (0.9 + 0.1 * q) / 5.0) * 5.0
	var pourboire := ReglesTuning.rond(facture * 0.1) if etoiles >= 5 else (ReglesTuning.rond(facture * 0.04) if etoiles == 4 else 0.0)
	var paie := 0.0
	if a_moi:
		Societe.op(t.carriere.societe(o.zone), facture + pourboire, "Facture tuning : " + str(o.client), "ca")
		paie = facture + pourboire - float(o.spent)
	else:
		paie = ReglesTuning.rond(float(o.labor) * 0.5 * (0.7 + 0.3 * q)) + pourboire
		if not payer_ami.is_valid():
			Partie.gagner(paie, "Tuning : %s (%s)" % [o.client, o.nom])
	if payer_ami.is_valid():
		var sienne: float = payer_ami.call(paie, float(o.labor) * (0.7 + 0.3 * q), a_moi)
		if not a_moi:
			paie = 0.0                          # versée à l'invité
		else:
			paie -= sienne
			if sienne > 0.0:                    # le compte du garage le paie, comme un salarié
				Societe.op(t.carriere.societe(o.zone), -sienne, "Main-d'œuvre : " + jeu.atelier.nom_ami, "ch")
	var xp := 0.0
	var liaison := false
	var moteur := false
	for i in (o.items as Array).size():
		var it: Dictionary = o.items[i]
		xp += 8.0 + _niveau_de(o, i) * 7.0
		var sl := str(ReglesTuning.piece(it.id).slot) if it.k == "part" else ""
		liaison = liaison or it.k == "wheels" or sl == "tyres"
		moteur = moteur or sl in ["ecu", "boost", "adm", "exh"]
	xp = ReglesTuning.rond(xp * (0.6 + 0.5 * q) * 2.0)
	var a := jeu.atelier
	a.ajouter_xp("preparation", xp)
	if liaison:
		a.ajouter_xp("liaison", ReglesTuning.rond(xp * 0.25))
	if moteur:
		a.ajouter_xp("moteur", ReglesTuning.rond(xp * 0.25))
	_reputation(0.8 if etoiles >= 4 else (0.2 if etoiles == 3 else -1.0))
	t.etat.stats.done = int(t.etat.stats.done) + 1
	t.etat.stats.earn = ReglesTuning.r2(float(t.etat.stats.earn) + maxf(0.0, paie))
	t.etat.stats.stars = int(t.etat.stats.stars) + etoiles
	var r := {"id": o.id, "zone": o.zone, "client": o.client, "nom": o.nom, "facture": facture, "tip": pourboire, "pay": paie, "stars": etoiles, "xp": xp, "q": q,
		"emp": not a_moi, "cost": float(o.spent), "items": (o.items as Array).map(ReglesTuning.nom_element)}
	jeu.bruitages.jouer("caisse")
	_partir(o)
	Partie.emettre("tuning:rendue", r)
	return r


## Refuser une commande coûte 0,3 point de réputation, comme sur le web.
func refuser(o: Dictionary) -> void:
	_reputation(-0.3)
	_partir(o)


func _reputation(d: float) -> void:
	jeu.atelier.reputation = clampf(ReglesAtelier.r2(jeu.atelier.reputation + d), 0.0, 100.0)


# ═══════════ Le temps qui passe ═══════════

func _process(_delta: float) -> void:
	if Partie.invite:
		return          # chez un ami : c'est sa carrière qui vit
	var m := jeu.atelier.t_abs()
	if _minute < 0.0 or m < _minute:
		_minute = m
		_chaque_minute()
	else:
		_minute = Partie.rejouer(_minute, m, _chaque_minute)


func _chaque_minute() -> void:
	var a := jeu.atelier
	for o: Dictionary in commandes.duplicate():
		if a.t_ouvert() - float(o.ot0) > (ABANDON if o.status == "wip" else PATIENCE):
			if o.status == "wip" or t.zone_travail() == o.zone:
				_reputation(-1.5)
				Interface.notifier(ReglesAtelier.accord(o.client, "%s est reparti(e) avec sa %s : trop d’attente.") % [o.client, o.nom], "attention")
			_partir(o)
	if not hasard or not a.ouvert() or a.t_abs() < prochain or not PrechauffageVoitures.pret(jeu):
		return
	var l := lieux()
	if l.is_empty():
		return
	creer({"zone": l[_rng.randi() % l.size()]})
	prochain = a.t_abs() + delai_suivant()


func texte_fiche() -> String:
	var l := commandes.filter(func(o: Dictionary) -> bool: return o.status != "arrive" and (t.zone_travail() == o.zone or _sur_place(o.zone)))
	if l.is_empty():
		return ""
	return "[b]Commandes de tuning[/b]\n" + "\n".join(l.map(func(o: Dictionary) -> String:
		return "%s · %s%s : %s" % [o.client, o.nom, jeu.atelier.etiquette(o), "à accepter (sa voiture est dans la cour)" if o.status == "new" else ("à rendre" if finie(o) else "étape %d/%d%s" % [int(o.step) + 1, (o.steps as Array).size(),
			", pièce livrée %s" % StockAtelier.texte_echeance(livraison(o), jeu.atelier.t_abs()) if livraison(o) >= 0 else ""])]))


# ═══════════ Voitures des clients ═══════════

func voiture_de(o: Dictionary) -> Voiture:
	return _scene.get(o.id, {}).get("voiture")


func _dessiner(o: Dictionary) -> void:
	var v := voiture_de(o)
	if v:
		RenduTuning.appliquer(v.carrosserie, o.cfg)


## Met la voiture dans la scène ; sans `instantane`, elle arrive par la rue.
func _amener(o: Dictionary, place: int, instantane: bool, ici := []) -> void:
	var g: GarageAtelier = jeu.atelier.garages[o.zone]
	var pl: Array = g.places[place] if ici.is_empty() else ici
	var chemin: Array[Vector3] = g.chemin_arrivee.call(place)
	var v := jeu.ajouter_voiture(RenduTuning.couleur(int(o.color)), pl[0] if instantane else chemin[0], float(pl[1]) if instantane else g.cap_arrivee, str(o.mdl))
	v.name = "VoitureTuning_" + str(o.id)
	v.nom_affiche = "%s de %s" % [o.nom, o.client]
	v.verrouillee = true
	var point := Node3D.new()
	point.name = "PointTuning_" + str(o.id)
	add_child(point)
	_scene[o.id] = {"voiture": v, "conducteur": null, "client": null, "point": point, "manoeuvre": null, "direct": instantane}
	var i := Interactif.creer("tuning:%s" % o.id, point, func() -> String:
		return ("Commande de tuning · %s (%s)" if o.status == "new" else "Poste de travail · %s de %s") % [o.nom, o.client], func() -> void: PanneauxClientsTuning.poste(self, o))
	i.visible = func() -> bool: return o.status != "arrive" and o.status != "parti" and commandes.has(o) and not en_manoeuvre(o)
	i.rayon = 0.6
	i.portee = 3.2
	jeu.interactions.ajouter(i)
	if instantane:
		if ici.is_empty() or o.status != "arrive":
			_garee(o)
		return
	var c := ConducteurAuto.new()
	add_child(c)
	_scene[o.id].conducteur = c
	c.demarrer(v, chemin.slice(1), float(pl[1]))
	c.termine.connect(_garee.bind(o), CONNECT_ONE_SHOT)


func _garee(o: Dictionary) -> void:
	var s: Dictionary = _scene.get(o.id, {})
	if s.is_empty():
		return
	if s.conducteur:
		(s.conducteur as Node).queue_free()
		s.conducteur = null
	o.status = "new"
	var v: Voiture = s.voiture
	var cote := v.global_transform.basis.x
	var cl := Personnage.new()
	cl.habiller(ApparencePersonnage.de_client(str(o.client), str(o.id)))      # la même personne après une sauvegarde
	add_child(cl)
	cl.global_position = v.global_position + cote * 1.5
	cl.global_position.y = 0.0
	cl.regard = v.global_position + cote * 6.0
	s.client = cl
	(s.point as Node3D).global_position = cl.global_position + Vector3(0, 1.25, 0)


## La voiture roule entre la cour et son poste.
func en_manoeuvre(o: Dictionary) -> bool:
	return _scene.get(o.id, {}).get("manoeuvre") != null


## Conduit la voiture au pas entre une place de la cour et un poste, puis `apres` ; si aucun trajet ne passe, `sinon` (elle y est alors posée).
## Le trajet se cherche sur quelques images : la voiture est déjà « en manœuvre » pendant ce temps.
func _manoeuvrer(o: Dictionary, place: Array, poste: Dictionary, sortie: bool, apres: Callable, sinon: Callable) -> void:
	var s: Dictionary = _scene[o.id]
	var v: Voiture = s.voiture
	var m := ManoeuvreAuto.new()
	add_child(m)
	s.manoeuvre = m
	var tr: Array = await ManoeuvreAuto.trajet_etale(jeu, v, o.zone, place[0], place[1], poste.pos, poste.cap)
	if not is_instance_valid(m) or m.is_queued_for_deletion():
		return                     # la commande s'est fermée entre-temps
	if tr.is_empty():
		m.queue_free()
		if is_same(_scene.get(o.id), s):
			s.manoeuvre = null
			sinon.call()
		return
	m.demarrer(jeu, v, tr, sortie)
	m.termine.connect(func() -> void:
		m.queue_free()
		if _scene.get(o.id, {}) == s:
			s.manoeuvre = null
			apres.call(), CONNECT_ONE_SHOT)


## La voiture passe au poste de travail et le client va patienter.
func _au_poste(o: Dictionary) -> void:
	var s: Dictionary = _scene.get(o.id, {})
	var l := postes(o.zone)
	if s.is_empty() or l.is_empty():
		return
	var p: Dictionary = l[mini(int(o.slot), l.size() - 1)]
	var v: Voiture = s.voiture
	var au_bout := func() -> void: v.placer(p.pos, p.cap)
	if Partie.invite:
		pass                    # la voiture suit celle de l'hôte
	elif s.direct:
		au_bout.call()
	else:
		_manoeuvrer(o, [v.global_position, v.physique.ry], p, false, au_bout, au_bout)
	(s.point as Node3D).global_position = p.point
	if s.client:
		var g: GarageAtelier = jeu.atelier.garages[o.zone]
		# par la porte piétonne, en contournant le comptoir
		var a_pied: Array[Vector3] = [jeu.atelier._bord_de_cour(g, (s.client as Personnage).global_position)]
		a_pied.append_array(g.entree_client)
		a_pied.append_array(g.passage_attente)
		a_pied.append(g.attente_client)
		(s.client as Personnage).aller(a_pied, g.place_client)


## Chez un ami (TuningADeux) : montre la commande `o` de l'hôte, ou met à jour `avant`, celle qu'on montre déjà (même dictionnaire : les
## points et les gestes le tiennent). `ou` : [x, z, cap] de la voiture.
func montrer(avant: Dictionary, o: Dictionary, ou: Array) -> void:
	var o2 := avant
	var statut: String = avant.get("status", "")
	var cfg := JSON.stringify(avant.get("cfg"))
	if avant.is_empty():
		o2 = o
		commandes.append(o2)
		statut = o.status
		_amener(o2, 0, true, [Vector3(ou[0], jeu.ville.hauteur_sol(ou[0], ou[1]), ou[1]), ou[2]])
		if statut == "wip":
			_au_poste(o2)
	else:
		avant.clear()
		avant.merge(o)
		if statut == "arrive" and o.status != "arrive":
			_garee(avant)
		if statut != "wip" and o.status == "wip":
			_au_poste(avant)
		statut = o.status
	o2.status = statut
	if cfg != JSON.stringify(o2.cfg):
		_dessiner(o2)


## La commande est close : la voiture ressort et s'en va par la rue.
func _partir(o: Dictionary) -> void:
	commandes.erase(o)
	var dehors: bool = o.status == "wip"
	o.status = "parti"
	jeu.interactions.retirer_par_nom("tuning:%s" % o.id)
	var s: Dictionary = _scene.get(o.id, {})
	if s.is_empty():
		return
	for k: String in ["client", "point", "conducteur", "manoeuvre"]:
		if s[k]:
			(s[k] as Node).queue_free()
			s[k] = null
	var g: GarageAtelier = jeu.atelier.garages[o.zone]
	var v: Voiture = s.voiture
	if dehors:
		var i := g.place_libre(jeu.voitures)
		if i < 0:
			_liberer(o)
			return
		var l := postes(o.zone)
		var p: Dictionary = l[mini(int(o.slot), l.size() - 1)] if not l.is_empty() else {}
		var au_poste: bool = not p.is_empty() and v.global_position.distance_to(p.pos) < 0.5
		var dehors_d_un_coup := func() -> void:
			v.placer(g.places[i][0], g.places[i][1])
			_dans_la_rue(o)
		if not s.direct and au_poste:
			_manoeuvrer(o, g.places[i], p, true, _dans_la_rue.bind(o), dehors_d_un_coup)
		else:
			dehors_d_un_coup.call()
		return
	_dans_la_rue(o)


func _dans_la_rue(o: Dictionary) -> void:
	var s: Dictionary = _scene[o.id]
	var g: GarageAtelier = jeu.atelier.garages[o.zone]
	var v: Voiture = s.voiture
	var c := ConducteurAuto.new()
	add_child(c)
	s.conducteur = c
	c.vitesse_finale = 30.0
	c.demarrer(v, g.chemin_depart.call(v.global_position))
	c.termine.connect(_liberer.bind(o), CONNECT_ONE_SHOT)


func _liberer(o: Dictionary) -> void:
	var s: Dictionary = _scene.get(o.id, {})
	if s.is_empty():
		return
	for k: String in ["client", "point", "conducteur", "manoeuvre"]:
		if s[k]:
			(s[k] as Node).queue_free()
	jeu.interactions.retirer_par_nom("tuning:%s" % o.id)
	jeu.retirer_voiture(s.voiture)
	_scene.erase(o.id)


# ═══════════ Sauvegarde ═══════════

func ecrire() -> Dictionary:
	return {"commandes": commandes.duplicate(true), "seq": seq, "prochain": prochain}


func lire(d: Dictionary) -> void:
	_minute = -1.0
	for id: String in _scene.keys():
		_liberer({"id": id})
	commandes = []
	seq = int(d.get("seq", 0))
	prochain = float(d.get("prochain", 0.0))
	for x: Variant in d.get("commandes", []):
		if not x is Dictionary or Catalogues.voiture(str(x.get("mdl", ""))).is_empty() or not jeu.atelier.garages.has(x.get("zone", "")):
			continue
		var o: Dictionary = (x as Dictionary).duplicate(true)
		o.cfg = ReglesTuning.nettoyer(o.cfg)
		o.items = (o.items as Array).map(func(it: Dictionary) -> Dictionary:
			for k: String in ["i", "c", "c2"]:
				if it.get(k) != null:
					it[k] = int(it[k])
			return it)
		var au_travail: bool = o.status == "wip"
		var g: GarageAtelier = jeu.atelier.garages[o.zone]
		commandes.append(o)
		_amener(o, maxi(0, g.place_libre(jeu.voitures)), true)
		if au_travail:
			o.status = "wip"
			_au_poste.call_deferred(o)
		_dessiner(o)
