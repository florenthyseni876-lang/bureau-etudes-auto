class_name Tuning
extends Node
## Personnalisation des voitures du joueur (portage de js/58, MWTUNE §4) : ce qui est posé sur chaque voiture, ce que
## chaque atelier sait faire, achats, dépose, réglages, contrôle technique, conformité lue par la police.
##
## ═══ API (`Tuning.de(jeu)`) ═══
##   cfg() → configuration de la voiture du joueur (format ReglesTuning) · bilan() · cle() · modele()
##   capacites(zone) → {any, sport, style, booth, bench, owner, diy, taux} · offre(it, zone) → devis complet
##   poser(it, zone) → {ok, msg} · deposer(emplacement) → [ids déposés] · regler_chassis(h, dureté) · regler_neon(couleur)
##   embaucher(zone) → raison du refus ou "" · clients (ClientsTuning : commandes des clients, js/58 §8)
##   usure() · fiabilite() · panne() · declarer_panne(id) · reparer(zone) · reviser(zone) → raison ou "" (moteur préparé)
##   equiper(zone, "banc" | "cabine") → raison du refus ou "" · controle_technique() → {ok, legal} · conformite(voiture)
## Événement : tuning:change {cle}. Sauvegarde : section « tuning ».

const TAUX := {"tune1": 110.0, "tune2": 98.0}
const EMPLOIS := {"prepa": "tune1", "style": "tune2"}   ## emploi → atelier (js/58 workZone)
const PRIX_CT := 78.0
const JOURS_CT := 30
## Pannes propres aux voitures préparées (js/58 PANNES) : {poids, nom, coût relatif, ce que l'on ressent}.
const PANNES := {
	"turbo": {"w": 3, "nom": "Turbo fatigué", "cost": 1.6, "txt": "La voiture n’a plus de puissance, siffle fort et fume bleu-gris."},
	"patine": {"w": 3, "nom": "Embrayage qui patine", "cost": 1.2, "txt": "Ça patine en côte et ça sent le brûlé."},
	"surchauffe_t": {"w": 2, "nom": "Surchauffe moteur", "cost": 0.9, "txt": "Le moteur chauffe vite : la durite du haut est brûlante et celle du bas reste froide."},
	"bimasse": {"w": 2, "nom": "Volant moteur fatigué", "cost": 1.1, "txt": "Des claquements et des vibrations au ralenti, et une secousse à chaque arrêt du moteur."},
	"culasse": {"w": 1, "nom": "Joint de culasse", "cost": 2.2, "txt": "Fumée blanche épaisse, le niveau de liquide baisse sans fuite visible et le moteur chauffe."},
	"cata": {"w": 1, "nom": "Catalyseur détruit", "cost": 0.8, "txt": "Elle s’essouffle en côte, ça sent l’œuf pourri et ça cliquette sous le plancher."}}
const FATIGUE := {"eng": 0.42, "vm": 0.0, "grip": 1.0}   ## voiture préparée en panne : 42 % du moteur, elle roule toujours
const PORTEE := 45.0        ## la voiture doit être devant l'atelier (m, au-delà de ses murs)

var jeu: Jeu
var carriere: Carriere
var etat := etat_neuf()
var clients: ClientsTuning
var hasard := true          ## faux : pas de panne au hasard (tests)
var _derniere := Vector3.INF
var _minute := -1
var _averti := false
var _applique := ""         ## configuration dessinée sur la voiture du joueur (modèle + JSON)


static func etat_neuf() -> Dictionary:
	return {"v": 1, "cars": {}, "ct": {}, "equip": {}, "wear": {}, "panne": {}, "stats": {"done": 0, "earn": 0.0, "stars": 0, "km": 0.0}}


static func de(p_jeu: Jeu) -> Tuning:
	return p_jeu.get_node_or_null("Tuning") as Tuning


func _ready() -> void:
	add_to_group("onglets_carnet")
	clients = ClientsTuning.new()
	clients.name = "Clients"
	clients.t = self
	clients.jeu = jeu
	add_child(clients)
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
	ReglesTuning.prevoir(modele(), c)      # le carnet, l'usure en route et l'atelier s'en serviront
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


## Commande une pièce pour la réserve de l'atelier (js/58 « Commander ») : livrée le lendemain, posée ensuite sans la repayer.
func commander(id: String, zone: String) -> String:
	if not capacites(zone).diy or clients.payeur(zone) == "":
		return "Commandez là où vous travaillez, ou dans votre garage."
	var r := clients._commander(zone, {Catalogues.TUNE + id: 1}, "next")
	return "%s commandé : livraison %s." % [ReglesTuning.piece(id).nom, StockAtelier.texte_echeance(int(r.ord.due), jeu.atelier.t_abs())] if r.ok else str(r.why)


## Se faire engager par le préparateur ou le carrossier (js/58 hire) : niveaux et réputation. Un garage à soi reste à soi.
func embaucher(zone: String) -> String:
	var id: Variant = EMPLOIS.find_key(zone)
	if id == null:
		return "Personne n’embauche ici."
	if not ReglesCarriere.tout_ok(ReglesCarriere.emploi(id).get("req", {}), carriere.profil()):
		return "Remplissez d’abord les conditions."
	carriere.embaucher(id)
	return ""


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
	q.stock = it.k == "part" and cp.diy and jeu.atelier.stock.qte(zone, Catalogues.TUNE + str(it.id)) > 0
	q.total = (0.0 if q.stock else q.part) + q.labor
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
	if o.stock:
		jeu.atelier.stock.prendre(zone, Catalogues.TUNE + str(it.id))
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
	clients.oublier_postes()
	clients.postes(zone)       # le banc ou la cabine se met en place
	return ""


# ═══════════ Moteur préparé : usure, pannes, révision (js/58 kmTick, breakdown, repair, service) ═══════════

func usure() -> float:
	return float(etat.wear.get(cle(), 0.0))


func fiabilite() -> float:
	return clampf(float(bilan().rel) - usure() * 0.6, 0.0, 100.0)


func panne() -> Dictionary:
	return etat.panne.get(cle(), {})


func _process(_delta: float) -> void:
	var v := jeu.voiture
	if Partie.invite or jeu.mode != "volant" or jeu.voiture_conduite != v or not carriere.essai.is_empty():
		_derniere = Vector3.INF
		return
	var p := v.global_position
	var d := p.distance_to(_derniere) if _derniere != Vector3.INF else 0.0
	_derniere = p
	if d > 0.001 and d < 5.0 and v.vitesse_kmh() > 1.0:
		rouler(d / 1000.0)
	var m := int(jeu.atelier.t_abs())
	if m != _minute:
		_minute = m
		if hasard and v.vitesse_kmh() > 10.0:
			_risque()


## Use le moteur préparé, d'autant plus vite que ses pièces sont poussées ; une voiture d'origine ne s'use pas ici.
func rouler(km: float) -> void:
	etat.stats.km = float(etat.stats.km) + km
	if (cfg().p as Dictionary).is_empty():
		return
	etat.wear[cle()] = minf(100.0, usure() + km * (0.4 + maxf(0.0, float(bilan().rel0)) * 0.11))


## Une chance de panne par minute au volant quand la fiabilité baisse, annoncée d'abord par un avertissement.
func _risque() -> void:
	var r := fiabilite()
	if (cfg().p as Dictionary).is_empty() or not panne().is_empty() or r >= 85.0:
		_averti = false if r >= 85.0 else _averti
		return
	if not _averti:
		_averti = true
		Interface.notifier("Votre moteur préparé fatigue (fiabilité %d %%) : une révision chez un préparateur évitera la panne." % roundi(r), "attention")
	elif randf() < risque():
		declarer_panne()


## Probabilité d'une panne par minute de route (js/58 onMinute).
func risque() -> float:
	return maxf(0.0, (85.0 - fiabilite()) / 85.0 * 0.0045)


func _pannes_possibles() -> Array:
	var c := cfg()
	var st := bilan()
	var si := {"turbo": c.p.has("boost"), "patine": st.over > 0 or c.p.has("ecu"), "surchauffe_t": c.p.has("ecu"), "bimasse": c.p.get("fly", "") == "fly",
		"culasse": st.rel < 40, "cata": c.p.get("exh", "") in ["exh2", "exh3"]}
	return PANNES.keys().filter(func(k: String) -> bool: return si[k])


## La voiture perd de la puissance mais roule toujours : rien n'est imposé au joueur.
func declarer_panne(id := "") -> Dictionary:
	var l := _pannes_possibles() if id == "" else [id]
	if l.is_empty() or not panne().is_empty():
		return panne()
	var total := 0.0
	for k: String in l:
		total += float(PANNES[k].w)
	var r := randf() * total
	var choix: String = l[0]
	for k: String in l:
		r -= float(PANNES[k].w)
		if r <= 0.0:
			choix = k
			break
	var p: Dictionary = PANNES[choix]
	etat.panne[cle()] = {"id": choix, "cost": ReglesTuning.rond((300.0 + float(bilan().ch) * 1.4) * float(p.cost) / 10.0) * 10.0, "j": Partie.jour}
	Interface.notifier("%s. %s Elle roule encore, avec moins de puissance ; réparation estimée %s." % [p.nom, p.txt, Partie.euros(panne().cost)], "alerte")
	Partie.emettre("tuning:panne", {"cle": cle(), "id": choix})
	return panne()


func prix_reparation(zone: String) -> float:
	return ReglesTuning.rond(float(panne().get("cost", 0.0)) * (0.7 if capacites(zone).owner else 1.0))


func prix_revision(zone: String) -> float:
	return ReglesTuning.rond((60.0 + usure() * 4.0) * (0.7 if capacites(zone).owner else 1.0))


func reparer(zone: String) -> String:
	var non := absente(zone)
	if non != "" or panne().is_empty():
		return non if non != "" else "Rien à réparer."
	if not Partie.depenser(prix_reparation(zone)):
		return "Réparation : il vous faut %s." % Partie.euros(prix_reparation(zone))
	jeu.atelier.avancer_minutes(120)
	etat.panne.erase(cle())
	etat.wear[cle()] = usure() * 0.4
	return ""


func reviser(zone: String) -> String:
	var non := absente(zone)
	if non != "":
		return non
	if not Partie.depenser(prix_revision(zone)):
		return "Révision : il vous faut %s." % Partie.euros(prix_revision(zone))
	jeu.atelier.avancer_minutes(90)
	etat.wear.erase(cle())
	_averti = false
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
	return etat.duplicate(true).merged({"clients": clients.ecrire()})


func lire(d: Dictionary) -> void:
	etat = etat_neuf()
	for z: String in jeu.atelier.garages:
		EquipementsTuning.retirer(z)
	clients.oublier_postes()
	for k: String in ["ct", "equip", "wear", "panne"]:
		if d.get(k) is Dictionary:
			etat[k] = (d[k] as Dictionary).duplicate(true)
	if d.get("cars") is Dictionary:
		for k: String in d.cars:
			etat.cars[k] = ReglesTuning.nettoyer(d.cars[k])
	_applique = ""
	appliquer.call_deferred()
	if d.get("stats") is Dictionary:
		(etat.stats as Dictionary).merge(d.stats, true)
	for k: String in (etat.panne as Dictionary).keys():
		if not etat.panne[k] is Dictionary or not PANNES.has(etat.panne[k].get("id", "")):
			etat.panne.erase(k)
	for z: String in etat.equip:
		clients.postes(z)
	clients.lire(d.get("clients", {}))
