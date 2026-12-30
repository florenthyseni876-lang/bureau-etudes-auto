class_name TuningADeux
extends RefCounted
## Les commandes de tuning à deux (ClientsTuning, GestesTuning). Comme pour l'atelier, l'hôte décide de tout ; l'invité voit les voitures
## et leurs étapes, fait les gestes (« prepa: », demandés comme les autres par AtelierADeux), accepte et rend. Refuser une commande et
## le réglage fin au banc restent à l'hôte.
##
## Les étapes ne voyagent pas : chacun les calcule de la même façon. Passent la commande, qui s'en occupe (`resp`, décidé par l'hôte), l'étape en
## cours, et les gestes déjà faits.

var session: PartieADeux
var atelier: AtelierADeux
var _dits := {}                     ## hôte : id → texte envoyé
var _ids := ""
var _equip := ""
var _positions := {}
var _cibles := {}                   ## invité : id → [x, z, cap]
var _t := 0.0
var _t_pos := 0.0


func _tuning() -> Tuning:
	return Tuning.de(session.jeu)


func _clients() -> ClientsTuning:
	return _tuning().clients


func commencer(a: AtelierADeux) -> void:
	atelier = a
	session = a.session
	if session.hote():
		_sans_responsable()
		GestesTuning.de(session.jeu).autre_joueur = func() -> Vector3:
			var e: Dictionary = session.presence.etat if session.presence else {}
			return Vector3(e.x, e.y, e.z) if not e.is_empty() and not e.vo else Vector3.INF
	else:
		_clients().lire({})                     # nos clients à nous : dans notre partie mise de côté, rendus au départ


func finir() -> void:
	if session.hote():
		_sans_responsable()                     # l'invité est parti, même en plein travail : l'hôte continue
	var g := GestesTuning.de(session.jeu)
	if g:
		g.autre_joueur = Callable()
		g.recus.clear()


func _sans_responsable() -> void:
	for o: Dictionary in _clients().commandes:
		o.erase("resp")


## Hôte : sa partie vient d'être relue, tout est à redire.
func oublier() -> void:
	_dits.clear()
	_positions.clear()
	_equip = ""
	_ids = "?"


# ═══════════ Hôte ═══════════

func avancer_hote(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		dire()
	_t_pos -= delta
	if _t_pos <= 0.0:
		_t_pos = 0.1
		_dire_positions()


func _place(v: Voiture) -> Array:
	return [snappedf(v.physique.x, 0.01), snappedf(v.physique.z, 0.01), snappedf(wrapf(v.physique.ry, -PI, PI), 0.001)]


func _visibles() -> Array:
	return _clients().commandes.filter(func(o: Dictionary) -> bool: return _clients().voiture_de(o) != null).slice(0, 20)


func dire() -> void:
	var c := _clients()
	var equip := JSON.stringify(_tuning().etat.equip)
	if equip != _equip:
		_equip = equip
		session.envoyer("tuning_lieux", {"equip": _tuning().etat.equip})
	var g := GestesTuning.de(session.jeu)
	var l := _visibles()
	for o: Dictionary in l:
		var d := {"o": {"id": o.id, "zone": o.zone, "slot": o.slot, "client": o.client, "mdl": o.mdl, "nom": o.nom, "color": o.color, "label": o.label, "items": o.items, "cfg": o.cfg,
			"step": o.step, "status": o.status, "devis": o.devis, "taux": o.taux, "resp": str(o.get("resp", ""))}, "f": g.faits(o.id), "ouvert": g.travaux.has(o.id)}
		var texte := JSON.stringify(d)
		if _dits.get(o.id, "") != texte:
			_dits[o.id] = texte
			d.place = _place(c.voiture_de(o))
			session.envoyer("tuning", d)
	var ids := l.map(func(o: Dictionary) -> String: return o.id)
	if str(ids) != _ids:
		_ids = str(ids)
		session.envoyer("tunings", {"ids": ids})
		for id: String in _dits.keys():
			if not id in ids:
				_dits.erase(id)


func _dire_positions() -> void:
	var l := []
	for o: Dictionary in _visibles():
		var place := _place(_clients().voiture_de(o))
		if _positions.get(o.id) != place:
			_positions[o.id] = place
			l.append([o.id] + place)
	if not l.is_empty():
		session.envoyer("voitures", {"l": l.slice(0, 40)})


## Accepter, faire une étape au poste, rendre : mêmes refus que pour l'hôte. Appelée à la place de l'invité (AtelierADeux._a_sa_place).
func faire(f: String, id: String, arg: String) -> String:
	var c := _clients()
	var o := c.par_id(id)
	if o.is_empty():
		return "Cette voiture n'est plus là."
	if not atelier._pres_de(c.voiture_de(o).global_position, AtelierADeux.PORTEE_VOITURE):
		return "Approchez-vous."
	match f:
		"t_accepter":
			if not c.accepter(o):
				return "Trop tard : cette commande est déjà prise."
			Interface.notifier("Commande acceptée : %s, %s." % [o.client, o.label], "bien")
		"t_etape":
			if o.status != "wip" or str(int(o.step)) != arg:
				return "Trop tard : cette étape est déjà faite."
			var r := c.etape(o, int(o.step))
			if not r.ok:
				return r.msg
			Interface.notifier("Étape faite : %s." % o.steps[int(o.step) - 1].txt, "bien")
		"t_rendre":
			var dit := []
			c.payer_ami = func(paie: float, main_oeuvre: float, a_moi: bool) -> float:
				var soc: Variant = c.t.carriere.c.soc.get(o.zone)
				var x := paie
				if a_moi:                       # garage de l'hôte : part de la main-d'œuvre, sauf s'il en est associé
					x = 0.0 if soc is Dictionary and Associes.a_deux(soc) and soc.associe.pid == session.joueur_ami else ReglesAtelier.r2(main_oeuvre * float(Catalogues.emploi(PaiesADeux.PART_CHEZ_PATRON).get("part", 0.55)))
				session.paies.devoir(session.joueur_ami, x, "Tuning : %s (%s)" % [o.client, o.nom])
				dit.append(x)
				return x
			var r := c.rendre(o)
			c.payer_ami = Callable()
			if r.is_empty():
				return "Le travail n'est pas fini."
			Interface.notifier("Voiture rendue : %s %s · expérience « préparation » +%d." % ["★".repeat(int(r.stars)), r.client, int(r.xp)], "bien")
			atelier._a_annoncer.append("%s a rendu la %s de %s : %s." % [session.ami, r.nom, r.client, "★".repeat(int(r.stars))])
			Sauvegarde.sauvegarder()            # la commande close et la dette ensemble, avant que la paie parte
	return ""


# ═══════════ Invité ═══════════

func lire_lieux(m: Dictionary) -> void:
	var t := _tuning()
	t.etat.equip = {}
	for z: Variant in m.equip:
		if session.jeu.atelier.garages.has(z) and m.equip[z] is Dictionary:
			t.etat.equip[z] = {}
			for k: String in EquipementsTuning.TAILLES:
				if m.equip[z].has(k):
					t.etat.equip[z][k] = 1
	for z: String in session.jeu.atelier.garages:
		EquipementsTuning.retirer(z)
	t.clients.oublier_postes()
	for z: String in t.etat.equip.keys() + Tuning.TAUX.keys():
		t.clients.postes(z)


static func lisible(o: Dictionary) -> bool:
	if not ["id", "zone", "client", "mdl", "nom", "label", "status"].all(func(k: String) -> bool: return o.get(k) is String) \
			or not ["slot", "color", "step", "devis", "taux"].all(func(k: String) -> bool: return o.get(k) is float and is_finite(o[k])):
		return false
	if not o.status in ["arrive", "new", "wip"] or Catalogues.voiture(o.mdl).is_empty() or not o.get("items") is Array or (o.items as Array).is_empty() or (o.items as Array).size() > 20:
		return false
	var t := Catalogues.tuning()
	return o.items.all(func(it: Variant) -> bool:
		if not it is Dictionary:
			return false
		match it.get("k"):
			"part":
				return it.get("id") is String and not ReglesTuning.piece(it.id).is_empty()
			"paint":
				return it.get("f") is String and t.peintures.has(it.f) and it.get("c") is float and (it.get("c2") == null or it.c2 is float)
			"wrap":
				return it.get("t") is String and t.films.has(it.t) and it.get("c") is float
			"wheels":
				return it.get("m") is String and t.jantes.has(it.m) and it.get("i") is float and it.i >= 12.0 and it.i <= 22.0 and it.get("c") is float
		return false)


func lire_commande(m: Dictionary) -> void:
	var o: Dictionary = m.o
	if not lisible(o) or not session.jeu.atelier.garages.has(o.zone) or m.place.size() != 3 or not m.place.all(func(x: Variant) -> bool: return x is float and absf(x) < MessagesReseau.MONDE) \
			or not m.f.all(func(x: Variant) -> bool: return x is float):
		return
	for k: String in ["slot", "color", "step"]:
		o[k] = int(o[k])
	for it: Dictionary in o.items:
		for k: String in ["i", "c", "c2"]:
			if it.get(k) != null:
				it[k] = int(it[k])
	o.resp = o.get("resp") if o.get("resp") in ["h", "g"] else ""
	o.cfg = ReglesTuning.nettoyer(o.get("cfg"))
	o.merge({"steps": ClientsTuning.etapes_de(o), "q": [], "ot0": 0.0})
	o.step = clampi(o.step, 0, (o.steps as Array).size())
	var c := _clients()
	var ici := c.par_id(o.id)
	GestesTuning.de(session.jeu).recus[o.id] = {"i": o.step, "f": m.f.map(func(x: float) -> int: return int(x)), "ouvert": m.ouvert}
	c.montrer(ici, o, m.place)


func lire_presents(ids: Array) -> void:
	var c := _clients()
	for o: Dictionary in c.commandes.duplicate():
		if not o.id in ids:
			GestesTuning.de(session.jeu).recus.erase(o.id)
			_cibles.erase(o.id)
			c._partir(o)


## Position d'une voiture de tuning ; faux si ce n'en est pas une.
func position(id: String, place: Array) -> bool:
	if _clients().par_id(id).is_empty():
		return false
	_cibles[id] = place
	return true


func avancer_invite(delta: float) -> void:
	for id: String in _cibles.keys():
		var o := _clients().par_id(id)
		var v := _clients().voiture_de(o) if not o.is_empty() else null
		if v == null:
			_cibles.erase(id)
			continue
		var c: Array = _cibles[id]
		var la := Vector2(c[0], c[1])
		var ici := Vector2(v.position.x, v.position.z)
		var k := 1.0 - exp(-10.0 * delta)
		if ici.distance_to(la) > 15.0 or ici.distance_to(la) < 0.01:
			ici = la
			k = 1.0
			_cibles.erase(id)
		var q := ici.lerp(la, k)
		v.placer(Vector3(q.x, v.position.y, q.y), lerp_angle(v.physique.ry, c[2], k))
