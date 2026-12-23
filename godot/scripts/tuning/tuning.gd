class_name Tuning
extends Node
## Personnalisation des voitures du joueur (portage de js/58, MWTUNE §4) : ce qui est posé sur chaque voiture, ce que
## chaque atelier sait faire, achats, dépose, réglages, contrôle technique, conformité lue par la police.
##
## ═══ API (`Tuning.de(jeu)`) ═══
##   cfg() → configuration de la voiture du joueur (format ReglesTuning) · bilan() · cle() · modele()
##   capacites(zone) → {any, sport, style, booth, bench, owner, diy, taux} · offre(it, zone) → devis complet
##   poser(it, zone) → {ok, msg} · deposer(emplacement) → [ids déposés] · regler_chassis(h, dureté) · regler_neon(couleur)
##   equiper(zone, "banc" | "cabine") → raison du refus ou "" · controle_technique() → {ok, legal} · conformite(voiture)
## Événement : tuning:change {cle}. Sauvegarde : section « tuning ».

const TAUX := {"tune1": 110.0, "tune2": 98.0}
const EMPLOIS := {"prepa": "tune1", "style": "tune2"}   ## emploi → atelier (js/58 workZone)
const PRIX_CT := 78.0
const JOURS_CT := 30
const PORTEE := 45.0        ## la voiture doit être devant l'atelier (m, au-delà de ses murs)

var jeu: Jeu
var carriere: Carriere
var etat := etat_neuf()
var _applique := ""         ## configuration dessinée sur la voiture du joueur (modèle + JSON)


static func etat_neuf() -> Dictionary:
	return {"v": 1, "cars": {}, "ct": {}, "equip": {}}


static func de(p_jeu: Jeu) -> Tuning:
	return p_jeu.get_node_or_null("Tuning") as Tuning


func _ready() -> void:
	add_to_group("onglets_carnet")
	Partie.evenement.connect(_sur_evenement)


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)


func _sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "conduite:modele" and d.get("voiture") == jeu.voiture:
		# la carrosserie vient d'être refaite ; la carrière finit d'abord de changer la voiture du joueur
		_applique = ""
		appliquer.call_deferred()


# ═══════════ Voitures ═══════════

func cle() -> String:
	return str(carriere.voiture_joueur().get("id", "vieille"))


func modele() -> String:
	return str(carriere.voiture_joueur().get("model", "golf4"))


func cfg() -> Dictionary:
	return etat.cars.get(cle(), ReglesTuning.config_vide())


func bilan() -> Dictionary:
	return ReglesTuning.bilan(modele(), cfg())


## Redessine la voiture du joueur et règle sa conduite et son bruit d'après sa configuration.
func appliquer() -> void:
	var v := jeu.voiture
	if v == null or not is_instance_valid(v) or v.carrosserie == null or v.modele_id != modele():
		return
	var c := cfg()
	var sig := modele() + cle() + JSON.stringify(c)
	if sig == _applique:
		return
	_applique = sig
	RenduTuning.appliquer(v.carrosserie, c)
	# voiture d'origine : réglages vides, la physique reste celle de la fiche
	v.regler_reglages({} if (c.p as Dictionary).is_empty() and c.wheels == null else bilan().drv)
	if v.son:
		v.son.sport = clampf(ReglesTuning.effets(c).snd, 0.0, 1.0)


func _changer(c: Dictionary) -> void:
	if ReglesTuning.est_origine(c):
		etat.cars.erase(cle())
	else:
		etat.cars[cle()] = c
	appliquer()
	Partie.emettre("tuning:change", {"cle": cle()})


# ═══════════ Ateliers ═══════════

func zone_travail() -> String:
	var emploi := str(carriere.c.emp)
	return EMPLOIS.get(emploi, jeu.atelier.zone_emploi())


## Ce qu'on peut faire dans ce lieu (js/58 caps).
func capacites(zone: String) -> Dictionary:
	var eq: Dictionary = etat.equip.get(zone, {})
	var a_moi := zone != "" and carriere.possede(zone)
	var c := {"zone": zone, "nom": str(Monde.zone(zone).get("nom", "")) if zone != "" else "",
		"sport": zone == "tune1" or eq.has("banc"), "bench": zone == "tune1" or eq.has("banc"),
		"style": zone == "tune2" or eq.has("cabine"), "booth": zone == "tune2" or eq.has("cabine"),
		"owner": a_moi, "diy": a_moi or (zone != "" and zone_travail() == zone),
		"taux": TAUX.get(zone, float(Immobilier.bien(zone).get("taux", 77.0)) * 1.1)}
	c.any = c.sport or c.style
	return c


## Raison pour laquelle la voiture du joueur ne peut pas être travaillée ici, ou "".
func absente(zone: String) -> String:
	if not capacites(zone).any:
		return "Il faut un atelier de préparation ou un garage équipé pour modifier votre voiture."
	if not carriere.essai.is_empty():
		return "Cette voiture est à l’essai : elle n’est pas à vous."
	var z := Monde.zone(zone)
	var p := jeu.voiture.global_position
	if Vector2(p.x - float(z.x), p.z - float(z.z)).length() > float(z.w) / 2.0 + float(z.d) / 2.0 + PORTEE:
		return "Amenez votre voiture devant l’atelier pour la modifier."
	return ""


## Devis d'un élément posé ici (js/58 offerOf) : pièce, main-d'œuvre (gratuite si l'on sait le faire et qu'on est chez soi).
func offre(it: Dictionary, zone: String) -> Dictionary:
	var q := ReglesTuning.devis(modele(), cfg(), it)
	var cp := capacites(zone)
	var niveau := carriere.niveau("preparation")
	var why: Array = q.why.duplicate()
	var lieu_ok: bool = cp.any if q.lieu == "both" else (cp.sport if q.lieu == "sport" else cp.style)
	if not lieu_ok:
		why.append("se pose chez un préparateur équipé d’un banc de puissance" if q.lieu == "sport" else "se pose dans un atelier de style équipé d’une cabine")
	if q.booth and not cp.booth:
		why.append("demande une cabine de peinture")
	var diy: bool = cp.diy and niveau >= int(q.niv)
	q.why = why
	q.ok = q.ok and lieu_ok and (cp.booth or not q.booth)
	q.lvl = niveau
	q.diy = diy
	q.part = ReglesTuning.rond(q.price * 0.75) if cp.owner else q.price
	q.labor = 0.0 if diy else ReglesTuning.rond(q.mo / 60.0 * cp.taux / 5.0) * 5.0
	q.total = q.part + q.labor
	q.time = maxi(15, int(ReglesTuning.rond(q.mo * maxf(0.55, 1.0 - 0.07 * (niveau - int(q.niv)))))) if diy else int(q.mo)
	return q


## Achète et pose un élément sur la voiture du joueur (js/58 install).
func poser(it: Dictionary, zone: String) -> Dictionary:
	var non := absente(zone)
	if non != "":
		return {"ok": false, "msg": non}
	var o := offre(it, zone)
	if not o.ok:
		return {"ok": false, "msg": "Impossible : %s." % o.why[0] if not o.why.is_empty() else "Impossible."}
	if not Partie.depenser(o.total):
		return {"ok": false, "msg": "Il vous faut %s." % Partie.euros(o.total)}
	var reprise := 0.0
	if it.k == "part":
		var ancienne := str(cfg().p.get(ReglesTuning.piece(it.id).slot, ""))
		if ancienne != "":
			reprise = ReglesTuning.rond(ReglesTuning.prix_piece(modele(), ancienne) * 0.2)
			Partie.gagner(reprise)
	jeu.atelier.avancer_minutes(o.time)
	if o.diy:
		jeu.atelier.ajouter_xp("preparation", int(o.niv) * 5 + 10)
	_changer(ReglesTuning.appliquer(cfg(), it))
	return {"ok": true, "msg": "%s posé.%s" % [o.nom, " Ancienne pièce reprise %s." % Partie.euros(reprise) if reprise > 0.0 else ""], "total": o.total, "reprise": reprise, "time": o.time}


## Dépose un emplacement ; les pièces qui en dépendaient partent avec (reprise de 20 % pour la pièce demandée).
func deposer(emplacement: String) -> Array:
	var id := str(cfg().p.get(emplacement, ""))
	var r := ReglesTuning.deposer(modele(), cfg(), emplacement)
	if id != "":
		Partie.gagner(ReglesTuning.rond(ReglesTuning.prix_piece(modele(), id) * 0.2), "Reprise : " + str(ReglesTuning.piece(id).nom))
		jeu.atelier.avancer_minutes(ReglesTuning.rond(float(ReglesTuning.piece(id).mo) * 0.4))
		for x: String in r.deposees.slice(1):
			Interface.notifier("%s déposé aussi : il en dépendait." % ReglesTuning.piece(x).nom, "attention")
	_changer(r.cfg)
	return r.deposees


## Combinés filetés : hauteur (−6 à +1 cm) et dureté (0 à 1).
func regler_chassis(h: float, durete: float) -> bool:
	if cfg().p.get("susp", "") != "sus2":
		return false
	var c := cfg().duplicate(true)
	c.h = clampf(ReglesTuning.rond(h), -6.0, 1.0)
	c.stiff = clampf(durete, 0.0, 1.0)
	_changer(c)
	return true


func regler_neon(teinte: int) -> void:
	if cfg().p.has("neon"):
		var c := cfg().duplicate(true)
		c.neon = teinte
		_changer(c)


## Installe un banc de puissance ou une cabine de peinture dans un garage à soi.
func equiper(zone: String, quoi: String) -> String:
	var e: Dictionary = Catalogues.tuning().equipements.get(quoi, {})
	if e.is_empty() or not carriere.possede(zone):
		return "Ce garage n’est pas à vous."
	if (etat.equip.get(zone, {}) as Dictionary).has(quoi):
		return "Déjà installé."
	if not Partie.depenser(float(e.prix)):
		return "Il faut %s." % Partie.euros(float(e.prix))
	if not etat.equip.has(zone):
		etat.equip[zone] = {}
	etat.equip[zone][quoi] = 1
	return ""


# ═══════════ Contrôle technique et police ═══════════

func jours_ct() -> int:
	return maxi(0, int(etat.ct.get(cle(), 0)) - Partie.jour)


## Valable 30 jours s'il n'y a aucune infraction (les points tolérés passent).
func controle_technique() -> Dictionary:
	var legal: Array = bilan().legal
	if not Partie.depenser(PRIX_CT):
		return {"ok": false, "legal": legal, "msg": "Contrôle technique : %s à prévoir." % Partie.euros(PRIX_CT)}
	jeu.atelier.avancer_minutes(40)
	var graves := _graves(legal)
	if not graves.is_empty():
		return {"ok": false, "legal": legal, "msg": "Contrôle technique refusé : %s." % graves[0].txt}
	etat.ct[cle()] = Partie.jour + JOURS_CT
	return {"ok": true, "legal": legal, "msg": "Contrôle technique passé : valable %d jours." % JOURS_CT}


static func _graves(legal: Array) -> Array:
	return legal.filter(func(x: Dictionary) -> bool: return not x.has("soft"))


## Lu par la police (Infractions.conformite).
func conformite(v: Voiture) -> Dictionary:
	if v != jeu.voiture:
		return {"inf": [], "ct_jours": 0}
	return {"inf": _graves(bilan().legal), "ct_jours": jours_ct()}


# ═══════════ Carnet et sauvegarde ═══════════

func remplir_carnet(p: Panneau) -> void:
	PanneauxTuning.fiche(self, p, p.onglet("Ma voiture"))


func ecrire() -> Dictionary:
	return etat.duplicate(true)


func lire(d: Dictionary) -> void:
	etat = etat_neuf()
	for k: String in ["ct", "equip"]:
		if d.get(k) is Dictionary:
			etat[k] = (d[k] as Dictionary).duplicate(true)
	if d.get("cars") is Dictionary:
		for k: String in d.cars:
			etat.cars[k] = ReglesTuning.nettoyer(d.cars[k])
	_applique = ""
	appliquer.call_deferred()
