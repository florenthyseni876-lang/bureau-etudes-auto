class_name Gestion
extends RefCounted
## Suivi de gestion d'un garage à soi (portage de js/65-meca-gestion.js, MWGEST, en solo) :
##   1. REGISTRE des voitures rendues (150 en détail) : client, voiture, travaux, qui, temps, retard, facture, coût des
##      pièces, marge, note, erreurs, retour sous garantie ; filtres et tris.
##   2. RENTABILITÉ de chaque personne sur une période : CA, pièces, salaire chargé (+45 %, au prorata des jours), marge
##      nette, CA par heure, occupation, erreurs, retards, évolution, et un verdict expliqué. L'accueil est jugé sur une
##      estimation : la part des clients « en plus », réduite du temps où l'atelier était plein.
##   3. TABLEAU DE BORD : recettes et charges du compte par catégorie, bénéfice, part du joueur et des employés, ce que le
##      garage rapporte sans le joueur, travaux les plus rentables.
##   RETOUR SOUS GARANTIE : pièce oubliée ou panne non résolue → le client revient 1 à 3 jours plus tard, le travail est
##   refait gratuitement et son coût est imputé à celui qui s'était trompé ; il abandonne au bout de 10 jours.
## État (section « carriere », clé « pat.gest ») : {zid: {depuis, seq, reg, jours: {d: {p, ch, rx, pl, arr, ix, fx}}, pers, gar, hors}}.

const REG_MAX := 150
const COPIE_MAX := 4 * 1024 * 1024      ## octets : copie reçue de l'hôte, une fois décompressée
const JOURS_MAX := 400
const CHARGES_SAL := 0.45
const PART_ACCUEIL := 1.0 - 0.8 / 1.1   ## js/60 : intervalle × 0,8 avec accueil, × 1,1 sans
const GAR_DELAI := [1, 3]
const GAR_ABANDON := 10
const MOI := "p:moi"
const CAT := {"entretien": "Entretien", "freinage": "Freinage", "liaison": "Liaison au sol", "moteur": "Moteur", "transmission": "Transmission",
	"electricite": "Électricité", "diagnostic": "Diagnostic", "preparation": "Préparation"}
const PERIODES := {"jour": "aujourd'hui", "sem": "7 derniers jours", "mois": "30 derniers jours", "ex": "exercice en cours", "tout": "depuis le début du suivi"}
const P0 := {"n": 0, "ca": 0.0, "achat": 0.0, "gar": 0.0, "min": 0.0, "note": 0, "err": 0, "late": 0, "pres": 0, "occ": 0, "sal": 0.0, "an": 0, "aca": 0.0, "am": 0.0}

var carriere: Carriere
var rnd: Callable = func() -> float: return randf()
var copie := {}               ## chez l'autre joueur : son suivi, reçu et seulement lu ({} : le nôtre) ; voir exporter
var garantie_active := true   ## faux : pas de retour sous garantie (tests)


func _init(car: Carriere = null) -> void:
	carriere = car


static func r2(x: float) -> float:
	return ReglesAtelier.r2(x)


## Montant sans centimes (js/65 fmt) ; `signe` : + ou − devant (fmtS).
static func eu(x: float, signe := false) -> String:
	var v := ReglesAtelier.rond(absf(x) if signe else x)
	return ("" if not signe or x == 0.0 else ("+" if x > 0.0 else "−")) + Partie.euros(v).replace(",00", "")


static func pct(x: float) -> String:
	return "%d %%" % int(ReglesAtelier.rond(x * 100.0))


static func nombre(x: float, pas := 0.01) -> String:
	var v := snappedf(x, pas)
	return str(int(v)) if v == floorf(v) else str(v).replace(".", ",")


static func duree(m: float) -> String:
	return "%d h %02d" % [int(m / 60.0), int(ReglesAtelier.rond(fmod(m, 60.0)))] if m >= 60.0 else "%d min" % int(ReglesAtelier.rond(m))


static func est_joueur(q: String) -> bool:
	return q.begins_with("p:")


# ═══════════ État ═══════════

func G(zid: String) -> Dictionary:
	if not copie.is_empty():
		return copie.g
	var gs: Dictionary = carriere.patron.etat.gest
	if not gs.has(zid):
		gs[zid] = {"depuis": Partie.jour, "jours": {}}
	var g: Dictionary = gs[zid]
	for k: String in ["reg", "gar"]:
		if not g.get(k) is Array:
			g[k] = []
	if not g.get("pers") is Dictionary:
		g.pers = {}
	if not g.has("seq"):
		g.seq = 0
		g.hors = 0
	return g


func J(zid: String, d: int) -> Dictionary:
	var jours: Dictionary = G(zid).jours
	var k := str(d)
	if not jours.has(k):
		jours[k] = {"p": {}, "ch": {}, "rx": {}, "pl": [0, 0], "arr": 0, "ix": 0.0, "fx": 0.0}
	var j: Dictionary = jours[k]
	if not j.has("pl"):
		j.pl = [0, 0]
	return j


static func P(j: Dictionary, qui: String) -> Dictionary:
	if not (j.p as Dictionary).has(qui):
		j.p[qui] = P0.duplicate()
	var p: Dictionary = j.p[qui]
	if not p.has("am"):
		p.merge(P0)
	return p


## Copie à montrer à l'ami (js/65 snapshot), en texte compressé : ce suivi, l'équipe actuelle, le début de l'exercice. `nom` : le nôtre.
func exporter(zid: String, nom: String, ami: String) -> String:
	var g := _avec_equipe(zid).duplicate()
	for q: String in ["reg", "jours", "pers", "gar"]:
		g[q] = g[q].duplicate()
	var equipe := _staff(zid).map(func(e: Dictionary) -> Dictionary: return {"id": e.id, "nom": e.nom, "poste": e.poste, "salaire": e.salaire, "jour": e.jour, "etat": e.etat})
	var d := {"z": zid, "nom": nom, "moi": ami, "g": g, "staff": equipe, "ex": int(carriere.c.soc[zid].ex.debut) if carriere.c.soc.has(zid) else 1}
	return Marshalls.raw_to_base64(JSON.stringify(d).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))


## Copie reçue ; faux si elle est illisible (l'autre jeu peut envoyer n'importe quoi).
func importer(texte: String) -> bool:
	var octets := Marshalls.base64_to_raw(texte)
	if octets.is_empty():
		return false
	var json := JSON.new()
	if json.parse(octets.decompress_dynamic(COPIE_MAX, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()) != OK or not json.data is Dictionary:
		return false
	var d: Dictionary = json.data
	if not (d.get("z") is String and d.get("nom") is String and d.get("moi") is String and d.get("staff") is Array and d.get("ex") is float and d.get("g") is Dictionary):
		return false
	var g: Dictionary = d.g
	if not (g.get("reg") is Array and g.get("gar") is Array and g.get("jours") is Dictionary and g.get("pers") is Dictionary and g.get("depuis") is float and g.get("hors") is float):
		return false
	copie = d
	return true


func _staff(zid: String) -> Array:
	if not copie.is_empty():
		return copie.staff
	return carriere.employes.staff(zid) if carriere.employes else []


## Noms et postes tenus à jour avec l'équipe actuelle (js/65 withStaff).
func _avec_equipe(zid: String) -> Dictionary:
	var g := G(zid)
	if not copie.is_empty():
		return g
	for e: Dictionary in _staff(zid):
		g.pers[e.id] = {"nom": e.nom, "poste": e.poste, "jour": e.jour, "salaire": e.salaire}
	return g


func nom_de(zid: String, q: String) -> String:
	if q == (MOI if copie.is_empty() else str(copie.moi)):
		return "Vous"
	if q == MOI:
		return str(copie.nom)
	return str(G(zid).pers.get(q, {}).get("nom", "?"))


func poste_de(zid: String, q: String) -> String:
	return "patron" if q == MOI else str(G(zid).pers.get(q, {}).get("poste", ""))


static func nom_poste(po: String) -> String:
	return "Patron" if po == "patron" else "Associé" if po == "associe" else str(ReglesEmployes.poste(po).get("nom", po))


func est_accueil(zid: String, q: String) -> bool:
	return bool(ReglesEmployes.poste(poste_de(zid, q)).get("accueil", false))


# ═══════════ Inscription d'une voiture rendue ═══════════

## Type de travail : la compétence de la pièce la plus longue à poser (js/65 mainCat).
static func categorie(ids: Array) -> String:
	var best := "entretien"
	var mo := -1.0
	for id: String in ids:
		var p := Catalogues.piece(id)
		if not p.is_empty() and float(p.mo) > mo:
			mo = float(p.mo)
			best = str(p.comp)
	return best


static func _nom_piece(id: String) -> String:
	return str(Catalogues.piece(id).get("nom", id)).to_lower()


static func libelle(su: Dictionary, ids: Array) -> String:
	if su.get("garantie") != null:
		return "Retour sous garantie"
	if su.get("type") != "symptome":
		return str(su.get("nom", "Travaux"))
	if ids.is_empty():
		return "Panne : diagnostic"
	var c := categorie(ids)
	for id: String in ids:
		if str(Catalogues.piece(id).get("comp", "")) == c:
			return "Panne : " + _nom_piece(id)
	return "Panne : " + _nom_piece(str(ids[0]))


## Inscrit une voiture rendue (js/65 record). `job.suivi` vient de l'atelier (Atelier.suivi_de).
func inscrire(job: Dictionary, qui := MOI) -> Dictionary:
	var zid := str(job.get("zone", ""))
	if job.get("noir") or not job.get("suivi") is Dictionary or not carriere.possede(zid):
		return {}
	var g := _avec_equipe(zid)
	var su: Dictionary = job.suivi
	var d := Partie.jour
	var equipe: bool = job.get("staff", false)
	var ids: Array = job.get("travaux", [])
	var gar: Variant = su.get("garantie")
	# encaissé : la facture (employé), ou la paie du joueur à son compte, pourboire compris ; garantie : rien
	var encaisse := 0.0 if gar != null else (r2(float(job.get("facture", 0.0))) if equipe else r2(float(job.get("pay", 0.0)) + float(job.get("avance", 0.0))))
	var minutes := float(su.get("travail", 0.0)) if equipe else maxf(0.0, float(su.fin) - float(su.get("t1", su.ot0)))
	var besoin: Array = su.get("besoin", [])
	g.seq = int(g.seq) + 1
	var rec := {"n": g.seq, "id": job.id, "d": d, "h": Partie.minute, "client": job.client, "voiture": job.voiture, "an": su.get("an"),
		"plaque": job.plaque, "km": job.km, "lib": libelle(su, ids), "cat": categorie(ids + besoin), "travaux": ids.duplicate(), "qui": qui,
		"min": ReglesAtelier.rond(minutes), "sejour": maxf(0.0, float(su.fin) - float(su.ot0)), "retard": float(su.get("retard", 0.0)),
		"facture": 0.0 if gar != null else r2(float(job.get("facture", 0.0))), "encaisse": encaisse, "pieces": r2(float(job.get("pieces", 0.0))),
		"mo": r2(float(job.get("mainOeuvre", 0.0))), "achat": float(su.get("achat", 0.0)), "marge": r2(encaisse - float(su.get("achat", 0.0))),
		"note": int(job.get("note", 0)), "manque": su.get("manque", []), "inut": su.get("inut", []), "err": su.get("err"),
		"nonResolu": not bool(job.get("resolu", true)), "garantie": gar, "acc": su.get("acc"), "retour": null}
	(g.reg as Array).append(rec)
	while (g.reg as Array).size() > REG_MAX:
		(g.reg as Array).pop_front()
		g.hors = int(g.hors) + 1
	var j := J(zid, d)
	var p := P(j, qui)
	p.n = int(p.n) + 1
	p.ca = r2(float(p.ca) + encaisse)
	p.min = float(p.min) + float(rec.min)
	p.note = int(p.note) + int(rec.note)
	if rec.err != null or not (rec.manque as Array).is_empty() or not (rec.inut as Array).is_empty() or rec.nonResolu:
		p.err = int(p.err) + 1
	if float(rec.retard) > 0.0:
		p.late = int(p.late) + 1
	if gar != null:   # le coût du retour est imputé à celui qui s'était trompé
		var fautif := qui
		for x: Dictionary in g.reg:
			if int(x.n) == int(gar):
				fautif = str(x.qui)
				x.retour = {"statut": "fait", "d": d, "cout": rec.achat, "min": rec.min}
		for x: Dictionary in g.gar:
			if int(x.n) == int(gar):
				fautif = str(x.qui)
		var pf := P(j, fautif)
		pf.gar = r2(float(pf.gar) + float(rec.achat))
		g.gar = (g.gar as Array).filter(func(x: Dictionary) -> bool: return int(x.n) != int(gar))
	else:
		p.achat = r2(float(p.achat) + float(rec.achat))
	if rec.acc != null:
		var pa := P(j, str(rec.acc))
		pa.an = int(pa.an) + 1
		pa.aca = r2(float(pa.aca) + encaisse)
		pa.am = r2(float(pa.am) + float(rec.marge))
	if garantie_active and gar == null and not besoin.is_empty():
		var due := d + int(GAR_DELAI[0]) + int(floor(float(rnd.call()) * (int(GAR_DELAI[1]) - int(GAR_DELAI[0]) + 1)))
		(g.gar as Array).append({"n": rec.n, "qui": qui, "due": due, "ids": besoin.duplicate(), "client": rec.client, "plaque": rec.plaque, "km": rec.km,
			"mdl": su.get("mdl", ""), "couleur": su.get("couleur", 0xe0e0e0), "voiture": rec.voiture, "etat": "prevu"})
		rec.retour = {"statut": "prevu", "d": due}
	return rec


# ═══════════ Relevés : minute, jour, compte, affluence ═══════════

## Présence et occupation des employés, minutes passées sur chaque voiture (heures d'ouverture).
func minute(zid: String) -> void:
	var j := J(zid, Partie.jour)
	for e: Dictionary in _staff(zid):
		if e.etat == "absent":
			continue
		var p := P(j, str(e.id))
		p.pres = int(p.pres) + 1
		if e.get("car") != null:
			p.occ = int(p.occ) + 1
			var o: Dictionary = carriere.jeu.atelier.ordre_par_id(str(e.car))
			if not o.is_empty():
				o.travail_min = int(o.get("travail_min", 0)) + 1


## Un client aurait pu venir : atelier plein ou non (js/65 plein).
func plein(zid: String, est_plein: bool) -> void:
	var pl: Array = J(zid, Partie.jour).pl
	pl[0 if est_plein else 1] = int(pl[0 if est_plein else 1]) + 1


## Chaque matin : salaire chargé de la veille, ménage des vieux jours.
func jour_suivant(d: int) -> void:
	for zid: String in carriere.garages_possedes():
		var l := _staff(zid)
		if not l.is_empty():
			_avec_equipe(zid)
			var j := J(zid, d - 1)
			for e: Dictionary in l:
				var p := P(j, str(e.id))
				p.sal = r2(float(p.sal) + float(e.salaire) / 30.0 * (1.0 + CHARGES_SAL))
	for zid: String in carriere.patron.etat.gest:
		var jours: Dictionary = G(zid).jours
		for k: String in jours.keys():
			if int(k) < d - JOURS_MAX:
				jours.erase(k)


# ═══════════ Retours sous garantie ═══════════

## Fait revenir les clients attendus (js/65 garantieTick, toutes les 10 minutes) : chez l'équipe, sinon chez le joueur.
func retours() -> void:
	for zid: String in (carriere.patron.etat.gest as Dictionary).keys():
		var g := G(zid)
		for o: Dictionary in (g.gar as Array).duplicate():
			if o.etat == "encours":
				if carriere.jeu.atelier.ordre_par_id(str(o.get("car", ""))).is_empty():
					_clore(g, o, "abandon")   # reparti sans être servi
				continue
			if Partie.jour < int(o.due) or not PrechauffageVoitures.pret(carriere.jeu):
				continue
			if Partie.jour > int(o.due) + GAR_ABANDON or not carriere.possede(zid):
				_clore(g, o, "abandon")
				continue
			if carriere.jeu.atelier.pont_se_libere(zid):
				continue   # dans quelques secondes
			var opt := {"travaux": o.ids, "nom": "Retour sous garantie : " + ", ".join((o.ids as Array).map(_nom_piece)),
				"garantie": {"rec": o.n}, "client": o.client, "plaque": o.plaque, "km": o.km, "mdl": o.mdl, "couleur": o.couleur}
			var c := {} if carriere.employes.joueur_gene(zid, "garantie") else carriere.employes.client(zid, opt)
			if c.is_empty() and str(carriere.employeur().get("zone")) == zid:
				var a := carriere.jeu.atelier
				var ga: GarageAtelier = a.garages.get(zid)
				if a.ouvert() and ga and ga.place_libre(carriere.jeu.voitures) >= 0:
					c = a.faire_venir_client(false, opt, zid)
			if c.is_empty():
				continue   # pas de place : on réessaie
			o.etat = "encours"
			o.car = c.id
			for x: Dictionary in g.reg:
				if int(x.n) == int(o.n):
					x.retour = {"statut": "encours", "d": Partie.jour}
			Interface.notifier("%s revient avec sa %s : retour sous garantie (le travail est refait gratuitement)." % [o.client, o.voiture], "attention")


func _clore(g: Dictionary, o: Dictionary, statut: String) -> void:
	for x: Dictionary in g.reg:
		if int(x.n) == int(o.n):
			x.retour = {"statut": statut, "d": Partie.jour}
	(g.gar as Array).erase(o)


## Un retour est attendu aujourd'hui : l'équipe lui garde un pont, deux jours au plus (js/65 garantieDue).
func garantie_due(zid: String) -> bool:
	return (G(zid).gar as Array).any(func(o: Dictionary) -> bool: return o.etat == "prevu" and int(o.due) <= Partie.jour and Partie.jour <= int(o.due) + 1)


# ═══════════ Périodes et sommes ═══════════

func periode(zid: String, k: String) -> Dictionary:
	var t := Partie.jour
	var dep := int(G(zid).depuis)
	var de := dep
	match k:
		"jour":
			de = t
		"sem":
			de = t - 6
		"mois":
			de = t - 29
		"ex":
			var s: Dictionary = carriere.c.soc.get(zid, {}) if copie.is_empty() else {"ex": {"debut": copie.ex}}
			if not s.is_empty():
				de = int(s.ex.debut)
	de = maxi(de, dep)
	return {"de": de, "a": t, "jours": t - de + 1, "txt": PERIODES.get(k, "")}


func somme_personne(zid: String, qui: String, de: int, a: int) -> Dictionary:
	var s := P0.duplicate()
	var jours: Dictionary = G(zid).jours
	for k: String in jours:
		if int(k) < de or int(k) > a or not (jours[k].p as Dictionary).has(qui):
			continue
		for f: String in s:
			s[f] = float(s[f]) + float(jours[k].p[qui].get(f, 0))
	if a == Partie.jour and not est_joueur(qui):   # le salaire du jour, au prorata de la journée écoulée
		for e: Dictionary in _staff(zid):
			if e.id == qui:
				s.sal = float(s.sal) + float(e.salaire) / 30.0 * (1.0 + CHARGES_SAL) * clampf(Partie.minute / 1440.0, 0.0, 1.0)
	for f: String in s:
		s[f] = r2(float(s[f]))
	return s


func somme_garage(zid: String, de: int, a: int) -> Dictionary:
	var s := {"ch": {}, "rx": {}, "pl": [0, 0], "arr": 0, "ix": 0.0, "fx": 0.0}
	var jours: Dictionary = G(zid).jours
	for k: String in jours:
		if int(k) < de or int(k) > a:
			continue
		var j: Dictionary = jours[k]
		for q: String in ["ch", "rx"]:
			for c: String in j[q]:
				s[q][c] = r2(float(s[q].get(c, 0.0)) + float(j[q][c]))
		var pl: Array = j.get("pl", [0, 0])
		s.pl[0] = int(s.pl[0]) + int(pl[0])
		s.pl[1] = int(s.pl[1]) + int(pl[1])
		s.arr = int(s.arr) + int(j.get("arr", 0))
		s.ix = float(s.ix) + float(j.get("ix", 0.0))
		s.fx = float(s.fx) + float(j.get("fx", 0.0))
	return s


static func _part_plein(pl: Array) -> float:
	var t := float(pl[0]) + float(pl[1])
	return float(pl[0]) / t if t > 0.0 else 0.0


## Personnes à montrer : l'équipe actuelle, puis tous ceux des comptes de la période.
func _personnes(zid: String, de: int, a: int) -> Array:
	var l := _staff(zid).map(func(e: Dictionary) -> String: return str(e.id))
	var jours: Dictionary = G(zid).jours
	for k: String in jours:
		if int(k) >= de and int(k) <= a:
			for q: String in jours[k].p:
				if not l.has(q):
					l.append(q)
	return l


# ═══════════ Rentabilité ═══════════

## Pas des graphiques selon l'ancienneté du suivi : par jour, par semaine, puis par 30 jours (js/65 pas).
func pas(zid: String) -> Dictionary:
	var n := Partie.jour - int(G(zid).depuis) + 1
	if n <= 21:
		return {"len": 1, "nb": mini(14, n), "nom": "jour"}
	if n <= 120:
		return {"len": 7, "nb": mini(8, ceili(n / 7.0)), "nom": "semaine"}
	return {"len": 30, "nb": mini(6, ceili(n / 30.0)), "nom": "période de 30 jours"}


func _tranches(zid: String) -> Array:
	var st := pas(zid)
	var l := []
	for i in int(st.nb):
		var r := int(st.nb) - 1 - i
		var a := Partie.jour - int(st.len) * r
		l.append({"de": a - int(st.len) + 1, "a": a, "lab": "J%d" % a if int(st.len) == 1 else (("cette sem." if int(st.len) == 7 else "en cours") if r == 0 else "−%d" % r)})
	return l


## Une personne sur la période k (« emb » : depuis l'embauche) ; ca_h : CA par heure moyen des mécaniciens (js/65 rentOf).
func rentabilite(zid: String, qui: String, k: String, ca_h := -1.0) -> Dictionary:
	if ca_h < 0.0:
		ca_h = ca_heure_equipe(zid, k)
	var g := _avec_equipe(zid)
	var per := periode(zid, "tout" if k == "emb" else k)
	var present := est_joueur(qui) or _staff(zid).any(func(e: Dictionary) -> bool: return e.id == qui)
	if k == "emb" and g.pers.get(qui, {}).has("jour"):
		var de := maxi(int(g.pers[qui].jour), int(g.depuis))
		per = {"de": de, "a": Partie.jour, "jours": Partie.jour - de + 1, "txt": "depuis l'embauche"}
	var s := somme_personne(zid, qui, int(per.de), int(per.a))
	var acc := est_accueil(zid, qui)
	var n := int(s.n)
	var r := {"qui": qui, "nom": nom_de(zid, qui), "poste": poste_de(zid, qui), "present": present, "per": per, "s": s, "recep": acc, "player": est_joueur(qui),
		"n": n, "ca": float(s.ca), "achat": r2(float(s.achat) + float(s.gar)), "gar": float(s.gar), "sal": float(s.sal), "note": r2(float(s.note) / n) if n > 0 else 0.0,
		"tErr": float(s.err) / n if n > 0 else 0.0, "tLate": float(s.late) / n if n > 0 else 0.0, "occ": float(s.occ) / float(s.pres) if float(s.pres) > 0.0 else 0.0}
	if acc:
		var tp := _part_plein(somme_garage(zid, int(per.de), int(per.a)).pl)
		var k2 := PART_ACCUEIL * (1.0 - tp)
		r.estim = {"voitures": int(s.an), "ca": s.aca, "marge": s.am, "plein": tp, "apport": r2(k2 * float(s.am)), "caApport": r2(k2 * float(s.aca))}
		r.ca = r.estim.caApport
		r.brut = r.estim.apport
	else:
		r.brut = r2(float(s.ca) - float(s.achat) - float(s.gar))
	r.marge = r2(float(r.brut) - float(s.sal))
	r.ratio = float(r.brut) / float(s.sal) if float(s.sal) > 0.0 else NAN
	r.caH = float(s.ca) / (float(s.min) / 60.0) if float(s.min) > 0.0 else 0.0
	r.serie = _tranches(zid).map(func(t: Dictionary) -> Dictionary:
		var x := somme_personne(zid, qui, t.de, t.a)
		var b := PART_ACCUEIL * (1.0 - _part_plein(somme_garage(zid, t.de, t.a).pl)) * float(x.am) if acc else float(x.ca) - float(x.achat) - float(x.gar)
		return {"lab": t.lab, "v": r2(b - float(x.sal))})
	r.verdict = verdict(r, ca_h)
	return r


## Verdict expliqué (js/65 verdict) : k = ok | warn | bad | tot | patron.
static func verdict(r: Dictionary, ca_h: float) -> Dictionary:
	if r.player:
		return {"k": "patron", "txt": "Le patron", "why": "Votre propre travail : sa marge revient directement au garage."}
	var OK := "Rentable"
	var WARN := "À surveiller"
	var BAD := "Coûte plus qu'il ne rapporte"
	var TOT := "Trop tôt pour juger"
	var marge := float(r.marge)
	var sal := float(r.sal)
	if sal <= 0.0 and int(r.n) == 0:
		return {"k": "tot", "txt": TOT, "why": "Aucune journée complète ni voiture sur cette période."}
	if r.recep:
		var e: Dictionary = r.estim
		if marge >= 0.0:
			return {"k": "ok", "txt": OK, "why": "Les clients accueillis rapportent environ %s de marge en plus, pour %s de salaire chargé." % [eu(e.apport), eu(sal)]}
		var w := "l'apport estimé (%s) ne couvre pas son salaire chargé (%s)." % [eu(e.apport), eu(sal)]
		if float(e.plein) > 0.5:
			w = "l'atelier était plein %s du temps : un accueil n'amène pas de clients en plus si les ponts sont occupés." % pct(e.plein)
		elif int(e.voitures) == 0:
			w = "aucun client accueilli sur la période."
		return {"k": "warn", "txt": WARN, "why": w} if marge > -0.25 * sal else {"k": "bad", "txt": BAD, "why": w}
	if int(r.n) == 0:
		var w := "Aucune voiture rendue sur la période."
		if float(r.occ) < 0.15 and float(r.s.pres) > 0.0:
			w = "Aucune voiture rendue : l'atelier n'a presque pas eu de travail pour lui (ce n'est pas forcément sa faute)."
		return {"k": "bad", "txt": BAD, "why": w} if sal > 0.0 else {"k": "tot", "txt": TOT, "why": w}
	var raisons := []
	if ca_h > 0.0 and float(r.caH) < ca_h * 0.75:
		raisons.append("plus lent que l'équipe (%s/h contre %s/h)" % [eu(r.caH), eu(ca_h)])
	if float(r.tErr) >= 0.2:
		raisons.append("erreurs fréquentes (%s des voitures%s)" % [pct(r.tErr), (", %s de retours sous garantie" % eu(r.gar)) if float(r.gar) > 0.0 else ""])
	if float(r.note) > 0.0 and float(r.note) < 3.5:
		raisons.append("clients peu satisfaits (note %s/5)" % nombre(r.note, 0.1))
	if float(r.tLate) >= 0.3:
		raisons.append("retards fréquents (%s des voitures)" % pct(r.tLate))
	if float(r.occ) < 0.35 and float(r.s.pres) > 120.0:
		raisons.append("peu de travail à l'atelier (occupé %s du temps)" % pct(r.occ))
	var liste := " : " + " ; ".join(raisons) if not raisons.is_empty() else ""
	if marge > 0.0 and raisons.is_empty():
		return {"k": "ok", "txt": OK, "why": "Rapporte %s de plus que ce qu'il coûte (%s)." % [eu(marge), nombre(r2(r.ratio)) + " fois son salaire chargé" if not is_nan(r.ratio) else "pas encore de salaire compté"]}
	if marge > 0.0:
		return {"k": "warn", "txt": WARN, "why": "Rentable (%s) mais%s." % [eu(marge, true), liste]}
	var grave := float(r.tErr) >= 0.4 or (float(r.note) > 0.0 and float(r.note) < 3.0)
	if not grave and marge > -0.25 * maxf(1.0, sal):
		return {"k": "warn", "txt": WARN, "why": "Couvre presque son coût (%s)%s." % [eu(marge, true), liste]}
	return {"k": "bad", "txt": BAD, "why": "%s sur la période%s." % [eu(marge, true), liste]}


## CA par heure de travail, moyenne des mécaniciens (js/65 teamOf).
func ca_heure_equipe(zid: String, k: String) -> float:
	var per := periode(zid, "tout" if k == "emb" else k)
	var ca := 0.0
	var mn := 0.0
	_avec_equipe(zid)
	for q: String in _personnes(zid, per.de, per.a):
		if est_joueur(q) or est_accueil(zid, q):
			continue
		var s := somme_personne(zid, q, per.de, per.a)
		ca += float(s.ca)
		mn += float(s.min)
	return ca / (mn / 60.0) if mn > 0.0 else 0.0


## Toute l'équipe, puis le joueur ; les plus rentables d'abord (js/65 equipe).
func equipe(zid: String, k: String) -> Array:
	var ca_h := ca_heure_equipe(zid, k)
	var per := periode(zid, "tout" if k == "emb" else k)
	var l := []
	for q: String in _personnes(zid, per.de, per.a):
		var r := rentabilite(zid, q, k, ca_h)
		if r.present or int(r.n) > 0 or float(r.sal) > 0.0:
			l.append(r)
	return Entretien.tri_stable(l, func(r: Dictionary) -> float: return (1e12 if r.player else 0.0) - float(r.marge))


# ═══════════ Tableau de bord ═══════════

func bord(zid: String, k: String) -> Dictionary:
	var g := _avec_equipe(zid)
	var per := periode(zid, k)
	var sg := somme_garage(zid, per.de, per.a)
	var joueur := {"n": 0, "ca": 0.0}
	var employes := {"n": 0, "ca": 0.0}
	var joueurs := 0
	for q: String in _personnes(zid, per.de, per.a):
		var s := somme_personne(zid, q, per.de, per.a)
		var o := joueur if est_joueur(q) else employes
		joueurs += 1 if est_joueur(q) else 0
		o.n = int(o.n) + int(s.n)
		o.ca = r2(float(o.ca) + float(s.ca))
	var ca := r2(float(sg.rx.get("atelier", 0.0)) + float(sg.rx.get("autres", 0.0)))
	var charges := 0.0
	for c: String in sg.ch:
		charges += float(sg.ch[c])
	charges = r2(charges)
	var tr := {}
	var marge_joueur := 0.0
	var nb := 0
	for x: Dictionary in g.reg:
		if int(x.d) < int(per.de) or int(x.d) > int(per.a):
			continue
		nb += 1
		if est_joueur(str(x.qui)):
			marge_joueur += float(x.marge)
		if x.get("garantie") != null:
			continue
		if not tr.has(x.lib):
			tr[x.lib] = {"lib": x.lib, "n": 0, "ca": 0.0, "marge": 0.0, "min": 0.0}
		var t: Dictionary = tr[x.lib]
		t.n = int(t.n) + 1
		t.ca = r2(float(t.ca) + float(x.encaisse))
		t.marge = r2(float(t.marge) + float(x.marge))
		t.min = float(t.min) + float(x.min)
	var top := Entretien.tri_stable(tr.values(), func(t: Dictionary) -> float: return -float(t.marge)).slice(0, 6)
	for t: Dictionary in top:
		t.mH = float(t.marge) / (float(t.min) / 60.0) if float(t.min) > 0.0 else 0.0
	var serie := _tranches(zid).map(func(t: Dictionary) -> Dictionary:
		var x := somme_garage(zid, t.de, t.a)
		var rx := float(x.rx.get("atelier", 0.0)) + float(x.rx.get("autres", 0.0))
		var ch := 0.0
		for c: String in x.ch:
			ch += float(x.ch[c])
		return {"lab": t.lab, "ca": r2(rx), "ch": r2(ch), "b": r2(rx - ch)})
	return {"per": per, "ca": ca, "atelier": float(sg.rx.get("atelier", 0.0)), "autresRx": float(sg.rx.get("autres", 0.0)), "ch": sg.ch, "charges": charges,
		"benefice": r2(ca - charges), "sansVous": r2(ca - charges - marge_joueur), "joueur": joueur, "joueurs": joueurs, "employes": employes, "top": top, "serie": serie, "nRec": nb,
		"aff": {"arr": sg.arr, "parJour": r2(float(sg.arr) / maxf(1.0, float(per.jours))), "indice": r2(float(sg.ix) / float(sg.arr)) if int(sg.arr) > 0 else null},
		"vide": (g.jours as Dictionary).is_empty() and (g.reg as Array).is_empty()}


# ═══════════ Registre filtré ═══════════

static func erreurs(x: Dictionary) -> Array:
	var l := []
	for id: String in x.get("manque", []):
		l.append("pièce oubliée : " + _nom_piece(id))
	for id: String in x.get("inut", []):
		l.append("pièce inutile : " + _nom_piece(id))
	if x.get("nonResolu", false):
		l.append("panne non résolue")
	if x.get("err") != null and l.is_empty():
		l.append("pièce oubliée" if x.err == "oublie" else "pièce changée sans qu'on le demande")
	return l


## Voitures du registre (js/65 records). f = {per, qui, cat, note: bas|moyen|bon, err, retard, tri}.
func registre(zid: String, f := {}) -> Array:
	var per := periode(zid, str(f.get("per", "tout")))
	var cherche := str(f.get("q", "")).strip_edges().to_lower()      # client, plaque, modèle, travail ou personne
	var l := (G(zid).reg as Array).filter(func(x: Dictionary) -> bool:
		if int(x.d) < int(per.de) or int(x.d) > int(per.a):
			return false
		if str(f.get("qui", "")) != "" and x.qui != f.qui or str(f.get("cat", "")) != "" and x.cat != f.cat:
			return false
		match str(f.get("note", "")):
			"bas":
				if int(x.note) > 2:
					return false
			"moyen":
				if int(x.note) != 3:
					return false
			"bon":
				if int(x.note) < 4:
					return false
		if cherche != "" and not " ".join([str(x.client), str(x.plaque), str(x.voiture), str(x.lib), nom_de(zid, str(x.qui))]).to_lower().contains(cherche):
			return false
		return not (f.get("err", false) and erreurs(x).is_empty()) and not (f.get("retard", false) and float(x.retard) <= 0.0))
	var cles := {"marge": func(x: Dictionary) -> float: return -float(x.marge), "margeAsc": func(x: Dictionary) -> float: return float(x.marge),
		"facture": func(x: Dictionary) -> float: return -float(x.facture), "note": func(x: Dictionary) -> float: return float(x.note) * 1e6 - float(x.n),
		"temps": func(x: Dictionary) -> float: return -float(x.min)}
	return Entretien.tri_stable(l, cles.get(str(f.get("tri", "date")), func(x: Dictionary) -> float: return -float(x.n)))
