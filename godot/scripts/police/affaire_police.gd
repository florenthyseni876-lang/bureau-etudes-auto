class_name AffairePolice
extends RefCounted
## Affaire en cours entre la police et le joueur (js/62 : lancerAffaire, gererAffaire, interpeller, choisir, appliquer).
##
## Le niveau de recherche, les renforts et les barrages sont dans PoursuitePolice.
## Phases : sommation (gyrophares : le joueur a 12 s pour s'arrêter) → arret (il s'est arrêté à moins de 18 m d'une voiture
## de police, elle se range derrière) → marche (le policier va à la portière) → dialogue (coopérer, contester, s'excuser,
## puis l'avis) → retour (le policier regagne sa voiture) → fin. S'il ne s'arrête pas : poursuite (niveau 2). Hors de vue
## assez longtemps et hors de la zone de recherche : la police est semée, l'avis arrive par courrier, majoré de 50 %.
## Arrêté hors des routes, là où aucune voiture n'arrive : elle abandonne au bout de 45 s, comme si elle était semée.
## La sanction est toujours une amende et des points : jamais de fourrière, d'immobilisation ni de réparation imposée.

const SOMMATION := 12.0
const NOMS := ["", "Sommation", "Refus d'obtempérer", "Poursuite", "Poursuite dangereuse", "Alerte générale"]

var police: Police
var unite: UnitePolice                  ## celle qui mène le contrôle
var infractions: Array[Dictionary] = []
var niveau := 1
var phase := "sommation"
var origine := ""
var motif := ""                         ## contrôle de conformité : ce qui est relevé
var sommation := SOMMATION
var engagees: Array[UnitePolice] = []
var poursuite: PoursuitePolice
var vu := true
var perdu := 0.0                        ## temps hors de vue (s)
var zone := {}                          ## zone de recherche : {p, r}
var derniere := {}                      ## dernier état vu du joueur : {p, ry, v}
var frais := false
var t := 0.0
var agent: AgentPolice
var panneau: Panneau
var resultat := {}                      ## avis donné au joueur

var _vu_une_fois := true
var _t_regard := 0.0
var _lent := 0.0
var _t_choc := -9.0
var _t_pieton := -9.0
var _au_contact := false
var _t_arret := 0.0
var _t_immobile := 0.0
var _t_marche := 0.0


func _init(p_police: Police, u: UnitePolice, inf: Dictionary, p_origine: String, o := {}) -> void:
	police = p_police
	poursuite = PoursuitePolice.new(self)
	unite = u
	origine = p_origine
	infractions = [inf]
	niveau = o.get("niveau", 1)
	phase = "poursuite" if niveau > 1 else "sommation"
	var j := police.joueur()
	derniere = {"p": j.p, "ry": j.ry, "v": j.v}
	engager(u)
	var r: Dictionary = o.get("recherche", {})
	if not r.is_empty():
		vu = false
		_vu_une_fois = false
		derniere = {"p": r.p, "ry": j.ry, "v": 0.0}
		zone = r.duplicate()
	elif Vector2(u.x, u.z).distance_to(j.p) > 150.0:
		# l'unité qui a constaté est loin : une patrouille arrive derrière le joueur et mène le contrôle
		var proche := police.envoyer(j.p, true)
		if proche:
			engager(proche)
			unite = proche
	if niveau > 1:
		ajouter({"type": "fuite"})
	police.dossier.scenes += 1
	if not r.is_empty():
		police.alerter("RECHERCHÉ", o.get("message", "La police vous recherche dans le secteur."))
	elif inf.type == "modifie":
		motif = " ; ".join(inf.motifs)
		police.alerter("CONTRÔLE", "%s : rangez-vous et arrêtez-vous." % motif)
		Interface.notifier("Police : contrôle de votre voiture (%s). Rangez-vous sur le bord de la route et arrêtez-vous." % motif, "alerte", "police")
	else:
		police.alerter("REPÉRÉ", "La police vous poursuit : arrêtez-vous !" if niveau > 1 else "Gyrophares derrière vous : rangez-vous et arrêtez-vous.")
		Interface.notifier("Police : gyrophares derrière vous ! Rangez-vous sur le bord de la route et arrêtez-vous.", "alerte", "police")


## Une infraction de chaque sorte au plus ; vrai si elle est nouvelle.
func ajouter(inf: Dictionary) -> bool:
	if infractions.any(func(i: Dictionary) -> bool: return i.type == inf.type):
		return false
	infractions.append(inf)
	return true


func engager(u: UnitePolice) -> void:
	if engagees.has(u):
		return
	u.etat = "poursuite"
	u.lumieres = true
	u.voie = null
	u.chemin = []
	u.role = "suiveur"
	ConduitePolice.preparer(u)
	engagees.append(u)


func etape(dt: float) -> void:
	t += dt
	engagees = engagees.filter(func(u: UnitePolice) -> bool: return is_instance_valid(u) and police.unites.has(u))
	var j := police.joueur()
	if engagees.is_empty() and phase != "dialogue":
		# plus aucune voiture (elles ont été retirées) : l'affaire suit son cours comme si la police l'avait perdu
		vu = false
	if phase == "sommation" or phase == "poursuite":
		_poursuivre(dt, j)
	else:
		_interpeller(dt, j)


# ═══════════ Sommation et poursuite ═══════════

func _poursuivre(dt: float, j: Dictionary) -> void:
	_regarder(dt, j)
	poursuite.etape(dt, j)
	var proche := _plus_proche(j.p)
	var d := Vector2(proche.x, proche.z).distance_to(j.p) if proche else INF
	if not j.au_volant and d < 40.0:
		_arreter(proche)                     # il est descendu de voiture : le contrôle commence
		return
	var vitesse := absf(j.v)
	_chocs(j)
	if phase == "sommation" and vu and not _rentre_chez_lui(dt, j):
		sommation -= dt
		if sommation <= 0.0:
			if vitesse > 1.2:
				_refus("Refus d'obtempérer (vous ne vous êtes pas arrêté) ! La police vous poursuit : arrêtez-vous.")
			else:
				sommation = 3.0
	if proche and vu:
		if vitesse < 1.2 and d < PORTEE_CONTROLE:
			_arreter(proche)
			return
		_lent = _lent + dt if vitesse < 2.5 and d < 9.0 else maxf(0.0, _lent - dt)
		if _lent > 2.5:
			Interface.notifier("Vous êtes bloqué par la police.", "attention")
			_arreter(proche)
			return
	if _inaccessible(dt, j, d):
		_echapper(true)
		return
	if not vu:
		var dehors: bool = zone.is_empty() or (j.p as Vector2).distance_to(zone.p) > zone.r
		if (perdu > delai_fuite() and dehors) or perdu > 75.0:
			_echapper()


const PATIENCE := 45.0                  ## s : arrêté hors des routes sans qu'aucune voiture ne vienne à moins de PORTEE_CONTROLE
const PORTEE_CONTROLE := 18.0           ## m
const RUE := 9.0                        ## m d'une voie : sur la route, rien ne change, le contrôle y arrive toujours
var _attente := 0.0                     ## depuis quand il attend là (s)
var _ici := Vector2.INF                 ## où il s'est arrêté

## Le joueur ne bouge plus, hors des routes, et personne n'arrive jusqu'à lui : vrai quand la police abandonne. (Règle voulue par le joueur : PARITE.md)
func _inaccessible(dt: float, j: Dictionary, d: float) -> bool:
	var p: Vector2 = j.p
	if absf(j.v) > 1.2 or d < PORTEE_CONTROLE or _ici.distance_to(p) > 3.0 or not police.routes.proche(p, NAN, RUE, true).is_empty():
		_attente = 0.0
		_ici = p
		return false
	_attente += dt
	return _attente >= PATIENCE


const PAS_CHEZ_SOI := 10.0              ## km/h : on manœuvre, on ne s'enfuit pas
const REPIT_CHEZ_SOI := 20.0            ## s en tout par affaire
var _repit := REPIT_CHEZ_SOI

## Le joueur rentre une voiture au pas dans un garage où il travaille ou qui est à lui : le compte à rebours du refus d'obtempérer attend.
## Une fois par affaire, 20 s en tout ; jamais pendant une poursuite. S'arrêter ou descendre lance le contrôle, comme partout.
func _rentre_chez_lui(dt: float, j: Dictionary) -> bool:
	if _repit <= 0.0 or not j.au_volant or absf(j.v) * 3.6 > PAS_CHEZ_SOI:
		return false
	for z: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[z]
		if is_instance_valid(g) and g.interieur.grow(4.5).has_point(j.p) and _chez_lui(z):
			_repit -= dt
			return true
	return false


## À deux, l'invité est chez l'hôte : ses garages à lui ne comptent pas, mais bien celui où une voiture déposée l'attend.
func _chez_lui(z: String) -> bool:
	var a := police.jeu.atelier
	if a.zone_travail() == z:
		return true
	if Partie.invite:
		return a.ordres_de(z).any(func(o: Dictionary) -> bool: return o.has("depot"))
	return a.garage_a_soi.is_valid() and bool(a.garage_a_soi.call(z))


## Temps à rester caché pour semer la police (s).
func delai_fuite() -> float:
	return 10.0 + 4.0 * niveau


## Regard des unités engagées, quatre fois par seconde ; hors de vue, la zone de recherche s'agrandit.
func _regarder(dt: float, j: Dictionary) -> void:
	_t_regard -= dt
	if _t_regard > 0.0:
		return
	_t_regard = 0.25
	var etait_vu := vu
	vu = false
	for u in engagees:
		u.voit_joueur = police.voit(u, j.p)
		vu = vu or u.voit_joueur
	for b in poursuite.barrages:
		vu = vu or b.voitures.any(func(u: UnitePolice) -> bool: return police.voit(u, j.p))
	# une patrouille libre qui croise le joueur rejoint la poursuite
	if niveau >= 2:
		var libre := police.temoin(j.p)
		if libre:
			engager(libre)
			vu = true
	if vu:
		derniere = {"p": j.p, "ry": j.ry, "v": j.v}
		perdu = 0.0
		zone = {}
		if not etait_vu and _vu_une_fois:
			police.alerter("REPÉRÉ", "La police vous a retrouvé !")
		_vu_une_fois = true
		return
	perdu += 0.25
	if _vu_une_fois or zone.is_empty():
		var glisse := minf(perdu, 4.0) * absf(derniere.v) * 0.6
		var cap := Vector2(sin(derniere.ry), cos(derniere.ry))
		zone = {"p": derniere.p + cap * glisse, "r": clampf(45.0 + 18.0 * niveau + 4.0 * perdu, 50.0, 280.0)}


## Voitures de police percutées, piétons renversés pendant la poursuite.
func _chocs(j: Dictionary) -> void:
	if j.au_volant and police.infractions.manoeuvre():      # même tolérance qu'en dehors d'une affaire
		for u in engagees:
			u.heurt = false
		_au_contact = police.infractions.pieton_touche()
		return
	for u in engagees:
		if u.heurt:
			u.heurt = false
			if u.force_heurt < Infractions.CHOC_PATROUILLE:
				ajouter({"type": "accrochage"})
				continue
			if ajouter({"type": "police"}) or t - _t_choc > 6.0:
				_t_choc = t
				_refus("Vous avez percuté une voiture de police.", "vous avez percuté une voiture de police")
	var touche: bool = j.au_volant and police.infractions.pieton_touche()
	if touche and not _au_contact and t - _t_pieton > 5.0:
		_t_pieton = t
		ajouter({"type": "pieton"})
		_refus("Un piéton a été renversé.", "un piéton a été renversé")
	_au_contact = touche


## Le joueur n'obéit pas : poursuite de niveau 2, ou un niveau de plus s'il est déjà poursuivi.
func _refus(texte: String, raison := "") -> void:
	phase = "poursuite"
	ajouter({"type": "fuite"})
	if niveau > 1:
		if raison != "":
			poursuite.monter(raison)
		return
	niveau = 2
	Interface.notifier(texte, "attention")
	police.alerter("★★", "Refus d'obtempérer (vous ne vous êtes pas arrêté) : renforts demandés")


func _plus_proche(p: Vector2) -> UnitePolice:
	var best: UnitePolice = null
	for u in engagees:
		if best == null or Vector2(u.x, u.z).distance_to(p) < Vector2(best.x, best.z).distance_to(p):
			best = u
	return best


# ═══════════ Contrôle ═══════════

func _arreter(u: UnitePolice) -> void:
	unite = u
	phase = "arret"
	_t_arret = 0.0
	_t_immobile = 0.0
	if niveau >= 3:
		frais = true


func _interpeller(dt: float, j: Dictionary) -> void:
	if phase == "dialogue":
		_suivre_dialogue()
	if not police.unites.has(unite):
		# la voiture n'est plus là (partie rechargée…) : le contrôle s'arrête sans suite
		police.finir_affaire()
		return
	var u := unite
	var p: Vector2 = j.p
	var avant := Vector2(sin(j.ry), cos(j.ry))
	var gauche := Vector2(avant.y, -avant.x)
	var ici := Vector2(u.x, u.z)
	var d := ici.distance_to(p)
	_t_arret += dt
	if (phase == "arret" or phase == "marche") and j.au_volant and absf(j.v) > 5.0 and d > 14.0:
		_ranger_agent()
		_refus("Vous êtes reparti pendant le contrôle.", "vous êtes reparti pendant le contrôle")
		return
	# elle se range 6,5 m derrière ; si elle l'a déjà dépassé, elle reste où elle est
	var devant := (ici - p).dot(avant) > -2.5
	var but := p - avant * 6.5
	if phase == "arret" and not devant:
		police.conduite.piloter(u, dt, but, 8.0, {"arret": true})
	else:
		_immobiliser(u, dt)
	_encercler(dt, j)
	match phase:
		"arret":
			var reste := 0.5 if devant else ici.distance_to(but)
			_t_immobile = _t_immobile + dt if absf(u.v) < 0.6 and d < 22.0 else 0.0
			if (reste < 3.5 and absf(u.v) < 1.2) or _t_immobile > 1.2 or (_t_arret > 14.0 and absf(u.v) < 1.0):
				phase = "marche"
				_t_marche = 0.0
				agent = AgentPolice.new()
				police.add_child(agent)
				agent.placer(ici + Vector2(cos(u.ry), -sin(u.ry)) * 1.4, u.ry, police.jeu.ville)
		"marche":
			_t_marche += dt
			var portiere: Vector2 = p + gauche * (j.W * 0.5 + 0.55 if j.au_volant else 1.1) + avant * 0.4
			if agent.marcher(portiere, 1.6, dt) or _t_marche > 14.0:
				agent.parler(p)
				phase = "dialogue"
				_ouvrir_dialogue()
		"retour":
			if agent == null or agent.marcher(ici, 1.8, dt, 1.4):
				police.finir_affaire()


func _immobiliser(u: UnitePolice, dt: float) -> void:
	police.conduite.piloter(u, dt, Vector2(u.x, u.z) + Vector2(sin(u.ry), cos(u.ry)), 0.0, {"ignore_joueur": true})


## Les autres voitures s'arrêtent autour, gyrophares allumés (js/62i : encercler).
func _encercler(dt: float, j: Dictionary) -> void:
	var k := 0
	for u in engagees:
		if u == unite:
			continue
		k += 1
		var ang: float = j.ry + PI + (0.7 if k % 2 else -0.7) * ceilf(k / 2.0)
		var but: Vector2 = j.p + Vector2(sin(ang), cos(ang)) * (9.0 + 3.0 * floorf((k - 1) / 2.0))
		var reste := but.distance_to(Vector2(u.x, u.z))
		if reste < 2.5 and absf(u.v) < 0.5:
			_immobiliser(u, dt)
		else:
			police.conduite.piloter(u, dt, but, 14.0 if reste > 40.0 else 8.0, {"arret": true, "ignore_joueur": true})


func _ranger_agent() -> void:
	if agent:
		agent.queue_free()
		agent = null


# ═══════════ Dialogue et sanction ═══════════

## {montant, points, lignes: [{montant, points, texte, inf}]}
func total() -> Dictionary:
	var montant := 0.0
	var points := 0
	var lignes: Array[Dictionary] = []
	var liste := infractions.duplicate()
	if police.dossier.points <= 0:
		liste.append({"type": "sanspermis"})
	for inf: Dictionary in liste:
		var b := BaremePolice.calculer(inf)
		b.inf = inf
		montant += b.montant
		points += b.points
		lignes.append(b)
	if frais:
		montant += BaremePolice.FRAIS_POURSUITE
	return {"montant": montant, "points": points, "lignes": lignes}


func _ouvrir_dialogue() -> void:
	panneau = PanneauxPolice.controle(self)
	Interface.ouvrir(panneau)


## Le panneau a été fermé : le contrôle doit aller à son terme (il se rouvre) ; l'avis pris, le policier repart.
func _suivre_dialogue() -> void:
	if panneau and is_instance_valid(panneau) and not panneau.is_queued_for_deletion():
		return
	if resultat.is_empty():
		_ouvrir_dialogue()
	else:
		phase = "retour"


## Réponse du joueur : « cooperer », « contester » ou « excuser ».
func repondre(choix: String) -> void:
	if phase != "dialogue" or not resultat.is_empty():
		return
	var tot := total()
	var montant: float = tot.montant
	var points: int = tot.points
	var phrase := "« Très bien. Voici votre avis de contravention. »"
	if choix == "contester":
		var leger: bool = tot.lignes.all(func(l: Dictionary) -> bool: return l.inf.type == "vitesse" and l.inf.exces < 15.0)
		var chance := 0.0 if niveau > 1 else (0.4 if leger else 0.15)
		if police.hasard() < chance:
			montant = 0.0
			points = 0
			phrase = "« Hmm. Vérification faite, je vous accorde le bénéfice du doute. Circulez, mais soyez prudent. »"
		else:
			montant = roundf(montant * 1.3)
			phrase = "« Les faits sont clairs. Contester ne change rien : l'amende est majorée de 30 %. »"
	elif choix == "excuser":
		if niveau > 1:
			phrase = "« Trop tard pour les excuses : vous avez fui. »"
		else:
			var petit := montant <= 150.0
			montant = roundf(montant * (0.8 if petit else 0.9))
			if petit and points > 1:
				points -= 1
			phrase = "« Bon, je note votre bonne foi. Je réduis l'amende, mais restez attentif. »"
	var motifs: Array = tot.lignes.map(func(l: Dictionary) -> String: return l.texte)
	if frais and montant > 0.0:
		motifs.append("Frais de procédure (poursuite) : " + Partie.euros(BaremePolice.FRAIS_POURSUITE))
	resultat = police.dossier.sanctionner(motifs, montant, points, police.lieu(police.joueur().p), "payée" if montant > 0.0 else "classée")
	if montant > 0.0:
		Partie.prelever(montant, "Amende : " + str(motifs[0]))
	Partie.emettre("police:avis", resultat.merged({"coopere": choix == "cooperer" and niveau == 1}))
	panneau.fermer()
	panneau = PanneauxPolice.avis(resultat, phrase, _conseils(), police.dossier.points, PanneauxPolice.chez_ami(police.jeu) if montant > 0.0 else "")
	Interface.ouvrir(panneau)


func _conseils() -> Array:
	for i in infractions:
		if i.type == "modifie":
			return i.get("conseils", [])
	return []


## La police a perdu le joueur (ou ne peut pas l'atteindre) : la plaque a été relevée, avis par courrier majoré de 50 %.
func _echapper(abandon := false) -> void:
	# une voiture non conforme n'est sanctionnée que si la police arrête le joueur (demande du joueur) : rien par courrier
	infractions = infractions.filter(func(i: Dictionary) -> bool: return i.type != "modifie")
	if infractions.is_empty():
		Interface.notifier("Aucune voiture de police n'arrive jusqu'à vous : elle abandonne." if abandon else "La police vous a perdu de vue.", "info")
		police.finir_affaire()
		return
	var tot := total()
	police.dossier.dettes.append({"montant": roundf(tot.montant * 1.5), "points": tot.points, "jour": Partie.jour,
		"motifs": tot.lignes.map(func(l: Dictionary) -> String: return l.texte)})
	var ami := PanneauxPolice.phrase_ami(police.jeu)
	Interface.notifier("%s%s" % ["Aucune voiture de police n'arrive jusqu'à vous : elle abandonne, mais votre plaque a été relevée" if abandon else "Vous avez semé la police… mais votre plaque a été relevée",
		" : l'amende arrivera par courrier, 50 % plus chère." if ami == "" else ". " + ami], "attention")
	police.alerter("ABANDON" if abandon else "SEMÉE", "Plaque relevée" + (" : l'amende arrivera par courrier" if ami == "" else ""))
	police.finir_affaire()


## Rend les voitures à la circulation et range le policier (appelé par Police.finir_affaire).
func clore() -> void:
	_ranger_agent()
	poursuite.retirer_barrages(true)
	poursuite = null                    # l'affaire et sa poursuite se tiennent l'une l'autre : on rompt le cycle
	for u in engagees:
		if police.unites.has(u):
			police.conduite.liberer(u)
	engagees.clear()


## Une ligne pour l'écran : ce que fait la police, ce que le joueur doit faire.
func texte_etat() -> String:
	if _attente > 8.0 and (phase == "sommation" or phase == "poursuite"):
		return "la police cherche un passage jusqu'à vous"
	if phase == "sommation" and vu:
		return "%srangez-vous et arrêtez-vous (%d s)" % ["contrôle (%s) : " % motif if motif != "" else "", maxi(0, ceili(sommation))]
	if phase == "sommation" or phase == "poursuite":
		var n := engagees.size() + poursuite.barrages.size() * 2
		if vu:
			return "%s · %d voiture%s" % [NOMS[niveau], n, "s" if n > 1 else ""]
		if not zone.is_empty() and (police.joueur().p as Vector2).distance_to(zone.p) < zone.r:
			return "hors de vue : quittez la zone de recherche"
		return "hors de vue : restez caché (%d s)" % maxi(0, ceili(delai_fuite() - perdu))
	return "contrôle : " + motif if motif != "" else "contrôle de police"
