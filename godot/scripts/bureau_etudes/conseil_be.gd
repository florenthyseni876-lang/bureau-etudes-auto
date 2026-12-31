class_name ConseilBE
extends RefCounted
## Le conseil du chef de projet pendant une mission : quel réglage changer, dans quel sens, et ce que la note y gagne. Rien n'est écrit d'avance :
## les réglages qui jouent sur l'exigence la plus ratée sont essayés un par un sur une copie du projet, et le meilleur est dit. Il est donc
## toujours vrai, pour toute mission et toute voiture. Le joueur garde la main : rien n'est changé à sa place.

## Exigence → réglages qui peuvent l'améliorer sans défigurer la voiture (clés de la conception).
const UTILES := {
	"cyl": ["config"],
	"P": ["config", "bore", "stroke", "boost", "aspiration", "cam", "limiter", "turboSize", "cr"],
	"mix": ["top", "final", "bore", "stroke", "boost", "body", "compound", "tireW", "startStop", "lambda", "fuelSys", "cam", "trim", "drive"],
	"cost": ["internals", "trim", "media", "chassis", "panels", "gearbox", "brakeF", "brakeR", "rimType", "diff", "fuelSys", "manifold", "vvl", "aspiration", "suspF", "suspR"],
	"mass": ["chassis", "panels", "body", "trim", "rimType", "blockMat", "drive", "seats"],
	"t100": ["final", "first", "gearbox", "compound", "bore", "boost", "aspiration", "tireW", "body", "chassis"],
	"v": ["top", "final", "bore", "boost", "body", "wing", "ecuVmax"],
	"rel": ["internals", "limiter", "boost", "bore", "oilGrade", "cr", "lambda", "cam", "oilInt", "intercooler", "timing"],
	"comf": ["trim", "stiff", "profile", "media", "suspR", "suspF", "arbF", "muffler", "body", "gc"],
	"saf": ["passive", "esp", "abs", "tc", "brakeF", "brakeFd", "compound", "body"],
	"hand": ["compound", "stiff", "suspF", "suspR", "arbF", "arbR", "tireW", "diff", "gc", "enginePos"]}
const PAS := [-0.12, -0.05, 0.05, 0.12]       ## un curseur : en part de sa course
const BASES_SUIVIES := 2                       ## autres voitures de base essayées quand celle-ci est au bout…
const CONSEILS_SUIVIS := 3                     ## … et conseils suivis sur chacune, pour savoir jusqu'où elle monte
const PLAFOND := 12.0                          ## à partir de cette note, un conseil qui ne la fait plus monter en cherche une autre
const PAR_IMAGE := 2                           ## essais par image : l'écran ne se fige pas


## Le réglage du bureau d'études qui porte cette clé, avec le nom de son onglet et de sa rubrique ; {} sinon.
static func reglage(k: String) -> Dictionary:
	if k == "body":
		return {"it": {"type": "bodies", "k": "body", "l": "Silhouette", "opts": (OutilsBE.table("BODY") as Dictionary).keys().map(func(b: String) -> Array: return [b, OutilsBE.t("BODY", b).n])}, "onglet": "Carrosserie", "rubrique": "Silhouette"}
	var ui: Dictionary = OutilsBE.table("UI")
	for etape: Array in OutilsBE.table("STEPS"):
		for g: Dictionary in ui.get(etape[0], []):
			for it: Dictionary in g.items:
				if it.get("k", "") == k and str(it.type) in ["range", "seg", "toggle"]:
					return {"it": it, "onglet": str(etape[1]), "rubrique": str(g.t)}
	return {}


## Les autres valeurs à essayer pour ce réglage.
static func valeurs(it: Dictionary, s: Dictionary) -> Array:
	var k := str(it.k)
	var l := []
	match str(it.type):
		"range":
			var bas := float(it.min)
			var haut := float(it.max)
			for p: float in PAS:
				var x := clampf(snappedf(float(s[k]) + p * (haut - bas), float(it.step)), bas, haut)
				if absf(x - float(s[k])) > 1e-6 and not l.has(x):
					l.append(x)
		"toggle":
			l = [not bool(s[k])]
		_:
			for o: Array in it.opts:
				if str(o[0]) != str(s[k]):
					l.append(o[0])
	return l.filter(func(v: Variant) -> bool: return ConceptionBE.impossible(k, v if str(it.type) != "range" else null, s) == "")


static func _nom_valeur(it: Dictionary, v: Variant, moteur: MoteurBE) -> String:
	match str(it.type):
		"range":
			return ConceptionBE.valeur(it, float(v), moteur)
		"toggle":
			return "oui" if bool(v) else "non"
	for o: Array in it.opts:
		if str(o[0]) == str(v):
			return str(o[1])
	return str(v)


## Le meilleur changement pour cette mission : {indice, texte, changes: [[clé, valeur], …], base, avant, apres, promesse}. `indice` dit quel
## réglage et dans quel sens, `texte` ajoute la valeur et la note ; `promesse` : la note où mène une autre voiture de base. Un réglage si c'est possible, deux à la
## fois sinon, ou une autre voiture de base (`base`) ; `changes` vide s'il n'y a rien de mieux. `noeud` : rend la main entre deux images ; {} s'il
## a disparu entre-temps.
static func chercher(mission: Dictionary, projet: Dictionary, noeud: Node, bases := true) -> Dictionary:
	var e := LibreBE.new({"S": projet.duplicate(true)})
	var S0: Dictionary = e.S.duplicate(true)
	var r0 := MissionsBE.evaluer(mission, e)
	var ratees := _ratees(r0)
	if ratees.is_empty():
		return _rien(r0, "Toutes les exigences sont remplies : remettez votre projet.")
	var seuls := []                            # tous les essais, pour en associer deux si aucun ne suffit seul
	for i: int in ratees:                      # la plus ratée d'abord ; la suivante si rien n'y fait
		var l: Variant = await _essayer(mission, e, S0, i, noeud)
		if l == null:
			return {}
		var visee := _ecart(mission.cahier[i], r0.lignes[i])      # le conseil dit « Pour… » : cette exigence-là doit vraiment se rapprocher
		var mieux := _meilleur(l.filter(func(x: Dictionary) -> bool: return _ecart(mission.cahier[i], x.r.lignes[i]) < visee - 0.002), float(r0.brut) + 0.1)
		if not mieux.is_empty():
			if bases and float(r0.note) >= PLAFOND and float(mieux.r.note) <= float(r0.note):      # bonne note qui ne bouge plus : la voiture est au bout
				var autre := await _autre_base(mission, e, float(r0.note), noeud)
				if autre.is_empty() or autre.base != "":
					return autre
			return _dire(mission, S0, r0, i, [mieux], e.moteur)
		for x: Dictionary in l:
			x.i = i
		seuls += l
	if bases and float(r0.note) >= PLAFOND:
		var autre := await _autre_base(mission, e, float(r0.note), noeud)
		if autre.is_empty() or autre.base != "":
			return autre
	# très loin du but, la note ne bouge pas encore (au-delà de 20 % d'écart, une exigence vaut zéro) : le réglage qui rapproche le plus sans rien abîmer
	for i: int in ratees:
		var pres := {}
		var ecart := _ecart(mission.cahier[i], r0.lignes[i]) - 0.02
		for x: Dictionary in seuls.filter(func(q: Dictionary) -> bool: return int(q.i) == i and float(q.r.brut) >= float(r0.brut) - 0.02):
			if _ecart(mission.cahier[i], x.r.lignes[i]) < ecart:
				ecart = _ecart(mission.cahier[i], x.r.lignes[i])
				pres = x
		if not pres.is_empty():
			var d := _dire(mission, S0, r0, i, [pres], e.moteur)
			d.texte += " Elle ne monte pas encore : continuez dans ce sens."
			return d
	# deux réglages : le premier rapproche une exigence ratée en abîmant autre chose, le second répare
	seuls.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.r.lignes[x.i].s) - float(r0.lignes[x.i].s) + float(x.r.brut) / 10.0 > float(y.r.lignes[y.i].s) - float(r0.lignes[y.i].s) + float(y.r.brut) / 10.0)
	var paire := {}
	for x: Dictionary in seuls.slice(0, 6):
		for i: int in _ratees(x.r):
			var l: Variant = await _essayer(mission, e, x.S, i, noeud)
			if l == null:
				return {}
			var y := _meilleur(l, maxf(float(r0.brut), float(paire.y.r.brut) if paire.has("y") else 0.0))
			if not y.is_empty():
				paire = {"x": x, "y": y}
	if not paire.is_empty():
		return _dire(mission, S0, r0, int(paire.x.i), [paire.x, paire.y], e.moteur)
	return await _autre_base(mission, e, float(r0.note), noeud) if bases else _rien(r0, "Je ne vois pas mieux pour cette voiture.")


static func _rien(r0: Dictionary, texte: String) -> Dictionary:
	return {"changes": [], "base": "", "avant": r0.note, "apres": r0.note, "promesse": r0.note, "texte": texte, "indice": texte}


## Cette voiture est au bout : une autre voiture de base ferait-elle mieux, d'elle-même ou en suivant les conseils ? Les mieux notées d'abord.
static func _autre_base(mission: Dictionary, e: LibreBE, note: float, noeud: Node) -> Dictionary:
	var l := []
	for k: String in OutilsBE.table("PRESETS"):
		e.charger_base(k)
		l.append({"k": k, "S": e.S.duplicate(true), "r": MissionsBE.evaluer(mission, e)})
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x.r.brut) > float(y.r.brut))
	for x: Dictionary in l.slice(0, BASES_SUIVIES):
		var n := float(x.r.note)
		var s: Dictionary = x.S
		for i in CONSEILS_SUIVIS:
			if n > note:
				break
			var r: Dictionary = await chercher(mission, s, noeud, false)
			if r.is_empty():
				return {}
			if (r.changes as Array).is_empty():
				break
			e.S = s.duplicate(true)
			for c: Array in r.changes:
				ConceptionBE.choisir(c[0], c[1], e.S)
				e.calculer()
			s = e.S.duplicate(true)
			n = float(r.apres)
		if n > note:
			var nom := str(OutilsBE.t("PRESETS", x.k).label)
			return {"changes": [], "base": x.k, "avant": note, "apres": x.r.note, "promesse": n,
				"indice": "Cette voiture est au bout de ce qu'elle peut donner. Une autre voiture de base conviendrait mieux à cette mission (onglet Moteur, « Repartir d'une voiture de base »).",
				"texte": "Cette voiture est au bout de ce qu'elle peut donner. Repartez de « %s » (onglet Moteur, « Repartir d'une voiture de base ») : %s" % [nom,
					"%s / 20 sans rien changer." % OutilsBE.nombre(n, 1) if n == float(x.r.note) else "elle commence à %s / 20, mais monte au moins à %s en suivant mes conseils." % [OutilsBE.nombre(x.r.note, 1), OutilsBE.nombre(n, 1)]]}
	return _rien({"note": note}, "Je ne vois pas mieux, même avec une autre voiture de base.")


## Écart à l'exigence, en part de la valeur demandée (0 : remplie), sans le plancher de la note.
static func _ecart(x: Dictionary, ligne: Dictionary) -> float:
	if ligne.ok:
		return 0.0
	if ligne.v == null or x.k == "cyl":
		return 9.0
	var v := float(ligne.v)
	if x.has("lo"):
		return maxf(float(x.lo) - v, v - float(x.hi)) / ((float(x.lo) + float(x.hi)) / 2.0)
	return v / float(x.max) - 1.0 if x.has("max") else 1.0 - v / float(x.min)


static func _ratees(r: Dictionary) -> Array:
	var l := range((r.lignes as Array).size()).filter(func(i: int) -> bool: return not r.lignes[i].ok)
	l.sort_custom(func(i: int, j: int) -> bool: return float(r.lignes[i].s) < float(r.lignes[j].s))
	return l


## Essaie un par un, sur `S0`, les réglages utiles à l'exigence i : [{k, v, reg, S, r}] ; null si l'écran a été fermé.
static func _essayer(mission: Dictionary, e: LibreBE, S0: Dictionary, i: int, noeud: Node) -> Variant:
	var l := []
	var cylindres_imposes := (mission.cahier as Array).any(func(x: Dictionary) -> bool: return x.k == "cyl")
	for k: String in UTILES.get(str(mission.cahier[i].k), []):
		var reg := reglage(k)
		if reg.is_empty() or not S0.has(k) or k == "config" and cylindres_imposes and str(mission.cahier[i].k) != "cyl":
			continue
		for v: Variant in valeurs(reg.it, S0):
			var s := S0.duplicate(true)
			ConceptionBE.choisir(k, v, s)
			e.S = s
			e.calculer()
			l.append({"k": k, "v": v, "reg": reg, "S": e.S.duplicate(true), "r": MissionsBE.evaluer(mission, e)})
			if l.size() % PAR_IMAGE == 0:
				await noeud.get_tree().process_frame
				if not is_instance_valid(noeud) or not noeud.is_inside_tree():
					return null
	return l


static func _meilleur(l: Array, plancher: float) -> Dictionary:
	var m := {}
	for x: Dictionary in l:
		if float(x.r.brut) > plancher + 0.02 and (m.is_empty() or float(x.r.brut) > float(m.r.brut)):
			m = x
	return m


static func _dire(mission: Dictionary, S0: Dictionary, r0: Dictionary, i: int, pas: Array, moteur: MoteurBE) -> Dictionary:
	var avant := S0
	var quoi := []
	var sens := []
	for x: Dictionary in pas:
		var it: Dictionary = x.reg.it
		var nom := ConceptionBE.libelle(it, avant) if str(it.type) == "range" else str(it.l)
		var change := ("à activer" if bool(x.v) else "à couper") if str(it.type) == "toggle" else "de %s à %s" % [_nom_valeur(it, avant[x.k], moteur), _nom_valeur(it, x.v, moteur)]
		quoi.append("onglet %s, rubrique %s, « %s » %s" % [x.reg.onglet, x.reg.rubrique, nom, change])
		sens.append("onglet %s, rubrique %s, « %s » %s" % [x.reg.onglet, x.reg.rubrique, nom, "est à revoir" if str(it.type) in ["seg", "bodies"] else ((change if str(it.type) == "toggle" else ("à augmenter" if float(x.v) > float(avant[x.k]) else "à baisser")))])
		avant = x.S
	var fin: Dictionary = pas[-1].r
	return {"changes": pas.map(func(x: Dictionary) -> Array: return [x.k, x.v]), "base": "", "avant": r0.note, "apres": fin.note, "promesse": fin.note,
		"indice": "Pour « %s »%s : %s." % [r0.lignes[i].texte, ", deux réglages ensemble" if pas.size() > 1 else "", " ; puis ".join(sens)],
		"texte": "Pour « %s »%s : %s. Votre projet passerait de %s à %s, et la note de %s à %s / 20." % [r0.lignes[i].texte, ", deux réglages ensemble" if pas.size() > 1 else "", " ; puis ".join(quoi),
			r0.lignes[i].valeur, fin.lignes[i].valeur, OutilsBE.nombre(r0.note, 1), OutilsBE.nombre(fin.note, 1)]}
