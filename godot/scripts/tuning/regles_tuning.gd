class_name ReglesTuning
extends RefCounted
## Règles de la personnalisation (portage de js/58, MWTUNE §1, §2 et §4) : prix, prérequis, effets cumulés des pièces,
## performances mesurées sur la vraie physique, conformité, réglages de conduite. Données seules : aucun nœud ici.
##
## Une configuration (« cfg ») décrit ce qui est posé sur une voiture, au format de la version web :
## {p: {emplacement: id de pièce}, paint: null ou {c, f, c2}, wrap: null ou {t, c}, wheels: null ou {m, i, c}, h (cm), stiff (0..1), neon}
## (les couleurs sont des entiers 0xRRGGBB).

const PF := {"pop": 1.0, "gen": 1.1, "prem": 1.3, "sport": 1.45}
const PRIX_GENRE := {"citadine": 0.9, "berline": 1.0, "suv": 1.1, "utilitaire": 1.05, "sport": 1.05}
const BICOLORE_PRIX := 480.0
const COULEURS_JANTES := [["Argent", 0xc4c8ce], ["Graphite", 0x3a3d44], ["Noir", 0x16171a], ["Or", 0xc8a030], ["Blanc", 0xeeeeee],
	["Bronze", 0x6a4a2a], ["Bleu", 0x2a5ab0], ["Rouge", 0xb02020]]
const NOMS_FINITIONS := {"brillant": "brillante", "metal": "métallisée", "nacre": "nacrée", "mat": "mate", "satin": "satinée"}
const ORDRE_PERF := ["ecu", "adm", "exh", "boost", "inter", "clutch", "fly", "gear", "lsd", "brakes", "tyres", "susp", "arb", "light"]
const ORDRE_STYLE := ["spoiler", "front", "skirt", "rear", "arch", "hood", "tint", "hlights", "tlights", "tips", "neon"]
const BESOINS := {"adm": "une admission sport", "exh": "un échappement sport", "boost": "un turbo ou un compresseur",
	"inter": "un intercooler", "clutch": "un embrayage renforcé"}
const EFFETS := ["pw", "tq", "dm", "grip", "brk", "turn", "acc", "vm", "df", "drag", "snd", "db", "rel", "gc", "wide", "trac"]

static var _pieces := {}
static var _bilans := {}   ## mémoire des bilans (données seules)
static var _a_simuler: Variant = null      ## `prevoir` : liste des accélérations à simuler, null sinon


static func piece(id: String) -> Dictionary:
	if _pieces.is_empty():
		for p: Dictionary in Catalogues.tuning().get("pieces", []):
			_pieces[p.id] = p
	return _pieces.get(id, {})


static func pieces_de(emplacement: String) -> Array:
	return Catalogues.tuning().get("pieces", []).filter(func(p: Dictionary) -> bool: return p.slot == emplacement)


static func config_vide() -> Dictionary:
	return {"p": {}, "paint": null, "wrap": null, "wheels": null, "h": 0.0, "stiff": 0.5, "neon": 0x30c0ff}


## Copie saine d'une configuration (sauvegarde ou réseau) : tout ce qui est inconnu disparaît (js/58 cleanCfg).
static func nettoyer(brute: Variant) -> Dictionary:
	var c := config_vide()
	if not brute is Dictionary:
		return c
	var b: Dictionary = brute
	if b.get("p") is Dictionary:
		for sl: Variant in b.p:
			var p := piece(str(b.p[sl]))
			if not p.is_empty() and p.slot == sl:
				c.p[sl] = p.id
	var t := Catalogues.tuning()
	if b.get("paint") is Dictionary and t.peintures.has(b.paint.get("f", "")):
		var c2: Variant = b.paint.get("c2")
		c.paint = {"c": int(_nombre(b.paint.get("c", 0))), "f": str(b.paint.f), "c2": null if c2 == null else int(_nombre(c2))}
	if b.get("wrap") is Dictionary and t.films.has(b.wrap.get("t", "")):
		c.wrap = {"t": str(b.wrap.t), "c": int(_nombre(b.wrap.get("c", 0x101114)))}
	if b.get("wheels") is Dictionary and t.jantes.has(b.wheels.get("m", "")):
		c.wheels = {"m": str(b.wheels.m), "i": clampi(int(_nombre(b.wheels.get("i", 16))), 12, 22), "c": int(_nombre(b.wheels.get("c", 0xc4c8ce)))}
	c.h = clampf(_nombre(b.get("h", 0.0)), -6.0, 1.0) if c.p.get("susp", "") == "sus2" else 0.0
	c.stiff = clampf(_nombre(b.get("stiff", 0.5)), 0.0, 1.0)
	c.neon = int(_nombre(b.get("neon", 0x30c0ff)))
	return c


## Nombre lisible, même si une sauvegarde ou un message abîmé contient autre chose.
static func _nombre(v: Variant) -> float:
	return clampf(float(v), 0.0 - 16777215.0, 16777215.0) if (v is float or v is int) and is_finite(float(v)) else 0.0


static func est_origine(cfg: Dictionary) -> bool:
	return (cfg.p as Dictionary).is_empty() and cfg.paint == null and cfg.wrap == null and cfg.wheels == null


## Arrondis de JavaScript (Math.round : la moitié vers le haut).
static func rond(x: float) -> float:
	return floorf(x + 0.5)


static func r2(x: float) -> float:
	return floorf(x * 100.0 + 0.5) / 100.0


## Diamètre de jante (pouces) d'une dimension de pneu.
static func pouces(pneu: String) -> int:
	var i := pneu.rfind("R")
	return int(pneu.substr(i + 1)) if i >= 0 and pneu.substr(i + 1).strip_edges().left(1).is_valid_int() else 16


## Fiche de base du modèle (js/58 spec).
static func base(modele: String) -> Dictionary:
	var c := Catalogues.voiture(modele)
	var e: Dictionary = c.get("eng", {})
	return {"ch": float(e.get("ch", 70)), "nm": float(e.get("nm", 150)), "mass": float(c.get("mass", 1100)), "rpm": float(e.get("rpm", 6000)),
		"asp": str(e.get("asp", "atmo")), "drive": str(c.get("drive", "fwd")), "ev": bool(c.get("ev", false)) or bool(e.get("ev", false)),
		"inch": pouces(str(c.get("tyre", ""))), "gc": float(c.get("gc", 0.13)), "cat": str(c.get("cat", "pop")), "kind": str(c.get("kind", "berline"))}


static func facteur_prix(sp: Dictionary) -> float:
	return float(PF.get(sp.cat, 1.0)) * float(PRIX_GENRE.get(sp.kind, 1.0))


static func prix_piece(modele: String, id: String) -> float:
	var p := piece(id)
	return 0.0 if p.is_empty() else rond(float(p.prix) * facteur_prix(base(modele)) / 5.0) * 5.0


static func suralimente(sp: Dictionary, cfg: Dictionary) -> bool:
	return sp.asp == "turbo" or sp.asp == "biturbo" or cfg.p.has("boost")


## La pièce peut-elle se poser sur ce modèle avec cette configuration ? {ok, why: [raisons]}
static func compatible(modele: String, cfg: Dictionary, id: String) -> Dictionary:
	var p := piece(id)
	if p.is_empty():
		return {"ok": false, "why": ["pièce inconnue"]}
	var sp := base(modele)
	var why: Array[String] = []
	if sp.ev and p.ice:
		why.append("voiture électrique : sans objet")
	var cond: Dictionary = p.cond if p.cond is Dictionary else {}
	if cond.has("asp") and sp.asp != cond.asp and not (cond.asp == "turbo" and sp.asp == "biturbo"):
		why.append("réservé aux moteurs atmosphériques" if cond.asp == "atmo" else "réservé aux moteurs turbo")
	if cond.has("boosted") and not suralimente(sp, cfg):
		why.append("réservé aux moteurs suralimentés")
	if cond.has("noev") and sp.ev:
		why.append("sans objet sur une voiture électrique")
	var besoins: Dictionary = p.req if p.req is Dictionary else {}
	for sl: String in besoins:
		var ok: bool = cfg.p.has(sl)
		if sl == "boost":
			ok = suralimente(sp, cfg)
		elif sl == "ecu":
			ok = ok and str(cfg.p[sl]) >= "ecu%d" % int(besoins[sl])
		if not ok:
			why.append("demande " + (("une reprogrammation stage %d" % int(besoins[sl])) if sl == "ecu" else str(BESOINS.get(sl, Catalogues.tuning().emplacements[sl]))))
	return {"ok": why.is_empty(), "why": why}


## Effets cumulés des pièces posées (js/58 sumFx).
static func effets(cfg: Dictionary) -> Dictionary:
	var a := {"cl": 1.0, "tint": 1.0}
	for k: String in EFFETS:
		a[k] = 0.0
	for sl: String in cfg.p:
		var f: Dictionary = piece(cfg.p[sl]).get("fx", {})
		for k: String in EFFETS:
			a[k] += float(f.get(k, 0.0))
		a.cl = maxf(a.cl, float(f.get("cl", 0.0)))
		if f.has("tint"):
			a.tint = minf(a.tint, float(f.tint))
	if cfg.p.get("susp", "") == "sus2":
		a.gc += clampf(cfg.h, -6.0, 1.0)
		a.turn += (float(cfg.stiff) - 0.5) * 0.08
	return a


## Bilan complet d'une voiture préparée (js/58 stats) : puissance, masse, performances mesurées sur la physique du jeu,
## fiabilité, bruit, garde au sol, infractions (`legal`) et réglages de conduite (`drv`, pour Voiture.regler_reglages).
static func bilan(modele: String, cfg: Dictionary) -> Dictionary:
	var cle := modele + "|" + JSON.stringify([cfg.p, cfg.wheels, cfg.h, cfg.stiff])
	if not _bilans.has(cle):
		if _bilans.size() > 300:
			_bilans.clear()
		_bilans[cle] = _calculer(modele, cfg)
	return _bilans[cle]


## Le bilan de cette configuration est-il déjà en mémoire ? Sinon `bilan` simule des accélérations (≈ 80 ms).
static func connu(modele: String, cfg: Dictionary) -> bool:
	return _bilans.has(modele + "|" + JSON.stringify([cfg.p, cfg.wheels, cfg.h, cfg.stiff]))


## Prépare ce bilan dans un autre fil, puis appelle `fini` : l'image ne porte que l'addition des pièces.
## Tests automatiques (Panneau.immediat) : rien en fond, `bilan` calcule à la demande.
static func prevoir(modele: String, cfg: Dictionary, fini := Callable()) -> void:
	if not Panneau.immediat and not connu(modele, cfg):
		_a_simuler = []
		_calculer(modele, cfg)        # à blanc : dit seulement quelles accélérations il faudra
		var l: Array = _a_simuler
		_a_simuler = null
		if not l.is_empty():
			var f := {"l": l, "fini": fini}
			f.tache = WorkerThreadPool.add_task(_simuler.bind(f), true, "Performances de la voiture")
			return
	if fini.is_valid():
		fini.call()


static func _simuler(f: Dictionary) -> void:
	for x: Dictionary in f.l:
		x.perf = PhysiqueVoiture.creer(x.fiche, x.reglages).performances()
	_simulees.call_deferred(f)


static func _simulees(f: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(f.tache)
	for x: Dictionary in f.l:
		_bilans[x.cle] = x.perf
	if (f.fini as Callable).is_valid():
		f.fini.call()


static func _performances(modele: String, reglages: Dictionary) -> Dictionary:
	var cle := "perf|" + modele + "|" + JSON.stringify(reglages)
	if _a_simuler is Array and not _bilans.has(cle):
		_a_simuler.append({"cle": cle, "fiche": Catalogues.fiche_physique(modele).duplicate(true), "reglages": reglages})
		return {"t100": 1.0, "t50": 1.0, "vmax": 1.0}
	if not _bilans.has(cle):
		_bilans[cle] = PhysiqueVoiture.creer(Catalogues.fiche_physique(modele), reglages).performances()
	return _bilans[cle]


static func _calculer(modele: String, cfg: Dictionary) -> Dictionary:
	var sp := base(modele)
	var fx := effets(cfg)
	var de := float(int(cfg.wheels.i) if cfg.wheels else int(sp.inch)) - float(sp.inch)
	var jantes_rel := (de - 2.0) * 0.4 if de > 2.0 else 0.0
	var ch: float = sp.ch * (1.0 + clampf(fx.pw, 0.0, 0.9))
	var nm: float = sp.nm * (1.0 + clampf(fx.tq, 0.0, 0.95))
	var masse := maxf(sp.mass * 0.7, sp.mass + fx.dm + de * 2.4)
	# embrayage : couple admissible
	var admissible: float = sp.nm * 1.4 * fx.cl
	var exces := maxf(0.0, nm / admissible - 1.0)
	var rel: float = fx.rel + jantes_rel + exces * 16.0 + maxf(0.0, ch / sp.ch - 1.3) * 22.0
	if de > 3.0:
		rel += 1.0
	var fiabilite := clampf(100.0 - rel * 1.5, 5.0, 100.0) if sp.ev else clampf(rond(100.0 - 2.6 * rel), 5.0, 100.0)
	var db: float = 74.0 + fx.db
	var gc: float = sp.gc * 100.0 + fx.gc
	var r: float = (ch / masse) / (sp.ch / sp.mass)
	var adherence: float = 1.0 + fx.grip + fx.trac
	var transmission := 1.22 if sp.drive == "awd" else (0.98 if sp.drive == "rwd" else 0.9)
	var accel := clampf(minf(pow(r, 0.86) * (1.0 + fx.acc), 1.38 * adherence * transmission), 0.55, 2.4)
	var frein := clampf((1.0 + fx.brk + fx.grip * 0.8) * pow(sp.mass / masse, 0.28), 0.6, 2.2)
	var virage := clampf(1.0 + fx.turn + de * 0.006 + fx.grip * 0.85 + fx.df * 0.6 + (pow(sp.mass / masse, 0.2) - 1.0) + fx.wide * 0.6
		+ ((sp.gc * 100.0 - gc) * 0.004 if gc < sp.gc * 100.0 else 0.0), 0.7, 1.75)
	var libre := 1 if cfg.p.has("ecu") else 0
	var reel := _performances(modele, {"ch": ch, "nm": nm, "mass": masse, "grip": adherence + fx.df, "trac": fx.trac, "gc": gc, "turn": virage,
		"brk": frein, "demul": 1.0 + fx.vm, "trainee": fx.drag, "appui": fx.df, "libre": libre})
	var reel0 := _performances(modele, {})
	var drv := {"vm": r2(reel.vmax / 3.6 * 1.02), "acc": r2(accel), "brk": r2(frein), "turn": r2(virage), "eng": 1.0, "mass": rond(masse),
		"ch": rond(ch), "nm": rond(nm), "grip": r2(adherence + fx.df), "trac": fx.trac, "gc": r2(gc), "demul": r2(1.0 + fx.vm),
		"trainee": fx.drag, "appui": fx.df, "libre": libre}
	return {"ch": int(rond(ch)), "nm": int(rond(nm)), "mass": int(rond(masse)), "t100": r2(reel.t100), "t100s": r2(reel0.t100),
		"vmax": int(rond(reel.vmax)), "vmax0": int(rond(reel0.vmax)), "grip": drv.grip, "brake": drv.brk, "turn": drv.turn,
		"rel": fiabilite, "rel0": rel, "db": int(rond(db)), "gc": r2(gc), "over": r2(exces), "drv": drv, "fx": fx, "sp": sp,
		"legal": infractions(cfg, fx, db, gc, ch / sp.ch)}


## Ce qu'un contrôle relève (js/58 legalOf) : [{id, txt, fix, g (gravité), soft (toléré)}].
static func infractions(cfg: Dictionary, fx: Dictionary, db: float, gc: float, gain: float) -> Array:
	var l := []
	if db > 93.0:
		l.append({"id": "bruit", "txt": "Bruit excessif (%d dB, limite 93 dB)" % int(rond(db)), "fix": "Remplacez l’échappement par un modèle plus silencieux.", "g": 2})
	if fx.tint < 0.15:
		l.append({"id": "vitres", "txt": "Vitres avant trop teintées (moins de 70 % de lumière)", "fix": "Remplacez par une teinte légère.", "g": 2})
	elif fx.tint < 0.3:
		l.append({"id": "vitres", "txt": "Vitres teintées à la limite de la loi", "fix": "Teinte plus claire (≥ 35 %).", "g": 1, "soft": 1})
	if gc < 8.0:
		l.append({"id": "garde", "txt": "Garde au sol insuffisante (%d cm)" % int(rond(gc)), "fix": "Remontez la caisse (combinés filetés) ou changez les ressorts.", "g": 2})
	if cfg.p.has("neon"):
		l.append({"id": "neon", "txt": "Éclairage de plancher non homologué", "fix": "Déposez les néons.", "g": 1})
	if cfg.p.get("tyres", "") == "tyr2":
		l.append({"id": "pneus", "txt": "Pneus non homologués pour la route", "fix": "Remettez des pneus route ou sport.", "g": 2})
	if gain > 1.45:
		l.append({"id": "puissance", "txt": "Puissance non homologuée (+%d %%)" % int(rond((gain - 1.0) * 100.0)), "fix": "Passage à la réception à titre isolé : réduisez la reprogrammation.", "g": 2})
	if cfg.p.get("arch", "") == "ar2":
		l.append({"id": "carrosserie", "txt": "Carrosserie modifiée sans homologation (kit large)", "fix": "Déposez le kit large ou prenez des élargisseurs.", "g": 1})
	return l


# ═══════════ Éléments commandables : {k: "part", id} · {k: "paint", c, f, c2} · {k: "wrap", t, c} · {k: "wheels", m, i, c} ═══════════

## Rayon extérieur du pneu d'origine (m).
static func rayon_pneu(modele: String) -> float:
	var re := RegEx.create_from_string("(\\d+)/(\\d+)\\s*R(\\d+)")
	var m := re.search(str(Catalogues.voiture(modele).get("tyre", "")))
	if m == null:
		return 0.32
	return m.get_string(3).to_float() * 0.0254 / 2.0 + m.get_string(1).to_float() / 1000.0 * m.get_string(2).to_float() / 100.0


## Plus grande jante qui garde un pneu d'au moins 4 cm de flanc.
static func jante_max(modele: String) -> int:
	for i in range(21, 11, -1):
		if i * 0.0254 / 2.0 <= rayon_pneu(modele) - 0.04:
			return i
	return 16


static func nom_couleur(c: int, liste: Array) -> String:
	for x: Array in liste:
		if int(x[1]) == c:
			return str(x[0]).to_lower()
	return "#%06x" % c


static func nom_element(it: Dictionary) -> String:
	var t := Catalogues.tuning()
	match str(it.k):
		"part":
			return str(piece(it.id).get("nom", "?"))
		"paint":
			return "Peinture %s %s%s" % [NOMS_FINITIONS.get(it.f, ""), nom_couleur(it.c, t.couleurs), (", toit " + nom_couleur(it.c2, t.couleurs)) if it.get("c2") != null else ""]
		"wrap":
			return "Covering : %s%s" % [str(t.films[it.t].nom).to_lower(), (" " + nom_couleur(it.c, t.couleurs)) if it.t in ["bandes", "satin"] else ""]
		"wheels":
			return "Jantes %s %d pouces %s" % [str(t.jantes[it.m].nom).to_lower(), it.i, nom_couleur(it.c, COULEURS_JANTES)]
	return "Réglage"


## Devis d'un élément pour ce modèle (js/58 quote) : {nom, price, niv, mo (min), lieu, booth, ok, why}.
static func devis(modele: String, cfg: Dictionary, it: Dictionary) -> Dictionary:
	var t := Catalogues.tuning()
	var sp := base(modele)
	var f := facteur_prix(sp)
	var q := {"nom": "", "price": 0.0, "niv": 1, "mo": 30, "lieu": "both", "booth": false, "ok": true, "why": []}
	var connu: bool = {"part": not piece(str(it.get("id", ""))).is_empty(), "paint": t.peintures.has(it.get("f", "")),
		"wrap": t.films.has(it.get("t", "")), "wheels": t.jantes.has(it.get("m", ""))}.get(it.k, false)
	if not connu:
		q.ok = false
		q.why = ["élément inconnu"]
		return q
	q.nom = nom_element(it)
	match str(it.k):
		"part":
			var p := piece(it.id)
			var c := compatible(modele, cfg, it.id)
			q.merge({"price": prix_piece(modele, it.id), "niv": int(p.niv), "mo": int(p.mo), "lieu": str(p.lieu), "ok": c.ok, "why": c.why}, true)
		"paint":
			var bi: bool = it.get("c2") != null
			var fin: Dictionary = t.peintures[it.f]
			q.merge({"price": rond((float(fin.prix) + (BICOLORE_PRIX if bi else 0.0)) * f / 5.0) * 5.0, "niv": int(fin.niv) + (1 if bi else 0),
				"mo": 480 if bi else 360, "lieu": "style", "booth": true}, true)
		"wrap":
			var film: Dictionary = t.films[it.t]
			q.merge({"price": rond(float(film.prix) * f / 5.0) * 5.0, "niv": int(film.niv), "mo": int(film.mo), "lieu": "style"}, true)
		"wheels":
			var i := int(it.i)
			q.merge({"price": rond((float(t.jantes[it.m].base) + i * 38.0) * f / 5.0) * 5.0, "mo": 90,
				"niv": 1 + int(i >= 18) + int(i >= 20) + int(i - int(sp.inch) >= 3)}, true)
			if i > jante_max(modele):
				q.ok = false
				q.why = ["trop grandes pour cette voiture (%d pouces maximum)" % jante_max(modele)]
			if i < 14:
				q.ok = false
				q.why = ["taille trop petite"]
	return q


## Pose l'élément dans une copie de la configuration.
static func appliquer(cfg: Dictionary, it: Dictionary) -> Dictionary:
	var c := cfg.duplicate(true)
	match str(it.k):
		"part":
			var p := piece(it.id)
			c.p[p.slot] = p.id
			if p.slot == "susp" and p.id != "sus2":
				c.h = 0.0
		"paint":
			c.paint = {"c": int(it.c), "f": str(it.f), "c2": it.get("c2")}
			if c.wrap and c.wrap.t in ["satin", "chrome"]:
				c.wrap = null
		"wrap":
			c.wrap = {"t": str(it.t), "c": int(it.get("c", 0x101114))}
		"wheels":
			c.wheels = {"m": str(it.m), "i": int(it.i), "c": int(it.c)}
	return c


## Dépose un emplacement (ou « paint », « wrap », « wheels ») ; renvoie {cfg, deposees: [ids]} : les pièces qui n'ont plus
## leurs prérequis partent avec.
static func deposer(modele: String, cfg: Dictionary, emplacement: String) -> Dictionary:
	var c := cfg.duplicate(true)
	var parties: Array[String] = []
	if emplacement in ["paint", "wrap", "wheels"]:
		c[emplacement] = null
		return {"cfg": c, "deposees": parties}
	if not c.p.has(emplacement):
		return {"cfg": c, "deposees": parties}
	parties.append(c.p[emplacement])
	c.p.erase(emplacement)
	if emplacement == "susp":
		c.h = 0.0
	var change := true
	while change:
		change = false
		for sl: String in c.p.keys():
			var id: String = c.p[sl]
			if not piece(id).req is Dictionary:
				continue
			var reste := c.duplicate(true)
			reste.p.erase(sl)
			if not compatible(modele, reste, id).ok:
				parties.append(id)
				c.p.erase(sl)
				change = true
				break
	return {"cfg": c, "deposees": parties}


# ═══════════ Banc de puissance ═══════════

## Courbes de puissance et de couple (js/58 curves) : {pts: [{rpm, nm, ch}], pic_ch, pic_ch_rpm, pic_nm, pic_nm_rpm, rouge}.
static func courbes(modele: String, cfg: Dictionary) -> Dictionary:
	var st := bilan(modele, cfg)
	var sp: Dictionary = st.sp
	var ecu := str(cfg.p.get("ecu", ""))
	var rouge: float = sp.rpm * (1.0 + (0.0 if ecu == "" else (0.05 if ecu == "ecu3" else 0.03)))
	var brut := []
	var mx_t := 0.0
	var mx_p := 0.0
	for i in 41:
		var x := 0.14 + 0.86 * i / 40.0
		var t := _forme_couple(x, sp, cfg)
		if cfg.p.has("exh") and x > 0.7:
			t *= 1.0 + (0.05 if cfg.p.exh == "exh3" else 0.025) * (x - 0.7) / 0.3
		if cfg.p.has("adm") and x > 0.6:
			t *= 1.0 + 0.02 * (x - 0.6) / 0.4
		brut.append([x * rouge, t])
		mx_t = maxf(mx_t, t)
		mx_p = maxf(mx_p, t * x * rouge)
	var d := {"pts": [], "pic_ch": 0, "pic_ch_rpm": 0, "pic_nm": 0, "pic_nm_rpm": 0, "rouge": rouge}
	for b: Array in brut:
		var pt := {"rpm": int(rond(b[0])), "nm": int(rond(b[1] / mx_t * st.nm)), "ch": int(rond(b[1] * b[0] / mx_p * st.ch))}
		d.pts.append(pt)
		if pt.ch > d.pic_ch:
			d.pic_ch = pt.ch
			d.pic_ch_rpm = pt.rpm
		if pt.nm > d.pic_nm:
			d.pic_nm = pt.nm
			d.pic_nm_rpm = pt.rpm
	return d


static func _forme_couple(x: float, sp: Dictionary, cfg: Dictionary) -> float:
	if sp.ev:
		return x / 0.15 if x < 0.15 else maxf(0.0, 1.0 - pow(maxf(0.0, x - 0.35) / 0.75, 2.0))
	if cfg.p.get("boost", "") == "cmp":
		return clampf(0.78 + 0.22 * minf(1.0, x * 1.6) - pow(maxf(0.0, x - 0.74), 2.0) * 5.5, 0.0, 1.0)
	if suralimente(sp, cfg):
		var r := clampf((x - 0.17) / 0.2, 0.0, 1.0)
		return clampf(r * r * (3.0 - 2.0 * r) * (1.0 - pow(maxf(0.0, x - 0.66) / 0.5, 2.0) * 1.4), 0.0, 1.0)
	return clampf(1.0 - pow((x - 0.64) / 0.6, 2.0) * 1.5 - ((0.25 - x) * 1.2 if x < 0.25 else 0.0), 0.0, 1.0)
