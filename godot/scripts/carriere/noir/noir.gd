class_name Noir
extends RefCounted
## Le travail au noir dans la cour du studio (portage de js/43-meca-noir.js, MWN) : des clients trouvés par petites
## annonces, payés en liquide, réparés sans pont (chandelles et cric). La voisine, Mme Ricard, supporte mal le bruit :
## sa jauge d'agacement monte avec chaque geste bruyant (multiplié la nuit, tôt ou tard, le dimanche), l'encombrement,
## les flaques d'huile et les clients mécontents ; au-delà de 85, elle peut dénoncer le travail dissimulé : contrôle,
## amende, saisie, interdiction, avertissement ou licenciement chez l'employeur. On l'apaise (excuses, cadeaux, service
## rendu, bâche, horaires affichés, kit absorbant) ; le statut d'auto-entrepreneur supprime le risque de dénonciation.
## Tous les montants sont des multiples de l'« unité » : la facture d'une vidange au Garage du Coin.
## État (section « carriere », clé « noir ») : voir etat_neuf().

const JOURS := ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]
const JA := ["Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim"]
const NOUVEAU_JOUR := 360      ## js/40 : la voisine se calme à 6 h du matin
const K := {"remise": 0.85, "aeHausse": 1.12, "aeDemande": 1.5, "cotis": 0.22, "decay": 6, "decayCalme": 4,
	"seuilPlainte": 30, "seuilMenace": 60, "seuilDenonce": 85, "tauxAnnonce": [0, 0.09, 0.15],
	"matPrix": {"chandelles": 1.1, "boulonneuse": 2, "bache": 1.5, "horaires": 0.3, "absorbant": 0.18},
	"annoncePrix": [0, 0.12, 0.35], "annonceJours": [0, 7, 14],
	"cadeaux": [["fleurs", "Un bouquet de fleurs", 0.12, 10], ["chocolats", "Une boîte de chocolats", 0.25, 18], ["bouteille", "Une bonne bouteille", 0.45, 28]],
	"vitesseCtl": 3.4, "fuite": 0.7, "emplacement2": 3, "inscriptionAE": 3.5,
	"amendeBase": 1, "amendeGains": 0.7, "amendePatron": 0.6, "amendeMairie": 0.6,
	"repAmende": 8, "interdictionBase": 5, "interdictionPlus": 3, "interdictionMax": 14}
const MAT := {
	"chandelles": ["Chandelles et cric rouleur", "Permet les travaux « dessous » et les roues dans la cour, mais le travail est plus lent (+40 %) et plus bruyant."],
	"boulonneuse": ["Boulonneuse pneumatique et compresseur", "Plus rapide que la clé à la main, mais très bruyante : à réserver aux heures de journée."],
	"bache": ["Grande bâche de chantier", "Cache les voitures aux yeux du voisinage : réduit l'encombrement de moitié (à poser depuis le coffre à outils de la cour)."],
	"horaires": ["Affiche « horaires de travaux »", "Bruit réduit pendant les heures affichées (9 h–19 h, hors dimanche), mais gare au bruit en dehors."],
	"absorbant": ["Kit absorbant (huile)", "Évite la flaque d'une vidange, ou nettoie une flaque. À usage unique."]}
const BRUIT := {"insp": 0.15, "capot": 0.3, "lever": 1.6, "baisser": 0.8, "valise": 0.1, "essai": 4.0}
const EMPLOYEURS_AVERTIS := ["ventoux", "aurele", "brivio", "ing"]

var carriere: Carriere
var n := {}                       ## l'état (c.noir)
var rng := RandomNumberGenerator.new()
var rnd: Callable
var pourquoi: Array = []          ## raisons du multiplicateur de bruit (affichage)
var _derniere_minute := -1.0
var cour: CourNoir                ## la cour en 3D (maison de la voisine, coffre, panneau…)


static func etat_neuf() -> Dictionary:
	return {"gauge": 0.0, "slots": 1, "annonce": null, "dem": [], "rdv": [], "seq": 0,
		"mat": {"chandelles": 0, "boulonneuse": 0, "bache": 0, "horaires": 0, "absorbant": 0}, "mode": "main", "bouche": 0.0, "ban": 0,
		"offenses": 0, "avert": {}, "ae": false, "aeJour": 0, "gains": [], "amendes": [], "flaques": [], "excuses": 0, "cadeaux": [],
		"alliee": 0, "pal": {}, "lastCtl": 0, "ctlPending": null, "log": [], "bacheOn": false, "horairesOn": false, "mairie": 0, "mairieT": -9,
		"actJour": false, "unlocked": false, "hinted": false, "vu": false, "rappel": false, "warnNuit": 0, "mots": 0, "serviceT": -99,
		"stats": {"faits": 0, "gains": 0.0, "amendes": 0.0, "controles": 0}}


func _init(car: Carriere = null) -> void:
	carriere = car
	rng.randomize()
	var r := rng   # variable locale : une fonction anonyme qui lit un membre garderait l'objet en vie pour toujours
	rnd = func() -> float: return r.randf()
	n = etat_neuf()


func lire(d: Variant) -> void:
	_derniere_minute = -1.0            # l'horloge saute à celle de la partie chargée : ces heures-là n'ont pas été vécues
	n = etat_neuf()
	if d is Dictionary:
		var m: Dictionary = (d as Dictionary).duplicate(true)
		var mat: Dictionary = n.mat
		mat.merge(m.get("mat", {}), true)
		var st: Dictionary = n.stats
		st.merge(m.get("stats", {}), true)
		n.merge(m, true)
		n.mat = mat
		n.stats = st


func _a() -> Atelier:
	return carriere.jeu.atelier if carriere and carriere.jeu else null


static func r2(x: float) -> float:
	return ReglesAtelier.r2(x)


static func rond(x: float) -> float:
	return ReglesAtelier.rond(x)


func _r() -> float:
	return float(rnd.call())


func jour() -> int:
	return Partie.jour


## Jour de la semaine (0 = lundi ; le jour 1 est un lundi).
static func dow(d: int) -> int:
	return (d - 1 + 7000) % 7


func dimanche() -> bool:
	return dow(jour()) == 6


func t_abs() -> float:
	return Partie.jour * 1440.0 + Partie.minute


func heure() -> float:
	return Partie.minute / 60.0


## Unité de prix : ce que facture le Garage du Coin pour une vidange, aux tarifs du moment (js/43 unit).
static func unite() -> float:
	return maxf(1.0, float(ReglesAtelier.devis(["huile", "filtre_huile"], "citadine", Catalogues.taux_horaire("garage1")).facture))


static func prix(k: float) -> float:
	return maxf(1.0, rond(unite() * k))


func noter(t: String) -> void:
	(n.log as Array).push_front("Jour %d %s : %s" % [jour(), Partie.heure_texte(), t])
	while (n.log as Array).size() > 12:
		(n.log as Array).pop_back()


# ═══════════ Jauge d'agacement ═══════════

## Multiplicateur de bruit du moment (js/43 mult) : nuit ×3, tôt ou tard ×1,5, dimanche ×2, horaires, voisine conciliante.
func mult() -> float:
	var h := heure()
	var m := 1.0
	pourquoi = []
	if h >= 22.0 or h < 7.0:
		m *= 3.0
		pourquoi.append("nuit")
	elif h < 8.0 or h >= 20.0:
		m *= 1.5
		pourquoi.append("tôt le matin" if h < 8.0 else "tard le soir")
	if dimanche():
		m *= 2.0
		pourquoi.append("dimanche")
	if int(n.mat.horaires) > 0 and n.horairesOn:
		if h >= 9.0 and h < 19.0 and not dimanche():
			m *= 0.75
			pourquoi.append("horaires respectés")
		else:
			m *= 1.25
			pourquoi.append("hors horaires affichés")
	if int(n.alliee) > 0:
		m *= 0.6
		pourquoi.append("voisine conciliante")
	return m


func gauge() -> float:
	return float(n.gauge)


func fixer_gauge(v: float) -> float:
	n.gauge = clampf(r2(v), 0.0, 100.0)
	_paliers()
	if cour:
		cour.maj_fenetre()
	return float(n.gauge)


## Ajoute b points de bruit de base (multiplicateurs appliqués) ; renvoie le gain réel (js/43 bruit).
func bruit(b: float, k := 1.0) -> float:
	if b <= 0.0:
		return 0.0
	var m := mult() * k
	if b >= 0.3:
		n.actJour = true
	if m >= 3.0 and int(n.warnNuit) != jour() and b >= 0.5:
		n.warnNuit = jour()
		Interface.notifier("Il est tard : le bruit porte dans la nuit, la voisine va s'en apercevoir.", "attention")
	var avant := gauge()
	fixer_gauge(avant + b * m)
	return gauge() - avant


func _paliers() -> void:
	var g := gauge()
	if g < 24.0:
		n.pal.p30 = false
	if g < 50.0:
		n.pal.p60 = false
	if g >= float(K.seuilPlainte) and not n.pal.get("p30", false):
		n.pal.p30 = true
		Interface.notifier("Mme Ricard apparaît à sa fenêtre : « C'est quoi, tout ce vacarme chez vous ? »", "attention")
		noter("la voisine se plaint du bruit")
	if g >= float(K.seuilMenace) and not n.pal.get("p60", false):
		n.pal.p60 = true
		n.mots = int(n.mots) + 1
		Interface.notifier("Un mot est glissé sous votre essuie-glace : « Si cela continue, j'appelle les autorités. — Mme Ricard »", "alerte")
		noter("mot de menace laissé sur le pare-brise")


# ═══════════ Gestes dans la cour (crochet Atelier.geste_noir) ═══════════

func pneumatique() -> bool:
	return n.mode == "pneu" and int(n.mat.boulonneuse) > 0


## Un geste sur une voiture au noir (js/43 geste) : bruit selon le geste et l'outil, temps en plus à la clé à la main.
func geste(o: Dictionary, k: String, id: String, m: float) -> void:
	var p := Catalogues.piece(id) if id != "" else {}
	var sous: bool = (not p.is_empty() and (p.zone == "dessous" or p.zone == "roue")) or k in ["roues", "lever", "baisser"]
	var outil := k in ["dep", "pose", "rem", "roues"]
	var pneu := outil and pneumatique()
	var extra := 0.0
	if outil and not pneu:
		extra += m * 0.6
	if sous:
		extra += m * 0.4
	extra = rond(extra)
	var b := float(BRUIT.get(k, 0.0))
	match k:
		"roues":
			b = 3.5 if pneu else 0.9
		"dep", "pose":
			b = 1.8 if pneu else 0.5
		"rem":
			b = 0.9 if pneu else 0.3
	if sous and k in ["dep", "pose", "rem"]:
		b *= 1.3
	bruit(b, 0.5 if o.noir.get("service", false) else 1.0)
	if extra > 0.0 and _a():
		_a().avancer_minutes(extra)
	if k == "dep" and id == "huile" and sous:
		_fuite(o)


## Lever sur chandelles (crochet Atelier.levage_noir) : il faut le cric et les chandelles.
func raison_levage(_o: Dictionary) -> String:
	if int(n.mat.chandelles) > 0:
		return ""
	return "Pas de pont ici : il faut des chandelles et un cric rouleur (en vente chez Pièces Auto Express, onglet « Matériel du noir »)."


func _fuite(o: Dictionary) -> void:
	if int(n.mat.absorbant) > 0:
		n.mat.absorbant = int(n.mat.absorbant) - 1
		Interface.notifier("Vous étalez du produit absorbant sous le carter : pas de flaque.", "bien")
		return
	if _r() < float(K.fuite):
		var q: Vector3 = cour.emplacement(int(o.get("pont", 0))) if cour else Vector3.ZERO
		(n.flaques as Array).append({"x": r2(q.x + (_r() - 0.5) * 1.4), "z": r2(q.z + (_r() - 0.5) * 2.4), "r": r2(0.45 + _r() * 0.3)})
		if cour:
			cour.maj()
		Interface.notifier("De l'huile coule sur le sol de la cour : une flaque. Un kit absorbant aurait évité cela.", "attention")


func nettoyer_flaque(i: int) -> String:
	if i < 0 or i >= (n.flaques as Array).size():
		return ""
	if int(n.mat.absorbant) < 1:
		return "Il faut un kit absorbant pour nettoyer l'huile (Pièces Auto Express, onglet « Matériel du noir »)."
	n.mat.absorbant = int(n.mat.absorbant) - 1
	(n.flaques as Array).remove_at(i)
	if _a():
		_a().avancer_minutes(6)
	if cour:
		cour.maj()
	return ""


# ═══════════ Demandes de clients ═══════════

## Annonces débloquées (js/43 unlocked) : une première paie, ou une clé dynamométrique / une valise à soi.
func debloque() -> bool:
	if n.unlocked:
		return true
	var ok := int(carriere.c.stats.paid) >= 1
	if _a() and (_a().inventaire.a_outil("cle_dyn") or _a().inventaire.a_outil("valise")):
		ok = true
	if ok:
		n.unlocked = true
		if not n.hinted:
			n.hinted = true
			Interface.notifier("Réparer chez soi, non déclaré et payé en liquide (« au noir ») ? Déposez une petite annonce au panneau devant Pièces Auto Express. C'est interdit : gare aux voisins.", "info")
	return bool(n.unlocked)


## Un rappel, une seule fois : le premier soir libre d'un joueur qui n'a jamais ouvert les petites annonces (le message de la première paie
## passe inaperçu, derrière la fenêtre de la paie).
func rappeler() -> void:
	if n.rappel or n.vu or not n.unlocked or int(n.stats.faits) > 0 or Interface.panneau_actif() or carriere.fin_de_journee().is_empty():
		return
	n.rappel = true
	Interface.notifier("Soirée libre ? Le panneau de petites annonces, devant Pièces Auto Express, propose des réparations au noir.", "info")


## Travail demandé (js/43 pickJob) : à votre niveau, avec vos outils ; les travaux « dessous » sans chandelles sont rares.
func choisir_travail(o: Dictionary = {}) -> Dictionary:
	var a := _a()
	var leve := int(n.mat.chandelles) > 0
	var ok_ids := func(ids: Array) -> bool:
		for id: String in ids:
			var p := Catalogues.piece(id)
			if a.niveau(str(p.comp)) < int(p.niv) or (p.outil != "cles" and not a.inventaire.a_outil(str(p.outil))):
				return false
		return true
	var besoin_levage := func(ids: Array) -> bool:
		for id: String in ids:
			var z := str(Catalogues.piece(id).zone)
			if z == "dessous" or z == "roue":
				return true
		return false
	if o.has("tpl"):
		var t := ReglesAtelier.modele_travaux(str(o.tpl))
		if not t.is_empty():
			return {"ids": (t[2] as Array).duplicate(), "nom": t[1], "tpl": t[0], "lift": besoin_levage.call(t[2])}
	if o.has("symp"):
		var y := ReglesAtelier.symptome(str(o.symp))
		if not y.is_empty():
			return {"ids": [y.c], "nom": y.txt, "symp": y.id, "lift": besoin_levage.call([y.c])}
	if _r() < 0.2:
		var ys := Catalogues.symptomes().filter(func(y: Dictionary) -> bool:
			var p := Catalogues.piece(str(y.c))
			return ok_ids.call([y.c]) and int(y.dn) <= a.niveau("diagnostic") and (not p.get("hid", false) or a.inventaire.a_outil("valise")) and (not besoin_levage.call([y.c]) or leve))
		if not ys.is_empty():
			var y: Dictionary = ys[int(floor(_r() * ys.size()))]
			return {"ids": [y.c], "nom": y.txt, "symp": y.id, "lift": besoin_levage.call([y.c])}
	var pool := []
	for t: Array in Catalogues.modeles_travaux():
		if not ok_ids.call(t[2]):
			continue
		var nl: bool = besoin_levage.call(t[2])
		if nl and not leve and _r() > 0.25:
			continue
		pool.append([t, float(t[3]) * (0.5 if nl and not leve else 1.0), nl])
	if pool.is_empty():
		return {}
	var tot := 0.0
	for x: Array in pool:
		tot += float(x[1])
	var r := _r() * tot
	var s: Array = pool[0]
	for x: Array in pool:
		r -= float(x[1])
		if r <= 0.0:
			s = x
			break
	return {"ids": (s[0][2] as Array).duplicate(), "nom": s[0][1], "tpl": s[0][0], "lift": s[2]}


static func abs_de(d: int, mm: float) -> float:
	return d * 1440.0 + mm


## Heure du rendez-vous (js/43 rdvTime) : aujourd'hui (35 %, avant 17 h) ou les jours suivants, surtout en journée.
func heure_rdv(o: Dictionary = {}) -> float:
	if o.has("rdvIn"):
		return t_abs() + maxf(0.0, float(o.rdvIn))
	var h0 := heure()
	var off := 0 if (_r() < 0.35 and h0 < 17.0) else (1 if _r() < 0.7 else 2)
	var mm := 0.0
	if off == 0:
		var d0 := maxf(h0 + 2.0, 9.0)
		mm = rond((d0 + _r() * (19.5 - d0)) * 60.0 / 10.0) * 10.0
	else:
		var r := _r()
		mm = rond(((9.0 + _r() * 9.5) if r < 0.8 else ((19.0 + _r() * 2.5) if r < 0.95 else (7.0 + _r() * 1.5))) * 60.0 / 10.0) * 10.0
	return abs_de(jour() + off, fmod(mm, 1440.0))


func texte_rdv(t: float) -> String:
	var d := int(floor(t / 1440.0))
	var m := fmod(t, 1440.0)
	return "%s · jour %d à %02d:%02d" % [JA[dow(d)], d, int(m / 60.0), int(fmod(m, 60.0))]


## Une demande (js/43 makeRequest) : prix = 85 % de la facture du Garage du Coin (± 8 %), jamais sous le coût + 15 %.
func demande(o: Dictionary = {}) -> Dictionary:
	var job := choisir_travail(o)
	if job.is_empty():
		return {}
	var y := ReglesAtelier.symptome(str(job.symp)) if job.has("symp") else {}
	var mod: Array = o.get("mod", ReglesAtelier.voiture_pour("garage1", job.ids, y, rng))
	var taux := Catalogues.taux_horaire("garage1")
	var q := ReglesAtelier.devis(job.ids, str(mod[2]), taux, 15.0 if job.has("symp") else 0.0)
	var p := float(o.prix) if o.has("prix") else float(q.facture) * float(K.remise) * (float(K.aeHausse) if n.ae else 1.0) * (0.92 + _r() * 0.16)
	p = maxf(rond(p), ceilf(float(q.cout) * 1.15))
	var rdv := heure_rdv(o)
	n.seq = int(n.seq) + 1
	var noms: Array = Catalogues.donnees("travaux").get("noms_clients", ["Dupuis"])
	var r := {"id": "r%d" % int(n.seq), "client": "%s %s" % [ReglesAtelier.CIVILITES[int(floor(_r() * ReglesAtelier.CIVILITES.size()))], noms[int(floor(_r() * noms.size()))]],
		"mod": mod, "color": ReglesAtelier.COULEURS[int(floor(_r() * ReglesAtelier.COULEURS.size()))], "tpl": job.get("tpl"), "symp": job.get("symp"),
		"ids": job.ids, "nom": job.nom, "lift": job.lift, "prix": p, "cout": q.cout, "taux": taux, "rdv": rdv, "exp": maxf(rdv - 30.0, t_abs() + 30.0), "st": "new", "t": t_abs()}
	(n.dem as Array).append(r)
	while (n.dem as Array).size() > 6:
		(n.dem as Array).pop_front()
	Interface.notifier("Nouvelle demande au noir : %s, %s %s. « %s » — %s en liquide, rendez-vous %s. Voir le carnet (%s)." % [r.client, mod[0], mod[1], r.nom, Partie.euros(p), texte_rdv(rdv), Reglages.nom_touche("noir")], "info")
	noter("demande de " + str(r.client))
	return r


func accepter(id: String) -> bool:
	for r: Dictionary in n.dem:
		if r.id == id:
			if r.lift and int(n.mat.chandelles) <= 0:
				Interface.notifier("Ce travail demande de passer sous la voiture : il vous faut des chandelles et un cric rouleur.", "attention")
				return false
			(n.dem as Array).erase(r)
			r.st = "ok"
			(n.rdv as Array).append(r)
			Interface.notifier("Rendez-vous accepté : %s, %s. Pensez à acheter les pièces." % [r.client, texte_rdv(float(r.rdv))], "bien")
			if int(n.ban) > jour() and not n.ae:
				Interface.notifier("Rappel : vous êtes interdit de travail au noir jusqu'au jour %d. Une nouvelle dénonciation doublerait l'amende." % int(n.ban), "attention")
			return true
	return false


func refuser(id: String) -> bool:
	for r: Dictionary in n.dem:
		if r.id == id:
			(n.dem as Array).erase(r)
			return true
	return false


func voitures() -> Array:
	return _a().ordres.filter(func(o: Dictionary) -> bool: return o.has("noir") and not Atelier.sur_route(o) and o.get("etat", "") != "depart") if _a() else []


func _arrivee(r: Dictionary) -> bool:
	var opts := {}
	if r.get("tpl") != null:
		opts.tpl = r.tpl
	elif r.get("symp") != null:
		opts.symp = r.symp
	else:
		opts.travaux = r.ids
	var o := _a().client_noir({"zone": "cour", "mod": r.mod, "color": r.color, "client": r.client, "taux": r.taux, "prix": r.prix, "req": r.id, "libres": int(n.slots)}, opts)
	if o.is_empty():
		return false
	r.car = o.id
	r.arrive = t_abs()
	o.arrive_noir = t_abs()
	Interface.notifier("%s arrive avec sa %s %s (cour, emplacement %d) : « %s ». Prix convenu : %s en liquide." % [r.client, r.mod[0], r.mod[1], int(o.pont) + 1, r.nom, Partie.euros(float(r.prix))], "info")
	return true


## Chaque minute (js/43 onMinute) : arrivées aux rendez-vous, voitures oubliées, demandes expirées.
func minute() -> void:
	var now := t_abs()
	for r: Dictionary in (n.rdv as Array).duplicate():
		if r.get("car") != null:
			var o := _a().ordre_par_id(str(r.car))
			if o.is_empty() or o.get("etat", "") == "depart":
				(n.rdv as Array).erase(r)
				continue
			if now - float(r.arrive) > 3.0 * 1440.0:
				_a()._faire_partir(o)
				(n.rdv as Array).erase(r)
				_a().reputation = clampf(r2(_a().reputation - 3.0), 0.0, 100.0)
				n.bouche = maxf(0.0, float(n.bouche) - 1.0)
				fixer_gauge(gauge() + 8.0)
				Interface.notifier("%s est venu récupérer sa voiture, trop longtemps immobilisée : il n'est pas content et le voisinage a vu la voiture traîner." % r.client, "alerte")
			continue
		if now >= float(r.rdv) and PrechauffageVoitures.pret(_a().jeu):
			if not _arrivee(r) and now > float(r.rdv) + 90.0:
				(n.rdv as Array).erase(r)
				_a().reputation = clampf(r2(_a().reputation - 1.5), 0.0, 100.0)
				n.bouche = maxf(0.0, float(n.bouche) - 0.5)
				Interface.notifier("%s est reparti : aucun emplacement libre dans la cour à l'heure du rendez-vous." % r.client, "attention")
	for r: Dictionary in (n.dem as Array).duplicate():
		if now > float(r.exp):
			(n.dem as Array).erase(r)
			Interface.notifier("La demande de %s a expiré : il a trouvé un autre mécanicien." % r.client, "info")


# ═══════════ Voiture rendue ═══════════

## Ce que paie le client (js/43 payOf, crochet Atelier.paie_noir) : selon la note ; rien si la panne n'est pas réparée.
func paie(o: Dictionary, ev: Dictionary) -> float:
	var x: Dictionary = o.get("noir", {})
	if x.is_empty() or x.get("service", false):
		return 0.0
	var f: float = 0.0 if ev.get("nonResolu", false) else [0.0, 0.3, 0.6, 0.85, 1.0, 1.0][clampi(int(ev.note), 0, 5)]
	return rond(float(x.get("prix", 0.0)) * f)


## Une voiture au noir rendue (js/43 onJobDone) : gains, cotisations de l'auto-entrepreneur, bouche-à-oreille, clients fâchés.
func rendue(job: Dictionary) -> void:
	if not job.get("noir", false) or str(job.get("ext", "")) != "":
		return   # dépannage sur la route : js/63
	n.stats.faits = int(n.stats.faits) + 1
	n.actJour = true
	if job.get("service", false):
		fixer_gauge(gauge() - 35.0)
		n.alliee = 7
		n.serviceT = jour()
		_a().reputation = clampf(r2(_a().reputation + 1.0), 0.0, 100.0)
		Interface.notifier("Mme Ricard est ravie : « Vous êtes un voisin charmant ! » Son agacement tombe, et elle sera plus tolérante pendant une semaine.", "bien")
		noter("service rendu à Mme Ricard")
		return
	for r: Dictionary in (n.rdv as Array).duplicate():
		if r.get("car") == job.id:
			(n.rdv as Array).erase(r)
	var pay := float(job.get("pay", 0.0))
	if pay > 0.0:
		(n.gains as Array).append({"j": jour(), "x": pay, "client": job.client, "voiture": job.voiture})
		while (n.gains as Array).size() > 40:
			(n.gains as Array).pop_front()
		n.stats.gains = r2(float(n.stats.gains) + pay)
	if n.ae and pay > 0.0:
		var cot := rond(pay * float(K.cotis))
		if cot > 0.0:
			Partie.argent -= cot
			Partie.argent_change.emit(Partie.argent)
			Interface.notifier("Cotisations auto-entrepreneur (22 %%) : −%s" % Partie.euros(cot), "info")
	var note := int(job.get("note", 3))
	n.bouche = clampf(float(n.bouche) + (1.0 if note >= 4 else (0.3 if note == 3 else -1.0)), 0.0, 10.0)
	if note <= 2:
		fixer_gauge(gauge() + 10.0)
		Interface.notifier("%s n'est pas content et en parle dans le quartier : la voisine l'apprend." % job.client, "attention")
		if not n.ae and _r() < (0.3 if note <= 1 else 0.15):
			Interface.notifier("%s, furieux, menace de vous signaler." % job.client, "alerte")
			denoncer("client")


# ═══════════ Dénonciation et contrôle ═══════════

func gains_recents() -> float:
	var t := 0.0
	for g: Dictionary in n.gains:
		if int(g.j) >= jour() - 14 and int(g.j) >= int(n.lastCtl):
			t += float(g.x)
	return t


## Dénonciation (js/43 denonce) : un contrôleur se met en route ; auto-entrepreneur : la mairie (nuisances).
func denoncer(src := "voisine", maintenant := false) -> Dictionary:
	if n.ae:
		mairie()
		return {}
	if n.ctlPending != null:
		return {}
	n.ctlPending = {"src": src, "t": t_abs()}
	Interface.notifier("Un client mécontent a prévenu les services de contrôle…" if src == "client" else "Mme Ricard a appelé les autorités : un contrôleur est en route !", "alerte")
	if maintenant:
		return controle(src)
	if cour:
		cour.controleur_arrive()
	return {}


func mairie() -> void:
	if int(n.mairieT) >= jour() - 1 and int(n.mairie) > 0:
		return
	n.mairieT = jour()
	n.mairie = int(n.mairie) + 1
	if int(n.mairie) == 1:
		Interface.notifier("Courrier de la mairie : avertissement pour nuisances sonores. Un second signalement entraînera une amende.", "alerte")
		noter("avertissement de la mairie (nuisances)")
		fixer_gauge(70.0)
	else:
		var f := minf(prix(float(K.amendeMairie)), maxf(prix(0.3), Partie.argent * 0.75))
		Partie.argent -= f
		Partie.argent_change.emit(Partie.argent)
		(n.amendes as Array).append({"j": jour(), "x": f, "motif": "nuisances sonores"})
		n.stats.amendes = r2(float(n.stats.amendes) + f)
		Interface.notifier("La mairie vous inflige une amende pour nuisances : %s." % Partie.euros(f), "alerte")
		noter("amende de la mairie")
		fixer_gauge(65.0)


## Le contrôle (js/43 controle) : amende, saisies, clients partis, réputation, interdiction, employeur prévenu.
func controle(src: String) -> Dictionary:
	var u := unite()
	var today := jour()
	var rep := {"src": src}
	var interdit := int(n.ban) > today
	var amende := rond(u * float(K.amendeBase) + float(K.amendeGains) * gains_recents())
	if interdit:
		amende *= 2.0
	var e := carriere.employeur()
	var extra := rond(u * float(K.amendePatron)) if e.id == "patron" else 0.0
	amende += extra
	var cap := maxf(u, Partie.argent * (0.9 if interdit else 0.75))
	amende = rond(minf(amende, cap))
	if amende > 0.0:
		Partie.argent -= amende
		Partie.argent_change.emit(Partie.argent)
	(n.amendes as Array).append({"j": today, "x": amende, "motif": "travail dissimulé" + (" (récidive pendant l'interdiction)" if interdit else "")})
	n.stats.amendes = r2(float(n.stats.amendes) + amende)
	n.stats.controles = int(n.stats.controles) + 1
	rep.amende = amende
	rep.double = interdit
	rep.extra = extra
	# saisies
	var inv := _a().inventaire
	rep.pieces = inv.objets.size()
	while inv.objets.size() > 0:
		inv.retirer(inv.objets.size() - 1)
	var outils := []
	for k: String in ["chandelles", "boulonneuse"]:
		if int(n.mat[k]) > 0:
			n.mat[k] = 0
			outils.append("chandelles et cric rouleur" if k == "chandelles" else "boulonneuse pneumatique")
	if int(n.mat.absorbant) > 0:
		n.mat.absorbant = 0
		outils.append("kits absorbants")
	if n.mode == "pneu":
		n.mode = "main"
	rep.outils = outils
	var partis := []
	for o: Dictionary in voitures():
		if o.noir.get("service", false):
			continue
		partis.append(o.client)
		_a()._faire_partir(o)
	n.rdv = []
	rep.partis = partis
	_a().reputation = clampf(r2(_a().reputation - float(K.repAmende)), 0.0, 100.0)
	n.offenses = int(n.offenses) + 1
	var jours := mini(int(K.interdictionMax), int(K.interdictionBase) + int(K.interdictionPlus) * (int(n.offenses) - 1))
	n.ban = today + jours
	rep.jours = jours
	n.annonce = null
	n.bouche = maxf(0.0, float(n.bouche) - 3.0)
	n.lastCtl = today
	n.ctlPending = null
	fixer_gauge(40.0)
	rep.emp = null
	if EMPLOYEURS_AVERTIS.has(str(e.id)):
		n.avert[e.id] = int(n.avert.get(e.id, 0)) + 1
		if int(n.avert[e.id]) >= 2:
			n.avert[e.id] = 0
			carriere.c.refus[e.id] = today + 14
			carriere.embaucher("aucun")
			_a().reputation = clampf(r2(_a().reputation - 5.0), 0.0, 100.0)
			rep.emp = "licencie"
		else:
			rep.emp = "avertissement"
	elif e.id == "patron":
		rep.emp = "patron"
	noter("contrôle : amende " + Partie.euros(amende))
	return rep


# ═══════════ Heures et jours ═══════════

## Chaque heure (js/43 onHour) : encombrement, annonce, demandes (9 h–20 h), dénonciation au-delà de 85.
func heure_suivante(h: int) -> void:
	debloque()
	var now := t_abs()
	var plus := 0
	var vs := voitures()
	for o: Dictionary in vs:
		if now - float(o.get("arrive_noir", now)) > 1440.0:
			plus += 1
	var enc := vs.size() * 0.12 + plus * 0.5 + (n.flaques as Array).size() * 0.25
	if int(n.mat.bache) > 0 and n.bacheOn:
		enc *= 0.5
	if enc > 0.0:
		fixer_gauge(gauge() + enc)
	if n.annonce is Dictionary and jour() > int(n.annonce.fin):
		n.annonce = null
		Interface.notifier("Votre annonce n'est plus affichée.", "info")
	if n.annonce is Dictionary and h >= 9 and h < 20 and (n.dem as Array).size() + (n.rdv as Array).size() < 5:
		var p := float(K.tauxAnnonce[int(n.annonce.tier)]) * (1.0 + 0.12 * float(n.bouche)) * (float(K.aeDemande) if n.ae else 1.0)
		if _r() < p:
			demande()
	if gauge() >= float(K.seuilDenonce):
		var p := 0.03 + 0.17 * (gauge() - float(K.seuilDenonce)) / (100.0 - float(K.seuilDenonce))
		if int(n.ban) > jour():
			p *= 1.5
		if _r() < p:
			denoncer("voisine")


## Chaque jour (js/43 onDay) : la jauge redescend (plus vite après une journée calme), cadeaux oubliés.
func jour_suivant(_d: int) -> void:
	fixer_gauge(gauge() - float(K.decay) - (0.0 if n.actJour else float(K.decayCalme)))
	n.actJour = false
	n.excuses = maxi(0, int(n.excuses) - 1)
	if int(n.alliee) > 0:
		n.alliee = int(n.alliee) - 1
	n.cadeaux = (n.cadeaux as Array).filter(func(x: Variant) -> bool: return int(x) > jour() - 3)
	if dow(jour()) == 6 and int(n.stats.faits) > 0 and debloque():
		Interface.notifier("Dimanche : le voisinage est au repos, le bruit sera doublement remarqué.", "info")


## Appelé à chaque image : minutes, heures et jours écoulés.
func avancer() -> void:
	var t := t_abs()
	if _derniere_minute < 0.0 or t < _derniere_minute:
		_derniere_minute = t
		return
	_derniere_minute = Partie.rejouer(_derniere_minute, t, _instant)
	rappeler()


## Une minute de l'horloge : la minute, l'heure pleine, puis à 6 h le nouveau jour (js/40 stepMin).
func _instant() -> void:
	minute()
	var m := posmod(int(Partie.minute), 1440)
	if m % 60 == 0:
		heure_suivante(m / 60)
	if m == NOUVEAU_JOUR:
		jour_suivant(Partie.jour)


# ═══════════ Achats, annonces, voisine, statut ═══════════

func acheter_materiel(k: String) -> String:
	if not MAT.has(k):
		return "Inconnu."
	var c := prix(float(K.matPrix[k]))
	if k != "absorbant" and int(n.mat[k]) > 0:
		return "Déjà acheté."
	if not Partie.depenser(c):
		return "Pas assez d'argent."
	n.mat[k] = int(n.mat[k]) + 1 if k == "absorbant" else 1
	if k == "boulonneuse":
		n.mode = "pneu"
	if k == "bache":
		n.bacheOn = false
	if k == "horaires":
		n.horairesOn = false
	if cour:
		cour.maj()
	return ""


## Petite (1) ou grande (2) annonce (js/43 act ann1/ann2).
func deposer_annonce(t: int) -> String:
	var c := prix(float(K.annoncePrix[t]))
	if not Partie.depenser(c):
		return "Pas assez d'argent."
	var fin := jour() + int(K.annonceJours[t])
	var a: Variant = n.annonce
	n.annonce = {"tier": maxi(t, int(a.tier) if a is Dictionary else 0), "fin": maxi(fin, int(a.fin) if a is Dictionary else 0)}
	return ""


func amenager_emplacement() -> String:
	var c := prix(float(K.emplacement2))
	if int(n.slots) >= 2:
		return "Déjà aménagé."
	if not Partie.depenser(c):
		return "Pas assez d'argent."
	n.slots = 2
	if cour:
		cour.maj()
	return ""


func s_excuser() -> String:
	var eff := maxf(0.0, 8.0 - 4.0 * int(n.excuses))
	var t := ""
	if int(n.excuses) >= 2:
		fixer_gauge(gauge() + 2.0)
		t = "« Vos excuses, j'en ai assez ! » Elle claque la porte : elle est encore plus agacée."
	else:
		fixer_gauge(gauge() - eff)
		t = "Mme Ricard accepte vos excuses, du bout des lèvres." if eff > 0.0 else "« Vous vous excusez tout le temps, mais rien ne change. »"
	n.excuses = int(n.excuses) + 1
	return t


func offrir(id: String) -> String:
	for g: Array in K.cadeaux:
		if g[0] == id:
			var c := rond(unite() * float(g[2]))
			if not Partie.depenser(c):
				return "Pas assez d'argent."
			var eff := float(g[3]) * pow(0.6, (n.cadeaux as Array).size())
			(n.cadeaux as Array).append(jour())
			fixer_gauge(gauge() - eff)
			return "%s : Mme Ricard est touchée%s. Son agacement baisse." % [g[1], " (mais elle se lasse)" if eff < float(g[3]) * 0.5 else ""]
	return ""


## Réparer gratuitement la voiture de la voisine (js/43 v_serv).
func rendre_service() -> String:
	if voitures().size() >= int(n.slots) or jour() - int(n.serviceT) < 4:
		return "Pas maintenant."
	var job := choisir_travail()
	var ok: bool = not job.is_empty() and not job.lift
	var opts := {"symp": job.symp} if ok and job.has("symp") else {"tpl": job.tpl if ok else "essuie"}
	var o := _a().client_noir({"zone": "cour", "mod": ["Pasco", "Volta", "citadine", "clio4"], "color": 0xe0a8c8, "client": "Mme Ricard",
		"taux": Catalogues.taux_horaire("garage1"), "prix": 0, "service": true, "libres": int(n.slots)}, opts)
	if o.is_empty():
		return "Pas de place dans la cour pour sa voiture."
	o.arrive_noir = t_abs()
	Interface.notifier("Mme Ricard vous confie sa voiture (cour, emplacement %d) : « %s ». Réparez-la gratuitement." % [int(o.pont) + 1, _a().demande(o)], "bien")
	return ""


func inscrire_ae() -> String:
	var c := prix(float(K.inscriptionAE))
	if n.ae:
		return "Déjà inscrit."
	if not Partie.depenser(c):
		return "Pas assez d'argent."
	n.ae = true
	n.aeJour = jour()
	n.ctlPending = null
	n.ban = 0
	return ""
