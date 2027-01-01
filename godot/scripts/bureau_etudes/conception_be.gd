class_name ConceptionBE
extends RefCounted
## Règles des réglages de conception (portage des fonctions de js/18-reglages.js et 22 : choix sans objet, limites d'époque, libellés,
## notes de chaque groupe, points à corriger par étape). Les listes de réglages viennent de la table UI.

const MOTEUR_PISTONS := ["valvetrain", "timing", "camLift", "camOverlap", "camF", "valveMat", "springs", "vvt", "vvl", "cda"]
const CALCULATEUR := ["ecuAdv", "ecuIdle", "launchCtl", "pops", "startStop", "ecuVmax"]
const TABLES := {"camF": "CAMF", "gMat": "GMAT", "gTeeth": "GTEETH", "gSync": "GSYNC", "clutch": "CLUTCH", "config": "CFG", "valvetrain": "VT", "fuelSys": "FS", "timing": "TIMING", "blockMat": "BLOCK", "liner": "LINER", "sump": "SUMP",
	"valveMat": "VALVE", "springs": "SPRING", "intake": "INTAKE", "turboStage": "STAGE", "turboType": "TURBO", "turboBearing": "BEAR", "scType": "SCT", "oilGrade": "OIL", "fuel": "FUEL", "body": "BODY", "enginePos": "POS", "chassis": "CHAS",
	"panels": "PANEL", "gearbox": "GBX", "suspF": "SUSP", "suspR": "SUSP", "compound": "TYRE", "brakeF": "BRK", "brakeR": "BRK", "trim": "TRIM", "media": "MEDIA", "passive": "PASS", "steering": "STEER", "style": "STYLE", "bumper": "BUMPER", "lights": "LIGHTS", "mirrors": "MIRROR"}


## Nom d'un choix débloqué par une technologie (js/22 uLabel), ou "".
static func nom_choix(k: String, v: Variant) -> String:
	if ["ecuFuel", "brakeR", "suspR", "splitter"].has(k):
		return ""
	if v is bool:
		return {"vvt": "calage variable", "vvl": "levée variable", "cda": "désactivation de cylindres", "flex": "capteur d'éthanol", "launchCtl": "départ automatisé", "pops": "cartographies", "startStop": "stop & start", "ecuVmax": "bridage électronique",
			"gCool": "radiateur de boîte", "flatFloor": "fond plat", "abs": "ABS", "tc": "antipatinage", "esp": "ESP"}.get(k, "")
	var directs := {"aspiration": {"sc": "compresseur", "turbo": "turbo", "biturbo": "biturbo", "tri": "triturbo", "quad": "quadriturbo"}, "headMat": {"alu": "culasse alu"}, "internals": {"ti": "bielles titane", "forged": "équipage forgé"},
		"diff": {"lsd": "autobloquant", "active": "différentiel piloté"}, "intercooler": {"air": "échangeur air/air", "water": "échangeur air/eau"}, "rimType": {"alloy": "jantes alliage", "forged": "jantes forgées"}, "wing": {"lip": "becquet", "wing": "aileron"}}
	if directs.has(k):
		return (directs[k] as Dictionary).get(v, "")
	if k == "drive":
		return str((OutilsBE.table("DRV") as Dictionary).get(v, "")).to_lower()
	if k == "manifold" or k == "cat" or k == "muffler":
		var ech: Dictionary = OutilsBE.table("EXH")[{"manifold": "man", "cat": "cat", "muffler": "muf"}[k]]
		return str((ech.get(v, {}) as Dictionary).get("n", "")).to_lower()
	if not TABLES.has(k):
		return ""
	var d := OutilsBE.t(TABLES[k], v)
	return str(d.get("full", d.get("lab", ""))) if k == "config" else str(d.get("n", "")).to_lower()


## Pourquoi un choix `v` du réglage `k` est sans objet ou impossible dans la conception `s` ; "" s'il est permis (js/18, champs `dis`).
static func impossible(k: String, v: Variant, s: Dictionary) -> String:
	var rot := OutilsBE.vrai(OutilsBE.t("CFG", s.config), "rot")
	var diesel := OutilsBE.vrai(OutilsBE.t("FUEL", s.fuel), "diesel")
	var nt := int((OutilsBE.table("NT") as Dictionary).get(s.aspiration, 0))
	var etages: bool = nt > 1 and s.turboStage != "par"
	var sans_calc: bool = s.fuelSys == "carb" or s.fuelSys == "idi"
	var serie := not OutilsBE.t("GEARSETS", s.gearSet).is_empty()
	if rot and MOTEUR_PISTONS.has(k):
		return "Sans objet sur un moteur rotatif"
	if CALCULATEUR.has(k):
		return "Il faut un calculateur" if sans_calc else ""
	match k:
		"vAngle":
			return "Réservé aux moteurs en V" if OutilsBE.t("CFG", s.config).lay != "V" else ""
		"liner":
			return "Bloc en fonte : les cylindres sont usinés directement dans la matière" if (s.blockMat == "iron" or s.blockMat == "cgi") and v != "cast" else ""
		"fuel":
			return "Pas de diesel rotatif" if rot and OutilsBE.vrai(OutilsBE.t("FUEL", v), "diesel") else ""
		"fuelSys":
			var d := OutilsBE.vrai(OutilsBE.t("FS", v), "d")
			return ("Réservé au gazole" if d else "Réservé à l'essence") if d != diesel else ""
		"intake":
			return "Un diesel n'a pas de papillon : il règle sa puissance par la quantité de gazole injectée" if v == "itb" and diesel else ""
		"lambda":
			return "Sans objet sur un diesel" if diesel else ""
		"ecuFuel", "flex":
			return "Sans objet" if sans_calc or diesel else ""
		"injSize", "fuelPress":
			return "Le carburateur n'a pas d'injecteurs" if s.fuelSys == "carb" else ""
		"turboStage":
			return "Il faut au moins deux turbos" if nt < 2 else ""
		"turboType", "turboBearing", "turboSize":
			return "Sans turbo" if nt == 0 else ""
		"scType":
			return "Sans compresseur" if s.aspiration != "sc" else ""
		"boost", "intercooler":
			return "Sans objet : ce moteur n'a ni turbo ni compresseur (atmosphérique)" if s.aspiration == "na" else ""
		"boostLow", "seqRpm", "turboSize2":
			return "Réservé aux turbos étagés ou séquentiels" if not etages else ""
		"enginePos":
			return "Impossible sur cette carrosserie" if not (OutilsBE.t("BODY", s.body).bay as Dictionary).has(v) else ""
		"gears":
			return "Une boîte CVT n'a pas de rapports" if s.gearbox == "cvt" else ""
		"gMat", "gWidth", "gTeeth", "gCool":
			return "Fixé par la boîte choisie" if serie else ""
		"gSync":
			return "Fixé par la boîte choisie" if serie else ("Sans objet sur ce type de boîte" if not OutilsBE.a_synchros(s.gearbox) else "")
		"clutch":
			return "Fixé par la boîte choisie" if serie else ("Pas d'embrayage : convertisseur ou courroie" if not OutilsBE.a_embrayage(s.gearbox) else "")
		"drive":
			var pos := OutilsBE.t("POS", s.enginePos)
			return "Incompatible avec un moteur %s" % str(pos.n).to_lower() if not (pos.drv as Array).has(v) else ""
		"suspR":
			return "Réservé aux tractions (roues avant motrices)" if v == "torsion" and s.drive != "fwd" else ("Réservé aux propulsions (roues arrière motrices)" if v == "dedion" and s.drive == "fwd" else "")
		"seats":
			return "Impossible sur cette carrosserie" if not (OutilsBE.t("BODY", s.body).seats as Array).any(func(x: Variant) -> bool: return int(x) == int(v)) else ""
		"esp":
			return "Il faut d'abord l'ABS" if not s.abs else ""
	return ""


## Applique un choix et ses effets sur les autres réglages (js/18, champs `on` et réglages spéciaux).
static func choisir(k: String, v: Variant, s: Dictionary) -> void:
	s[k] = v
	match k:
		"gearbox":
			var g := OutilsBE.t("GEARSETS", s.gearSet)
			if not g.is_empty() and g.type != v:
				s.gearSet = ""
		"gears", "first", "top":
			s.gearSet = ""
		"gearSet":
			var g := OutilsBE.t("GEARSETS", v)
			if not g.is_empty():
				s.gearbox = g.type
				s.gbxCap = g.cap
				if g.get("r") is Array:
					s.gears = float((g.r as Array).size())
					s.first = g.r[0]
					s.top = g.r[-1]
				else:
					s.first = g.first
					s.top = g.top
		"body":
			var b := OutilsBE.t("BODY", v)
			s.gc = b.gc0
			while float(s.rim) * 25.4 + 2.0 * float(s.tireW) * float(s.profile) / 100.0 > float(b.tireMax) and float(s.profile) > 25.0:
				s.profile = float(s.profile) - 5.0
			while float(s.rim) * 25.4 + 2.0 * float(s.tireW) * float(s.profile) / 100.0 < float(b.tireMax) - 150.0 and float(s.profile) < 80.0:
				s.profile = float(s.profile) + 5.0


## Charge un moteur connu (js/18 engsel) : [groupe, rang] dans ENGINES.
static func charger_moteur(s: Dictionary, groupe: int, rang: int) -> void:
	s.merge((OutilsBE.table("ENG_BASE") as Dictionary).duplicate(true), true)
	s.merge((OutilsBE.table("ENGINES")[groupe][1][rang][1] as Dictionary).duplicate(true), true)
	s.merge({"injSize": 0.0, "ecuIdle": 0.0, "ecuAdv": 0.0, "flex": false, "fuelPress": 3.0, "oilInt": 0.0}, true)


## Valeur d'un curseur, écrite pour le joueur (js/18, champs `f`).
static func valeur(it: Dictionary, x: float, moteur: MoteurBE) -> String:
	var i := int(OutilsBE.rond(x))
	match str(it.k):
		"cam":
			return "%s · %d" % ["Souple" if x < 25.0 else ("Routier" if x < 50.0 else ("Sport" if x < 75.0 else "Course")), i]
		"camLift":
			return "%s · %s mm" % ["Faible" if x < 30.0 else ("Moyenne" if x < 65.0 else "Forte"), OutilsBE.nombre(7.0 + x * 0.07, 1)]
		"camOverlap":
			return "%d° · %s" % [int(OutilsBE.rond(5.0 + x * 0.75)), "doux" if x < 30.0 else ("route" if x < 60.0 else "agressif")]
		"cr":
			return OutilsBE.nombre(x, 1) + " : 1"
		"ecuAdv":
			return "%s%d° par rapport à l'origine" % ["+" if i > 0 else "", i]
		"turboSize", "turboSize2":
			return "%s · %d" % ["Petit" if x < 34.0 else ("Moyen" if x < 67.0 else "Gros"), i]
		"oilFill":
			return "%s l · %d %% du niveau prévu" % [OutilsBE.nombre(moteur.oilCap * x / 100.0, 1), i]
		"gWidth":
			return "%s · %d" % ["Étroite" if x < 30.0 else ("Moyenne" if x < 65.0 else "Large"), i]
		"stiff":
			return "%s · %d" % ["Souple" if x < 30.0 else ("Moyen" if x < 55.0 else ("Ferme" if x < 80.0 else "Piste")), i]
		"rim":
			return "%d pouces" % i
		"profile":
			return "série %d" % i
		"stagger":
			return "+%d mm" % i
	return OutilsBE.nombre(x, int(it.get("d", 0))) + (" " + str(it.u) if it.has("u") else "")


static func libelle(it: Dictionary, s: Dictionary) -> String:
	var nt := int((OutilsBE.table("NT") as Dictionary).get(s.aspiration, 0))
	var rot := OutilsBE.vrai(OutilsBE.t("CFG", s.config), "rot")
	match str(it.k):
		"bore":
			return "Rayon du rotor" if rot else "Alésage"
		"stroke":
			return "Largeur du rotor" if rot else "Course"
		"cam":
			return "Calage des lumières" if rot else "Profil d'arbre à cames"
		"boost":
			return "Pression finale" if nt > 1 and s.turboStage != "par" else "Pression de suralimentation"
		"turboSize":
			return "Taille des petits turbos" if nt > 1 and s.turboStage != "par" else ("Taille des turbos" if nt > 1 else "Taille du turbo")
	return str(it.get("l", ""))


## Note sous le titre d'un groupe (js/18, champs `note`), ou "".
static func note(groupe: String, e: EntrepriseBE) -> String:
	var S := e.S
	var E := e.moteur
	var C := e.vehicule
	var nb := func(x: float, d := 0) -> String: return OutilsBE.nombre(x, d)
	match groupe:
		"Architecture":
			if E.rot > 0.0:
				return "%s · %s cm³ · respire comme un %s cm³ à pistons, car chaque rotor a une combustion par tour d'arbre." % [E.c.full, nb.call(E.disp), nb.call(E.disp * 2.0, -1)]
			var q := float(S.stroke) / float(S.bore)
			return "%s · %s cm³ · %s cm³ par cylindre · %s (course/alésage %s)" % [E.c.full, nb.call(E.disp), nb.call(E.disp / E.n), "moteur supercarré" if q < 0.95 else ("moteur longue course" if q > 1.05 else "moteur carré"), nb.call(q, 2)]
		"Distribution":
			return "%s : %s kg sur ce moteur, compris dans les %s kg du moteur." % [OutilsBE.t("TIMING", S.timing).n, nb.call(E.tmMass, 1), nb.call(E.mass)]
		"Calculateur (ECU)":
			if not E.ecuOn:
				return "Carburateur : pas de calculateur, tout est mécanique." if S.fuelSys == "carb" else "Injection mécanique : pas de calculateur. Seuls le débit et la pression des injecteurs se règlent."
			return "Cartographie pour %s · dosage réel (richesse) λ %s : 1 est le dosage exact, en dessous il y a trop d'essence, au-dessus pas assez · injecteurs ouverts à %s %% à pleine puissance (besoin %s cm³/min, débit %s).%s" % [OutilsBE.t("FUEL", S.ecuFuel).n, nb.call(E.lamAct, 2), nb.call(E.duty * 100.0), nb.call(E.injNeed, -1), nb.call(E.injFlow, -1),
				" ATTENTION : mélange trop pauvre avec le carburant actuel." if E.mism == "lean" else (" Mélange trop riche avec le carburant actuel." if E.mism == "rich" else "")]
		"Suralimentation":
			if not E.turbo:
				return "Compresseur entraîné par le moteur." if E.sc else "Moteur atmosphérique."
			return "%s · %s bar." % [["", "Un turbo", "Deux turbos", "Trois turbos", "Quatre turbos"][E.nt], nb.call(float(S.boost), 2)]
		"Lubrification":
			return "Contenance prévue : %s l · dans le carter : %s l · épaisseur (viscosité) mini conseillée à chaud : %s cSt, cette huile en fait %s. Trop fluide, elle ne protège plus ; trop épaisse, elle freine le moteur." % [nb.call(E.oilCap, 1), nb.call(E.oilCap * E.oilQ, 1), nb.call(E.oilReq, 1), nb.call(float(E.oil.h), 1)]
		"Entretien":
			return "Vidange conseillée tous les %s km pour ce moteur et cette huile · durée de vie estimée %s km." % [nb.call(E.oilRec), nb.call(E.life)]
		"Style":
			var st := OutilsBE.t("STYLE", S.style)
			if e.libre:
				return "%s (apparu en %d) : %s" % [st.n, int(st.y), st.d]
			var f := EntrepriseBE.f_style(S.style, float(e.G.y))
			return "%s (apparu en %d) : %s En %d, %s" % [st.n, int(st.y), st.d, int(e.G.y), "c'est la dernière mode : les clients adorent." if f >= 1.08 else ("ce style reste dans l'air du temps." if f >= 1.0 else "ce style fait vieillot : les ventes en souffrent.")]
		"Implantation du moteur":
			var fi := C.fit
			return "Moteur %s × %s mm · compartiment %s × %s mm : il %s." % [nb.call(fi.len), nb.call(fi.wid), nb.call(fi.max), nb.call(fi.maxW), "rentre" if fi.ok else "ne rentre pas"]
		"Boîte de vitesses":
			var g := OutilsBE.t("GEARSETS", S.gearSet)
			if g.is_empty():
				return "Étagement libre : réglez le nombre de rapports, la première et le dernier rapport."
			return "%s : %s Nm admissibles. Bouger un curseur de rapport repasse en étagement libre." % [str(g.n).get_slice(" · ", 0), nb.call(float(g.cap))]
		"Conception de la boîte":
			if not OutilsBE.t("GEARSETS", S.gearSet).is_empty():
				return "Boîte de série. Passez en étagement libre pour la concevoir vous-même."
			var g := OutilsBE.boite(S)
			return "Pignons : %s Nm%s · le moteur donne %s Nm (%s %% de la limite)." % [nb.call(g.gearCap), " · embrayage : %s Nm" % nb.call(g.clutchCap) if is_finite(g.clutchCap) else "", nb.call(E.peakT), nb.call(E.peakT / float(g.cap) * 100.0)]
		"Roues et pneus":
			return "Monte %s · diamètre %s mm" % [C.tireStr, nb.call(C.od)]
		"Freins":
			return "Disque maxi %s mm avec des jantes de %d pouces" % [nb.call(C.discMax), int(S.rim)]
	return ""


## Contrôles d'une étape (js/22 stepIssues) : {bloque: [], attention: []}.
static func problemes(e: EntrepriseBE, etape: String) -> Dictionary:
	var l: Variant = (OutilsBE.table("STEP_CHK") as Dictionary).get(etape)
	var bloquants: Array = OutilsBE.table("STEP_BLOCK")
	var r := {"bloque": [], "attention": []}
	# une norme non respectée grisait le lancement à la toute dernière étape : elle se lit dès l'étape où elle se corrige
	var ban := EntrepriseBE.interdiction(e.mesurer(e.moteur, e.vehicule), float(e.G.y), true) if not e.libre else {}
	if not ban.is_empty() and (etape == "vente" or etape == ("moteur" if int(ban.ry) in [1992, 1996, 2009, 2017] else "habitacle")):
		(r.bloque if etape == "vente" else r.attention).append({"t": "Vente interdite", "d": "%s. Il faut : %s (étape %s)." % [ban.n, ban.need, "Moteur" if int(ban.ry) in [1992, 1996, 2009, 2017] else "Habitacle"], "lv": "crit"})
	if etape == "vente":
		return r
	for k: Dictionary in e.vehicule.controles:
		if k.lv == "ok" or (l is Array and not (l as Array).has(k.t)):
			continue
		# sans objet à l'époque : aucune solution n'existe encore (js/22 eraMoot)
		if (k.t == "Homologation" and int(e.G.y) < 1992) or (k.t == "Freinage" and int(e.G.y) < 1955) or (k.t == "Lubrification" and k.lv == "warn" and not e.a_tech("a_multigrade")):
			continue
		(r.bloque if k.lv == "crit" and bloquants.has(k.t) else r.attention).append(k)
	return r


## Prix conseillé et coût de fabrication d'une voiture (js/22 newModelHTML).
static func cout(e: EntrepriseBE) -> float:
	return e.cout_fabrication()


static func prix_conseille(e: EntrepriseBE) -> float:
	return e.depuis_monnaie(OutilsBE.arrondi_net(e.en_monnaie(cout(e) * 1.35)))
