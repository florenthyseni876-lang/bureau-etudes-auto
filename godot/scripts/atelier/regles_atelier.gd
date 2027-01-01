class_name ReglesAtelier
extends RefCounted
## Règles de l'atelier, sans scène (portage de js/41-meca-travaux.js, MWJ) : arrivée d'un client et de sa voiture (makeCar,
## chooseJob), devis (quote), évaluation du travail rendu (evalJob : facture, note, expérience), paie (js/42 MWC.payFor),
## réputation, niveaux de compétence. Tout est statique et déterministe pour un générateur aléatoire donné, ce qui
## permet de comparer chiffre à chiffre avec la version web (tests/domaines/atelier_references.json).
##
## Un ORDRE de réparation est un dictionnaire JSON simple (enregistré tel quel dans la sauvegarde), mêmes champs que la
## voiture cliente de js/41 : {id, zone, pont, client, marque, modele, kind, mdl, an, couleur, plaque, km, fp, taux, rend,
## arrive, ot0, promis, type ("travaux" | "symptome"), ordre: [pièces], symp: {id, txt, c, dn} | null, nom, parts: {id: {u, u0, na}},
## st: {capot, lifted, av, ar}, insp, rem, done, reemp, clues, codes, essai, comp, avance, ni, auto}.

const SEUIL := 75                ## js/41 SEUIL : une pièce usée à 75 % ou plus est « à remplacer »
const XP_K := 2.0                ## js/41 XP_K : multiplicateur d'expérience par voiture rendue
const INV_MAX := 12              ## js/41 INV_MAX
const OUVERTURE := 480           ## js/41 OPEN0 : 8 h
const FERMETURE := 1140          ## js/41 OPEN1 : 19 h
const PATIENCE := 420            ## js/41 : minutes d'ouverture qu'un client accepte d'attendre à l'accueil
const FILE_MAX := 3              ## js/41 FILE_MAX0
const ABANDON := 2200            ## js/41 onMinute : au-delà (minutes d'ouverture), le client reprend sa voiture
const ANNEE := 2026              ## js/41 makeCar : année courante du jeu
## Facteur de prix des pièces par garage (js/41 makeCar, fp) : le prestige facture plus cher.
const FACTEUR_ZONE := {"garage3": 1.5, "garage4": 1.35, "garage7": 1.25, "garage6": 1.1}
## Kilométrage des voitures par garage (js/41 KMR).
const KMR := {"garage1": [45000, 210000], "garage2": [10000, 120000], "garage3": [6000, 70000], "garage4": [4000, 50000],
	"garage5": [40000, 200000], "garage6": [20000, 160000], "garage7": [8000, 100000]}
## Minutes de jeu entre deux arrivées de clients, par garage (js/41 RYTHME).
const RYTHME := {"garage1": [8, 20], "garage2": [10, 24], "garage3": [18, 40], "garage4": [22, 46], "garage5": [10, 22],
	"garage6": [10, 24], "garage7": [14, 32]}
## « (e) » et « Il/elle » accordés au client, d'après sa civilité (« M. Fabre », « Mlle Benoît »).
static func accord(client: String, t: String) -> String:
	var elle := client.begins_with("Mme ") or client.begins_with("Mlle ")
	for x: Array in [["Il/elle", "Il", "Elle"], ["il/elle", "il", "elle"], ["(e)", "", "e"]]:
		t = t.replace(str(x[0]), str(x[2 if elle else 1]))
	return t


const CIVILITES := ["M.", "Mme", "M.", "Mme", "Mlle"]   ## js/41 CIV
## Couleurs des voitures clientes (js/41 COLS).
const COULEURS := [0xb03030, 0x2f5da8, 0xe8e8e8, 0x2a2a2e, 0x3f8a4a, 0xd8b22a, 0x7a7f88, 0xc86a1c, 0x6a3a8a]
## Pièces durables qu'on peut remonter d'occasion (js/41 REEMP).
const REEMPLOI := ["pneus", "batterie", "disq_av", "disq_ar", "amort", "alternateur", "demarreur", "injecteurs"]
## Pièces courantes de l'étagère (js/41 STOCK1).
const STOCK_COURANT := ["huile", "filtre_huile", "filtre_air", "filtre_hab", "essuie", "ampoules", "pneus", "batterie",
	"plaq_av", "plaq_ar", "liquide_frein", "bougies", "courroie_acc"]
const ZONES_PIECES := {"capot": "Sous le capot", "dessous": "Dessous (pont levé)", "roue": "Roues, freins et suspension", "cabine": "Habitacle et éclairage"}


# ═══════════ Arrondis identiques à la version web ═══════════

## Math.round de JavaScript (moitié vers +∞).
static func rond(x: float) -> float:
	return floor(x + 0.5)


## R2 de js/41 : arrondi au centime comme Math.round(x × 100) / 100.
static func r2(x: float) -> float:
	return floor(x * 100.0 + 0.5) / 100.0


# ═══════════ Catalogues ═══════════

static func piece(id: String) -> Dictionary:
	return Catalogues.piece(id)


static func modele_travaux(id: String) -> Array:
	for t: Array in Catalogues.modeles_travaux():
		if t[0] == id:
			return t
	return []


static func symptome(id: String) -> Dictionary:
	for y: Dictionary in Catalogues.symptomes():
		if y.id == id:
			return y
	return {}


static func facteur_type(kind: String) -> float:
	return float(Catalogues.donnees("travaux").get("kilometrage_facteurs", {}).get(kind, 1.0))   # js/41 KFAC


static func nom_competence(comp: String) -> String:
	return str(Catalogues.donnees("travaux").get("noms_competences", {}).get(comp, ReglesCarriere.nom_competence(comp)))      # la préparation (tuning) n'est que dans les métiers


static func competences() -> Array:
	return Catalogues.donnees("travaux").get("competences", [])


static func outils_catalogue() -> Dictionary:
	return Catalogues.donnees("travaux").get("outils", {})


## Niveau d'une compétence : 1 + ⌊√(xp / 50)⌋, au plus 10 (js/41 lv).
static func niveau(xp: float) -> int:
	return mini(10, 1 + int(floor(sqrt(maxf(0.0, xp) / 50.0))))


## Compétence liée à une pièce, à un modèle de travaux ou à un symptôme (js/41 skillOf).
static func competence_de(id: String) -> String:
	if not piece(id).is_empty():
		return str(piece(id).comp)
	var t := modele_travaux(id)
	if not t.is_empty():
		return str(piece(t[2][0]).comp)
	var y := symptome(id)
	return str(piece(y.c).comp) if not y.is_empty() else ""


# ═══════════ Devis (js/41 quote) ═══════════

## Ce qu'un garage facture pour ces pièces : {pieces, mo (minutes), mainOeuvre, facture, cout (prix d'achat)}.
static func devis(ids: Array, kind: String, taux: float, minutes_en_plus: float = 0.0) -> Dictionary:
	var pieces := 0.0
	var mo := minutes_en_plus
	var cout := 0.0
	for id: String in ids:
		var p := piece(id)
		if p.is_empty():
			continue
		pieces += r2(float(p.prix) * 1.3 * facteur_type(kind))
		mo += float(p.mo)
		cout += float(p.prix)
	var main_oeuvre := r2(mo / 60.0 * taux)
	return {"pieces": r2(pieces), "mo": mo, "mainOeuvre": main_oeuvre, "facture": r2(pieces + main_oeuvre), "cout": r2(cout)}


## Devis d'un ordre précis (voiture réelle) : mêmes prix que la facture d'un travail complet.
static func devis_ordre(c: Dictionary) -> Dictionary:
	var pieces := 0.0
	var mo := 0.0
	var lignes := []
	var ids: Array = c.ordre.duplicate()
	if c.get("symp") is Dictionary and not ids.has(c.symp.c):
		pass   # une panne se diagnostique d'abord : le devis ne donne que le diagnostic
	for id: String in ids:
		var prix := prix_facture(c, id)
		lignes.append({"id": id, "nom": PiecesAuto.nom(str(c.get("mdl", "")), id), "prix": prix, "mo": float(piece(id).mo)})
		pieces += prix
		mo += float(piece(id).mo)
	if c.get("symp") is Dictionary:
		mo += 15.0
	var main_oeuvre := r2(mo / 60.0 * float(c.taux))
	return {"lignes": lignes, "pieces": r2(pieces), "mo": mo, "mainOeuvre": main_oeuvre, "facture": r2(pieces + main_oeuvre)}


## Prix facturé d'une pièce sur cette voiture : prix catalogue du modèle × marge (1,3) × facteur du garage et du type.
static func prix_facture(c: Dictionary, id: String) -> float:
	return r2(PiecesAuto.prix(str(c.get("mdl", "")), id) * float(c.get("pm", 1.3)) * float(c.fp))


# ═══════════ Arrivée d'un client (js/41 makeCar, chooseJob) ═══════════

## Choisit le travail demandé. `ctx` : {employeur: {zone, niveauxAutorises}, niveaux: Callable(comp) → int,
## rendues: int, vidange_vue: bool}. Renvoie {type, ordre, nom, symp} ou {} si rien ne convient.
static func choisir_travail(ctx: Dictionary, o: Dictionary, mdl: String, rng: RandomNumberGenerator) -> Dictionary:
	var niveau_de: Callable = ctx.niveaux
	var cap := maxi(int(ctx.employeur.get("niveauxAutorises", 3)), 1)
	var ok := func(id: String) -> bool:
		var p := piece(id)
		return not p.is_empty() and int(p.niv) <= cap and int(niveau_de.call(str(p.comp))) >= int(p.niv) and PiecesAuto.applique(mdl, id)
	if o.has("travaux"):
		var l: Array = (o.travaux as Array).filter(func(id: String) -> bool: return not piece(id).is_empty())
		var noms: Array = l.map(func(id: String) -> String: return str(piece(id).nom))
		return {"type": "travaux", "ordre": l, "nom": str(o.get("nom", ", ".join(noms)))}
	if o.has("tpl"):
		var t := modele_travaux(str(o.tpl))
		if not t.is_empty():
			return {"type": "travaux", "ordre": (t[2] as Array).duplicate(), "nom": str(t[1])}
	if o.has("symp"):
		var y := symptome(str(o.symp))
		if not y.is_empty():
			return {"type": "symptome", "symp": y, "ordre": [], "nom": str(y.txt)}
	# tutoriel : la 2e voiture est une vidange
	# garage à soi : seuls les travaux acceptés par le patron (js/66)
	var accepte: Callable = ctx.get("accepte", func(_f: String) -> bool: return true)
	var famille: Callable = ctx.get("famille", func(_t: Variant) -> String: return "")
	var patron := ctx.has("accepte")
	var tpl_ok := func(t: Array) -> bool: return not patron or bool(accepte.call(famille.call(t)))
	var seul_pannes := patron and not Catalogues.modeles_travaux().any(tpl_ok)
	if int(ctx.get("rendues", 0)) == 1 and not bool(ctx.get("vidange_vue", false)) and ok.call("huile") and ok.call("filtre_huile") and accepte.call("vidange"):
		return {"type": "travaux", "ordre": ["huile", "filtre_huile"], "nom": "Vidange"}
	if int(ctx.get("rendues", 0)) >= 3 and bool(ctx.get("pannes", true)) and accepte.call("pannes") and (rng.randf() < 0.3 or seul_pannes):
		var ys := []
		for y: Dictionary in Catalogues.symptomes():
			var c := piece(str(y.c))
			var chaine_ok := true
			for id: String in y.get("ch", []):
				chaine_ok = chaine_ok and ok.call(id)
			if ok.call(str(y.c)) and chaine_ok and PiecesAuto.carburant_ok(mdl, y) and int(y.dn) <= int(niveau_de.call("diagnostic")) \
					and (not bool(c.hid) or int(y.dn) <= 1 or int(niveau_de.call("electricite")) >= 2 or c.comp != "electricite"):
				ys.append(y)
		if not ys.is_empty():
			var y: Dictionary = ys[rng.randi() % ys.size()]
			return {"type": "symptome", "symp": y, "ordre": [], "nom": str(y.txt)}
	var ts := []
	for t: Array in Catalogues.modeles_travaux():
		var tout := true
		for id: String in t[2]:
			tout = tout and ok.call(id)
		if tout and tpl_ok.call(t):
			ts.append(t)
	if ts.is_empty() and patron:
		return {}   # aucun travail accepté à la portée de l'atelier : pas de client
	if ts.is_empty():
		ts = [Catalogues.modeles_travaux()[0]]
	var total := 0.0
	for t: Array in ts:
		total += float(t[3])
	var r := rng.randf() * total
	var choisi: Array = ts[0]
	for t: Array in ts:
		r -= float(t[3])
		if r <= 0.0:
			choisi = t
			break
	return {"type": "travaux", "ordre": (choisi[2] as Array).duplicate(), "nom": str(choisi[1])}


## Pièces que demande un client (pour choisir une voiture qui les possède).
static func besoin(o: Dictionary) -> Array:
	if o.has("travaux"):
		return (o.travaux as Array).filter(func(id: String) -> bool: return not piece(id).is_empty())
	if o.has("tpl"):
		var t := modele_travaux(str(o.tpl))
		return (t[2] as Array).duplicate() if not t.is_empty() else []
	if o.has("symp"):
		var y := symptome(str(o.symp))
		return [y.c] + (y.get("ch", []) as Array) if not y.is_empty() else ["huile"]
	return []


## Voiture de la clientèle du garage qui possède toutes les pièces demandées (js/41 modelFor) : tuple [marque, modèle, kind, id].
static func voiture_pour(zone: String, need: Array, y: Dictionary, rng: RandomNumberGenerator) -> Array:
	var clienteles: Dictionary = Catalogues.donnees("travaux").get("modeles_clients", {})
	var pl: Array = clienteles.get(zone, [])
	if pl.is_empty():
		pl = clienteles.get("garage1", [])
	var f := pl.filter(func(m: Array) -> bool:
		for id: String in need:
			if not PiecesAuto.applique(str(m[3]), id):
				return false
		return PiecesAuto.carburant_ok(str(m[3]), y))
	var l := f if not f.is_empty() else pl
	return l[rng.randi() % l.size()]


static func _entre(rng: RandomNumberGenerator, a: int, b: int) -> int:
	return a + int(floor(rng.randf() * float(b - a + 1)))   # js/41 rint


## Crée l'ordre d'un client qui arrive (js/41 makeCar). `ctx` comme choisir_travail, plus {zone, seq, ot (minutes
## d'ouverture), abs (minutes absolues), taux}. `o` : {tpl} | {travaux, nom} | {symp} | {km} | {mdl} | {client}.
## Renvoie {} si aucun travail ne convient.
static func creer_ordre(ctx: Dictionary, o: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var zone := str(ctx.zone)
	var y0 := symptome(str(o.symp)) if o.has("symp") else {}
	var mod: Array = []
	var jb := {}
	for essai in 8:
		if o.has("mdl"):
			mod = PiecesAuto.tuple(str(o.mdl))
		else:
			mod = voiture_pour(zone, besoin(o), y0, rng)
		jb = choisir_travail(ctx, o, str(mod[3]), rng)
		if not jb.is_empty():
			break
	if jb.is_empty():
		return {}
	var mdl := str(mod[3])
	var kr: Array = KMR.get(zone, KMR.garage1)
	var fiche := Catalogues.voiture(mdl)
	var km := float(o.get("km", rond(float(_entre(rng, kr[0], kr[1])) / 100.0) * 100.0))
	var an := 0
	if not fiche.is_empty():
		var age := int(rond(maxf(1.0, km / float(_entre(rng, 9000, 16000)))))
		an = clampi(ANNEE - age, int(fiche.y0), mini(int(fiche.y1), ANNEE))
		if not o.has("km"):
			km = rond(clampf(float((ANNEE - an) * _entre(rng, 8000, 16500) + _entre(rng, 500, 6000)), minf(float(kr[0]), 4000.0), float(kr[1]) * 1.15) / 100.0) * 100.0
	var parts := {}
	for p: Dictionary in Catalogues.pieces():
		if PiecesAuto.applique(mdl, p.id):
			var u := _entre(rng, 0, 25) if p.id == "ampoules" else clampi(int(rond(km / float(p.vie) * 60.0 * (0.4 + rng.randf() * 0.8))), 0, 70)
			parts[p.id] = {"u": u}
		else:
			parts[p.id] = {"u": 0, "na": 1}
	var ordre: Array = jb.ordre
	var y: Dictionary = jb.get("symp", {})
	var lot_symptome: Array = []
	if not y.is_empty():
		lot_symptome = [y.c] + (y.get("red", []) as Array) + (y.get("ch", []) as Array)
	# un petit « extra » usé, détectable à l'inspection
	if rng.randf() < 0.35:
		var niveau_de: Callable = ctx.niveaux
		var candidats := Catalogues.pieces().filter(func(p: Dictionary) -> bool:
			return not bool(p.hid) and int(p.niv) <= int(niveau_de.call(str(p.comp))) and not ordre.has(p.id) \
				and not lot_symptome.has(p.id) and p.id != "ampoules" and PiecesAuto.applique(mdl, p.id))
		if not candidats.is_empty():
			var ex: Dictionary = candidats[rng.randi() % candidats.size()]
			parts[ex.id].u = _entre(rng, 78, 94)
	for id: String in ordre:
		parts[id].u = maxi(int(parts[id].u), _entre(rng, 62, 97))
	if not y.is_empty():
		parts[y.c].u = _entre(rng, 92, 100)
		for id: String in y.get("red", []):
			if parts.has(id) and not parts[id].has("na"):
				parts[id].u = maxi(int(parts[id].u), _entre(rng, 42, 62))
		for id: String in y.get("ch", []):
			if parts.has(id) and not parts[id].has("na"):
				parts[id].u = maxi(int(parts[id].u), _entre(rng, 78, 94))
	for id: String in parts:
		parts[id].u0 = parts[id].u
	var mo := 0.0
	for id: String in ordre:
		mo += float(piece(id).mo)
	if not y.is_empty():
		mo = float(piece(y.c).mo) + 60.0
		for id: String in y.get("ch", []):
			if parts.has(id) and not parts[id].has("na"):
				mo += float(piece(id).mo)
	var lettre := func() -> String: return String.chr(65 + _entre(rng, 0, 25))
	var noms: Array = Catalogues.donnees("travaux").get("noms_clients", ["Dupuis"])
	var client := str(o.get("client", "%s %s" % [CIVILITES[rng.randi() % CIVILITES.size()], noms[rng.randi() % noms.size()]]))
	var couleur: int = COULEURS[rng.randi() % COULEURS.size()]
	if o.has("couleur"):
		couleur = int(o.couleur)
	var plaque := "%s%s-%d-%s%s" % [lettre.call(), lettre.call(), _entre(rng, 100, 999), lettre.call(), lettre.call()]
	plaque = str(o.get("plaque", plaque))   # retour sous garantie (js/65) : même client, même voiture
	var ot := float(ctx.ot)
	var rend := bool(o.get("rend", int(ctx.get("rendues", 0)) >= 3 and rng.randf() < 0.2))
	return {
		"id": "j%d" % int(ctx.seq), "zone": zone, "pont": -1, "client": client,
		"marque": str(mod[0]), "modele": str(mod[1]), "kind": str(mod[2]), "mdl": mdl, "an": an,
		"couleur": couleur, "plaque": plaque, "km": km,
		"fp": facteur_type(str(mod[2])) * float(FACTEUR_ZONE.get(zone, 1.0)),
		"taux": float(ctx.get("taux", Catalogues.taux_horaire(zone))),
		"pm": float(ctx.get("pm", 1.3)), "nm": float(ctx.get("nm", 0.0)),
		"rend": rend, "arrive": float(ctx.get("abs", 0.0)), "ot0": ot, "promis": ot + maxf(150.0, rond(mo * 2.0 + 60.0)),
		"type": jb.type, "ordre": ordre,
		"symp": {"id": y.id, "txt": y.txt, "c": y.c, "dn": y.dn} if not y.is_empty() else null,
		"nom": jb.nom, "parts": parts, "st": {"capot": 0, "lifted": 0, "av": 0, "ar": 0},
		"garantie": o.get("garantie"),
		"insp": {}, "rem": {}, "done": {}, "reemp": {}, "clues": [], "codes": null, "essai": 0, "comp": {}, "avance": 0.0, "ni": 0,
	}


# ═══════════ Évaluation du travail rendu (js/41 evalJob) ═══════════

## `ctx` : {ot: minutes d'ouverture maintenant, pieces_rendues: Callable(id) → bool (l'ancienne pièce est dans
## l'inventaire, à rendre au client), malus: float (gestes mal faits, js/46), ne: 0}. Renvoie {lignes, pieces,
## mainOeuvre, facture, note, comp, manque, nonResolu, inut, extra, need, retard, diag, rendMiss, chain, perte}.
static func evaluer(c: Dictionary, ctx: Dictionary) -> Dictionary:
	var lignes := []
	var comp := {}
	var pieces := 0.0
	var mo := 0.0
	var need := []
	var extra := []
	var inut := []
	var vol := []
	var honnete := 0.0   # prix des pièces sans tricher (js/49)
	var fraude: Dictionary = c.get("fraud", {}) if c.get("fraud") is Dictionary else {}
	var re: Dictionary = c.get("reemp", {})
	var y: Dictionary = c.symp if c.get("symp") is Dictionary else {}
	var sd := symptome(str(y.id)) if not y.is_empty() else {}
	var mdl := str(c.get("mdl", ""))
	for id: String in c.done:
		var p := piece(id)
		var ord: bool = c.ordre.has(id)
		var cul: bool = not y.is_empty() and y.c == id
		var usee := float(c.parts[id].u0) >= SEUIL
		if ord or cul:
			need.append(id)
		elif usee:
			extra.append(id)
		else:
			if re.has(id):
				vol.append(id)
			else:
				inut.append(id)
			continue
		var base := prix_facture(c, id)
		var occasion := re.has(id)
		var ph := r2(base * 0.6) if occasion else base
		var prix := base if occasion and fraude.get("neuf", false) else ph
		lignes.append({"id": id, "nom": PiecesAuto.nom(mdl, id) + (" (pièce de réemploi)" if occasion and not fraude.get("neuf", false) else ""),
			"prix": prix, "mo": float(p.mo), "extra": not (ord or cul), "re": occasion})
		pieces += prix
		honnete += ph
		mo += float(p.mo)
		comp[p.comp] = float(comp.get(p.comp, 0.0)) + rond(float(p.mo) * 0.35 * (1.0 + 0.25 * (float(p.niv) - 1.0)))
	var manque: Array = c.ordre.filter(func(id: String) -> bool: return not c.done.has(id))
	var non_resolu: bool = not y.is_empty() and not c.done.has(y.c)
	var diag := 0
	if not y.is_empty() and not non_resolu:
		diag = 15
		mo += 15.0
		comp["diagnostic"] = float(comp.get("diagnostic", 0.0)) + float(y.dn) * 15.0
	for k: String in c.get("comp", {}):
		comp[k] = float(comp.get(k, 0.0)) + float(c.comp[k])
	var late := maxf(0.0, float(ctx.get("ot", 0.0)) - float(c.promis))
	var retard := minf(2.0, floor(late / 30.0) * 0.5)
	var rend_manque := []
	if c.get("rend", false) and not c.has("noir"):
		var rendues: Callable = ctx.get("pieces_rendues", func(_id: String) -> bool: return true)
		rend_manque = (c.done.keys() as Array).filter(func(id: String) -> bool: return not rendues.call(id))
	var chaine := []
	if not sd.is_empty() and not non_resolu:
		for id: String in sd.get("ch", []):
			if not c.done.has(id) and c.parts.has(id) and not c.parts[id].has("na") and float(c.parts[id].u0) >= SEUIL:
				chaine.append(id)
	var n := 5.0 - manque.size() * 1.5 - mini(3, inut.size()) - retard - mini(2, rend_manque.size()) - mini(2, chaine.size()) \
		- float(ctx.get("malus", 0.0)) - float(c.get("nm", 0.0))
	if non_resolu or c.get("caught", false):
		n = 1.0
	var note := int(rond(clampf(n, 1.0, 5.0)))
	var mult := 1.0 if note >= 4 else (0.8 if note == 3 else 0.5)
	for k: String in comp:
		comp[k] = rond(float(comp[k]) * mult * XP_K * (0.5 if c.get("auto", 0) else 1.0))
	var mo_fantome := 0.0
	if not non_resolu:
		for id: String in fraude.get("fant", []):
			if not c.done.has(id) and not piece(id).is_empty() and c.parts.has(id) and not c.parts[id].has("na"):
				var prix := prix_facture(c, id)
				lignes.append({"id": id, "nom": PiecesAuto.nom(mdl, id), "prix": prix, "mo": float(piece(id).mo), "fant": true})
				pieces += prix
				mo_fantome += float(piece(id).mo)
	if non_resolu or c.get("garantie"):
		pieces = 0.0
		mo = 0.0
		mo_fantome = 0.0
		honnete = 0.0
		lignes.clear()
	var main_oeuvre := r2((mo + mo_fantome) / 60.0 * float(c.taux) * (1.35 if fraude.get("mo", false) and not non_resolu else 1.0))
	var genres := []   # tricheries de cette facture (js/49)
	if fraude.get("neuf", false) and lignes.any(func(l: Dictionary) -> bool: return l.get("re", false)):
		genres.append("neuf")
	if fraude.get("mo", false) and not non_resolu:
		genres.append("mo")
	if mo_fantome > 0.0:
		genres.append("fant")
	if not vol.is_empty():
		genres.append("vol")
	var perte := 0.0
	for id: String in inut:
		perte += PiecesAuto.prix(mdl, id)
	return {
		"lignes": lignes, "pieces": r2(pieces), "mainOeuvre": main_oeuvre, "facture": r2(pieces + main_oeuvre), "note": note,
		"comp": comp, "manque": manque, "nonResolu": non_resolu, "inut": inut, "extra": extra, "need": need, "retard": retard,
		"diag": diag, "rendMiss": rend_manque, "chain": chaine, "perte": r2(perte), "minutes": mo + mo_fantome,
		"fraude": {"kinds": genres, "gain": r2(r2(pieces + main_oeuvre) - honnete - r2(mo / 60.0 * float(c.taux))), "vol": vol},
	}


# ═══════════ Paie, réputation ═══════════

## Ce que touche le joueur pour une voiture rendue (js/42 MWC.payFor ; sans carrière : 40 % de la main-d'œuvre, js/41 payOf).
## `employeur` : {id, part, net, paie}.
static func paie(job: Dictionary, employeur: Dictionary) -> float:
	var id := str(employeur.get("id", "aucun"))
	if id == "aucun" or id == "fondateur" or id == "ing":
		return 0.0
	if employeur.get("net", false):
		return rond(float(job.facture))
	if not employeur.has("part"):
		return 0.0 if employeur.get("paie", "") == "mois" else r2(float(job.mainOeuvre) * 0.4)
	return rond(maxf(0.0, float(job.mainOeuvre)) * float(employeur.part))


## Pourboire d'un travail parfait (js/41 done) : 10 % de la paie, au moins 2 €.
static func pourboire(note: int, paie_: float) -> float:
	return maxf(2.0, rond(paie_ * 0.1)) if note == 5 and paie_ > 0.0 else 0.0


## Variation de réputation à la remise des clés (js/41 done) : (note − 3) × 1,2.
static func delta_reputation(note: int) -> float:
	return r2(float(note - 3) * 1.2)


## Minutes d'attente avant le prochain client (js/41 nextGap) : rush du matin, creux du déjeuner, soirée plus calme.
static func intervalle_client(zone: String, minute: float, rng: RandomNumberGenerator, joueurs: int = 1, flux := 1.0) -> int:
	var r: Array = RYTHME.get(zone, [10, 24])
	var g := float(_entre(rng, r[0], r[1])) / float(joueurs) / flux   # flux : affluence du garage à soi (js/66)
	if minute < 600.0:
		g *= 0.75
	elif minute >= 720.0 and minute < 840.0:
		g *= 1.4
	elif minute >= 1020.0:
		g *= 1.2
	return int(rond(g))


## Nombre de voitures en cours à la fois (js/41 maxCars) : 1, puis 2 au niveau 3, 3 au niveau 6 (limité par les ponts).
static func voitures_max(ponts: int, niveau_max: int, joueurs: int = 1) -> int:
	return mini(maxi(ponts, 1), maxi(joueurs, 3 if niveau_max >= 6 else (2 if niveau_max >= 3 else 1)))
