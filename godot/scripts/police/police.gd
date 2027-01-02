class_name Police
extends Node3D
## Police de la ville (lot 12 ; portage de js/62i). Étape a : présence et patrouilles, regard (voit, temoin).
## Étape e : radars fixes et contrôles radar, courrier, onglet « Amendes » du carnet, limitation au compteur.
## Étape d : niveaux, renforts, rôles, barrages (PoursuitePolice), rétroviseur, police sur la carte.
## Étape c : contrôle (AffairePolice), conduite physique (ConduitePolice), gyrophares, sirène, affichage.
## Étape b : infractions (Infractions), limitations et panneaux (Limitations), dossier du conducteur (DossierPolice).
##
## Présence (mêmes règles que la version web, réglées sur les demandes du joueur : peu de police) : une patrouille voulue
## autour du joueur (deux en qualité Haute ou Ultra), moins la nuit ou si les images ralentissent, multipliée par la
## présence de l'endroit (0,6 en ville) ; la partie fractionnaire est tirée au sort toutes les 45 s.
## Les patrouilles roulent sur RoutesPolice, freinent derrière les voitures, les piétons et le joueur, et s'arrêtent aux
## feux (la version web les ignore). Elles sont des obstacles pour la circulation (Circulation.supplement).
##
## API (tests) : etape(dt) ; unites ; nouvelle(p, ry, etat) ; retirer(u) ; voit(u, p) ; temoin(p) ; voulues() ; commissariat ;
## presence(p) ; envoyer(p, derriere) ; dossier ; infractions ; nouveau_tirage() ; reinitialiser() ; vue_degagee(a, b) ; regler_graine(n).

const PORTEE_JOUR := 95.0
const PORTEE_NUIT := 66.0             ## web : 75 ; réduite car nos patrouilles s'arrêtent aux feux et restent plus longtemps en vue
const EN_TROP := 310.0                ## distance où s'en va une patrouille en trop (380 sinon)
const REPIT := 60.0                      ## s sans nouvelle affaire après la précédente
const PRESENCE := {"centre": 0.6, "route": 0.4, "port": 0.4, "banlieue": 0.4, "campagne": 0.1, "montagne": 0.1}

var jeu: Jeu
var circulation: Circulation
var routes := RoutesPolice.new()
var dossier := DossierPolice.new()
var infractions := Infractions.new()
var conduite := ConduitePolice.new()
var affaire: AffairePolice              ## contrôle ou poursuite en cours, ou null
var effets := EffetsPolice.new()
var sirenes := SirenePolice.new()
var preparation := PreparationPolice.new()
var hud: HudPolice
var retro: RetroPolice
var radars := RadarsPolice.new()
var commissariat := Commissariat.new()
var unites: Array[UnitePolice] = []
var auto := true                        ## faux : la police n'avance que par etape() (tests)
var active := true                      ## faux : aucune patrouille (tests des autres domaines)
var verbalise := true                   ## la police relève les infractions
var joueur_fixe := Vector2.INF          ## tests : position imposée du joueur
var nuit_imposee := -1                  ## tests : 0 jour, 1 nuit
var niveau_impose := -1                 ## tests : qualité graphique

var _chrono_radar := 90.0               ## avant le prochain tirage d'un contrôle radar (s)
var _t_limite := 0.0
var _regions_branchees := false
var _fin_affaire := -1e9                ## instant de la fin de la dernière affaire (Infractions.temps)
var _rng := RandomNumberGenerator.new()
var _id := 0
var _moyenne_dt := 1.0 / 60.0
var _chrono := 0.0
var _tirage := {"t": 0.0, "f": 0.0, "lieu": -1.0}
var _joueur := Vector2.ZERO


func _ready() -> void:
	name = "Police"
	_rng.randomize()
	infractions.police = self
	infractions.constatee = lancer_affaire
	infractions.occupee = func() -> bool: return affaire != null or infractions.temps - _fin_affaire < REPIT
	conduite.police = self
	add_child(effets)
	add_child(sirenes)
	add_child(preparation)
	for id: String in UnitePolice.MODELES:      # caisses simples : au chargement, pas à la première patrouille
		UnitePolice.maillages(id)
	hud = HudPolice.new()
	jeu.hud.add_child(hud)
	jeu.hud.move_child(hud, 0)
	retro = RetroPolice.new()
	jeu.hud.add_child(retro)
	add_to_group("dessins_carte")
	add_to_group("onglets_carnet")
	radars.police = self
	add_child(radars)
	commissariat.police = self
	add_child(commissariat)
	_brancher_regions.call_deferred()       # au chargement, pas pendant la conduite
	Partie.nouveau_jour.connect(_courrier)
	Sauvegarde.apres_chargement.connect(reinitialiser)      # partie rechargée : ni affaire ni voitures de l'ancienne
	add_child(Limitations.new())
	Partie.evenement.connect(_evenement)


func _evenement(nom: String, donnees: Dictionary) -> void:
	if nom == "circulation:choc" and active:
		infractions.choc_ville(donnees)
	elif nom == "immobilier:nuit":
		_nuit()


## Une nuit de sommeil ferme une affaire à une étoile : on n'est pas cueilli au travail le lendemain pour l'accrochage de la veille.
func _nuit() -> void:
	infractions.oublier_appel()
	if affaire and affaire.niveau == 1 and affaire.phase in ["sommation", "poursuite", "arret", "marche"]:
		finir_affaire()
		Interface.notifier("La nuit a passé : la police ne vous cherche plus.", "info")


func _physics_process(delta: float) -> void:
	if auto and active and not get_tree().paused:
		_moyenne_dt = lerpf(_moyenne_dt, 1.0 / maxf(1.0, Engine.get_frames_per_second()), 0.02)
		etape(minf(delta, 0.05))


func regler_graine(n: int) -> void:
	_rng.seed = n


func alea() -> RandomNumberGenerator:
	return _rng


func hasard() -> float:
	return _rng.randf()


## Les routes des régions s'ajoutent au graphe une fois tous les modules branchés.
func _brancher_regions() -> void:
	if not _regions_branchees and Regions.instance:
		_regions_branchees = true
		routes.ajouter_voies(VoiesRegions.liste())


func etape(dt: float) -> void:
	_brancher_regions()
	conduite.calculs = 1
	_lire_joueur()
	_chrono -= dt
	if _chrono <= 0.0:
		_chrono = 1.5
		_tirage.t -= 1.5
		commissariat.garer(_joueur)
		_population()
		_chrono_radar -= 1.5
		if _chrono_radar <= 0.0 and affaire == null:
			# contrôle radar : rare (15 % toutes les cinq minutes), jamais en campagne ni en montagne
			_chrono_radar = 300.0
			if hasard() < 0.15 and presence(_joueur) >= 0.4:
				poser_controle_radar()
	for u: UnitePolice in unites.duplicate():
		if u.etat == "patrouille" and u.voie:
			_patrouiller(u, dt)
		elif u.etat == "repart":
			conduite.repartir(u, dt)
	if affaire:
		affaire.etape(dt)
	for u in unites:
		u.poser()
	circulation.supplement = unites.map(func(u: UnitePolice) -> Dictionary: return u.obstacle)
	if verbalise:
		infractions.etape(dt)
		radars.etape(dt, joueur())


func _lire_joueur() -> void:
	if joueur_fixe != Vector2.INF:
		_joueur = joueur_fixe
	else:
		_joueur = joueur().p


func est_nuit() -> bool:
	if nuit_imposee >= 0:
		return nuit_imposee == 1
	var h := fmod(Partie.minute / 60.0, 24.0)
	return h < 6.3 or h >= 19.7


# ═══════════ Présence ═══════════

func presence(p: Vector2) -> float:
	if maxf(absf(p.x), absf(p.y)) <= RoutesPolice.SORTIE:
		return PRESENCE.centre
	return PRESENCE.get(Regions.instance.region_en(p.x, p.y).id if Regions.instance else "route", 0.4)


func nouveau_tirage() -> void:
	_tirage.t = 0.0


## Nombre de patrouilles voulu autour du joueur en ce moment.
func voulues() -> int:
	var n := 2.0 if _niveau() >= 2 else 1.0
	if _moyenne_dt > 1.0 / 28.0:
		n *= 0.7
	if est_nuit():
		n *= 0.6
	var lieu := presence(_joueur)
	var cible := n * lieu
	if _tirage.t <= 0.0 or _tirage.lieu != lieu:
		_tirage = {"t": 45.0, "f": _rng.randf(), "lieu": lieu}
	return floori(cible) + (1 if _tirage.f < fmod(cible, 1.0) else 0)


func _niveau() -> int:
	return niveau_impose if niveau_impose >= 0 else Reglages.qualite


func _max_unites() -> int:
	var n: int = [6, 7, 9, 9][clampi(_niveau(), 0, 3)]
	return n - 2 if _moyenne_dt > 1.0 / 24.0 else n


func _population() -> void:
	var libres := unites.filter(func(u: UnitePolice) -> bool: return u.etat == "patrouille" or u.etat == "repart")
	var n := voulues()
	if libres.size() < n and unites.size() < _max_unites():
		_lancer_patrouille()
	for u: UnitePolice in unites.duplicate():
		var d := Vector2(u.x, u.z).distance_to(_joueur)
		if not u.deja_vu and voit(u, _joueur):
			u.deja_vu = true
			if u.etat == "patrouille" and u.voie:
				u.suivante = _choisir(u.voie, u)
		var libre := u.etat == "patrouille" or u.etat == "radar" or u.etat == "repart"
		# en trop (le tirage en veut moins) : elle quitte le quartier plus tôt, sans être remplacée
		if libre and (d > 520.0 or (d > (EN_TROP if libres.size() > n else 380.0) and not dans_le_champ(u.x, u.z))):
			retirer(u)
		elif u.etat == "patrouille" and u.voie == null:
			retirer(u)


func dans_le_champ(x: float, z: float) -> bool:
	return jeu != null and jeu.camera != null and jeu.camera.is_inside_tree() and jeu.camera.is_position_in_frustum(Vector3(x, 1.0, z))


## Emplacement libre et hors de vue sur une voie, entre rmin et rmax du joueur ; {} s'il n'y en a pas.
func _emplacement(rmin: float, rmax: float, autour := Vector2.INF, condition := Callable()) -> Dictionary:
	var centre := _joueur if autour == Vector2.INF else autour
	for q: Dictionary in routes.points(centre, rmin, rmax, 10, _rng, func(v: RoutesPolice.Voie) -> bool: return v.cls != "chemin"):
		var p: Vector2 = q.p
		if condition.is_valid() and not condition.call(p):
			continue
		if unites.any(func(u: UnitePolice) -> bool: return Vector2(u.x, u.z).distance_to(p) < 25.0):
			continue
		if circulation.voitures.any(func(c: Dictionary) -> bool: return c.on and Vector2(c.x, c.z).distance_to(p) < 12.0):
			continue
		if not (dans_le_champ(p.x, p.y) and p.distance_to(_joueur) < 170.0):
			return q
	return {}


func _lancer_patrouille() -> void:
	# en ville, assez près pour qu'on la croise ; ailleurs plus loin (elle passe, elle ne tourne pas autour du joueur)
	var en_ville := presence(_joueur) >= 0.6
	var e := _emplacement(110.0 if en_ville else 150.0, 260.0 if en_ville else 320.0)
	if e.is_empty():
		return
	var t: Vector2 = e.t
	_sur_la_voie(e).v = RoutesPolice.vitesse(e.voie) * 0.7


## Nouvelle patrouille posée sur la voie de e = {voie, s, p, t}.
func _sur_la_voie(e: Dictionary) -> UnitePolice:
	var t: Vector2 = e.t
	var u := nouvelle(e.p, atan2(t.x, t.y), "patrouille")
	u.voie = e.voie
	u.s = e.s
	u.suivante = _choisir(u.voie)
	return u


## Fait venir une voiture vers p (js/62i : envoyer) : derrière le joueur, sur sa voie, si `derriere` ; sinon par la route,
## hors du champ de vision. S'il y a trop de voitures, une patrouille lointaine et hors de vue est reprise. null si
## aucune place ne convient. `renfort` : droit à trois voitures de plus.
func envoyer(p: Vector2, derriere: bool, renfort := false) -> UnitePolice:
	_lire_joueur()
	if not derriere:
		var garee := commissariat.disponible(p)
		if garee:
			return garee
	if unites.size() >= _max_unites() + (3 if renfort else 0):
		var loin: UnitePolice = null
		for u in unites:
			if u.etat in ["patrouille", "radar", "repart"] and not dans_le_champ(u.x, u.z):
				if loin == null or Vector2(u.x, u.z).distance_to(_joueur) > Vector2(loin.x, loin.z).distance_to(_joueur):
					loin = u
		if loin == null:
			return null
		retirer(loin)
	var e := {}
	if derriere:
		var ry := _cap_joueur()
		var avant := Vector2(sin(ry), cos(ry))
		var q := routes.proche(_joueur, ry, 18.0, true)
		if not q.is_empty():
			for d: float in [-90.0, -120.0, -70.0, -150.0]:
				var c := routes.avancer(q.voie, q.s, d)
				var cp: Vector2 = c.p
				if (cp - _joueur).dot(avant) < -30.0 and (c.t as Vector2).dot(avant) > 0.3 and place_libre(cp):
					e = c
					break
		if e.is_empty():
			# pas de place sur la voie du joueur (bout de rue) : une autre voie, mais derrière lui
			e = _emplacement(60.0, 180.0, p, func(c: Vector2) -> bool: return (c - _joueur).dot(avant) < -30.0)
	if e.is_empty():
		e = _emplacement(110.0, 240.0, p)
	if e.is_empty():
		e = _emplacement(150.0, 300.0, p)
	if e.is_empty():
		return null
	var u := _sur_la_voie(e)
	u.v = minf(18.0, RoutesPolice.vitesse(u.voie))
	return u


## Ni voiture de police à moins de `police_a` mètres, ni voiture de la ville à moins de 8.
func place_libre(p: Vector2, police_a := 15.0) -> bool:
	return not unites.any(func(u: UnitePolice) -> bool: return u.etat != "barrage" and Vector2(u.x, u.z).distance_to(p) < police_a) \
		and not circulation.voitures.any(func(c: Dictionary) -> bool: return c.on and Vector2(c.x, c.z).distance_to(p) < 8.0)


func place_pour(n: int, marge: int) -> bool:
	return unites.size() + n <= _max_unites() + marge


func _cap_joueur() -> float:
	return jeu.voiture_conduite.physique.ry if jeu.mode == "volant" and jeu.voiture_conduite else jeu.pieton.rotation.y


func nouvelle(p: Vector2, ry: float, etat: String) -> UnitePolice:
	var u := UnitePolice.new()
	_id += 1
	u.id = _id
	u.name = "VoiturePolice%d" % _id
	u.police = self
	u.etat = etat
	var rang := _rng.randi() % UnitePolice.MODELES.size()
	u.mecanique = UnitePolice.MECANIQUES[rang]
	u.numero = "PL-%03d-%s" % [100 + (_id * 137) % 900, ["RB", "KD", "VS", "TN"][rang]]
	u.preparer(UnitePolice.POSTES.get(etat, UnitePolice.MODELES[rang]), circulation.materiau_voitures())
	u.x = p.x
	u.z = p.y
	u.ry = ry
	add_child(u)
	u.poser()
	unites.append(u)
	return u


func retirer(u: UnitePolice) -> void:
	unites.erase(u)
	u.queue_free()


## État du joueur : {p, ry, v (m/s, vers l'avant), au_volant, W}.
func joueur() -> Dictionary:
	if jeu.mode == "volant" and jeu.voiture_conduite:
		var ph := jeu.voiture_conduite.physique
		return {"p": Vector2(ph.x, ph.z), "ry": ph.ry, "v": ph.u, "au_volant": true, "W": ph.W}
	var q := jeu.pieton.global_position
	return {"p": Vector2(q.x, q.z), "ry": jeu.pieton.rotation.y, "v": 0.0, "au_volant": false, "W": 0.6}


# ═══════════ Affaire ═══════════

func lancer_affaire(u: UnitePolice, inf: Dictionary, origine: String, options := {}) -> void:
	if affaire:
		affaire.ajouter(inf)
		return
	affaire = AffairePolice.new(self, u, inf, origine, options)


func finir_affaire() -> void:
	if affaire == null:
		return
	affaire.clore()
	affaire = null
	_fin_affaire = infractions.temps


func alerter(titre: String, texte: String) -> void:
	hud.alerter(titre, texte)


## Voiture arrêtée sur le bas-côté, à droite de la voie (js/62i : poserControleRadar) ; null si rien ne convient.
func poser_controle_radar() -> UnitePolice:
	if unites.size() >= _max_unites() or unites.any(func(u: UnitePolice) -> bool: return u.etat == "radar"):
		return null
	var e := _emplacement(140.0, 260.0)
	if e.is_empty() or (e.voie as RoutesPolice.Voie).longueur < 60.0:
		return null
	var t: Vector2 = e.t
	var p: Vector2 = e.p + Vector2(-t.y, t.x) * 2.5
	for v in jeu.voitures:
		if Vector2(v.global_position.x, v.global_position.z).distance_to(p) < 6.0:
			return null
	return nouvelle(p, atan2(t.x, t.y), "radar")


## Un radar fixe a flashé (js/62 : flashRadar) : avis par courrier ; 30 km/h de trop et une patrouille recherche le joueur.
func flasher(inf: Dictionary) -> void:
	hud.flasher()
	if affaire:
		affaire.ajouter(inf)
		return
	var p := _joueur
	if inf.exces >= 30.0 and not infractions.occupee.call():
		var u := envoyer(p, false)
		if u:
			Interface.notifier("Flashé à %d km/h (limite %d) : le radar a prévenu une patrouille !" % [roundi(inf.vitesse), inf.limite], "attention")
			lancer_affaire(u, inf, "radar", {"recherche": {"p": p, "r": 110.0}, "message": "Le radar a transmis votre plaque à une patrouille."})
			return
	var b := BaremePolice.calculer(inf)
	dossier.dettes.append({"montant": b.montant, "points": b.points, "jour": Partie.jour, "motifs": [b.texte + " (radar automatique)"]})
	Interface.notifier("Flashé par un radar : %d km/h (limite %d). %s" % [roundi(inf.vitesse), inf.limite, PanneauxPolice.phrase_ami(jeu) if Partie.invite else "L'amende arrivera par courrier."], "attention")


func _courrier(jour: int) -> void:
	var c := dossier.courrier(jour)
	if c.total > 0.0:
		Partie.prelever(c.total)
		Interface.notifier("Courrier : amende de %s et %d point%s en moins." % [Partie.euros(c.total), c.points, "s" if c.points > 1 else ""], "attention")
	if c.recupere:
		Interface.notifier("Permis : un point récupéré (%d/%d)." % [dossier.points, BaremePolice.POINTS_MAX], "bien")


## Appelé par Carnet (groupe « onglets_carnet »).
func remplir_carnet(p: Panneau) -> void:
	PanneauxPolice.amendes(p, dossier)


func lieu(p: Vector2) -> String:
	return Limitations.rue(p, 12.0).get("nom", "en ville" if maxf(absf(p.x), absf(p.y)) <= Monde.DEMI_MONDE else "sur la route")


## La voiture est revenue sur sa voie : elle reprend sa patrouille.
func reprendre_patrouille(u: UnitePolice, v: RoutesPolice.Voie, s: float) -> void:
	u.etat = "patrouille"
	u.voie = v
	u.s = s
	u.v = maxf(0.0, u.v)
	u.phys = null
	u.chemin = []
	u.deja_vu = true
	u.suivante = _choisir(v, u)


func _process(delta: float) -> void:
	if jeu == null or hud == null:
		return
	effets.afficher(unites, delta, est_nuit())
	var cam := get_viewport().get_camera_3d()
	if cam:
		sirenes.suivre(unites, cam.global_position, delta)
	hud.resserrer(jeu.hud.interieur)
	hud.actualiser(affaire, delta)
	_t_limite -= delta
	if _t_limite <= 0.0 and jeu.mode == "volant":
		_t_limite = 0.2
		jeu.hud.compteur.limite = Limitations.en(joueur().p)
	retro.actualiser(_suivi_de_pres(), jeu.voiture_conduite, delta)


## Une voiture de police, gyrophares allumés, est-elle derrière la voiture du joueur ? (js/62 : majRetro)
func _suivi_de_pres() -> bool:
	if affaire == null or not affaire.phase in ["sommation", "poursuite", "arret"] or jeu.mode != "volant" or Interface.bloque_le_jeu():
		return false
	var j := joueur()
	var avant := Vector2(sin(j.ry), cos(j.ry))
	for u in affaire.engagees:
		var d := Vector2(u.x, u.z) - (j.p as Vector2)
		var derriere := -d.dot(avant)
		if derriere > 2.0 and derriere < 65.0 and absf(d.cross(avant)) < derriere * 0.6 + 4.0:
			return true
	return false


## Appelé par PlanCarte (groupe « dessins_carte ») : zone de recherche et voitures de police (js/62i : dessinerCarte).
func dessiner_carte(plan: PlanCarte) -> void:
	var flash := int(Time.get_ticks_msec() / 250.0) % 2 == 0
	if affaire and not affaire.vu and not affaire.zone.is_empty():
		var c := plan.vers_ecran(affaire.zone.p)
		var r: float = affaire.zone.r * plan.echelle
		plan.draw_circle(c, r, Color(0.86, 0.16, 0.16, 0.22) if flash else Color(0.16, 0.35, 0.94, 0.22))
		plan.draw_arc(c, r, 0.0, TAU, 48, Color(1, 0.27, 0.27, 0.9) if flash else Color(0.31, 0.55, 1, 0.9), 2.0, true)
	if not plan.mini:
		for r in radars.radars:
			plan.draw_rect(Rect2(plan.vers_ecran(r.p) - Vector2(3, 3), Vector2(6, 6)), Color("f3d34a"))
	for u in unites:
		var p := plan.vers_ecran(Vector2(u.x, u.z))
		var rayon := 3.6 if plan.mini else 4.5
		plan.draw_circle(p, rayon + 1.4, Color.WHITE)
		plan.draw_circle(p, rayon, (Color("ff3b3b") if flash == (u.id % 2 == 0) else Color("3b6bff")) if u.lumieres else Color("1d3f8a"))


## Hauteur de la route (relief du col de la Montagne ; 0 ailleurs).
func _sol(p: Vector2) -> float:
	return RegionMontagne.hauteur(p.x, p.y)


func _exit_tree() -> void:
	# l'affaire tient la police et la police tient l'affaire : on rompt le cycle
	if affaire:
		affaire.poursuite = null
	affaire = null
	infractions.constatee = Callable()
	infractions.occupee = Callable()


func reinitialiser() -> void:
	if affaire:
		var pan := affaire.panneau
		affaire.clore()
		affaire = null
		if pan and is_instance_valid(pan) and not pan.is_queued_for_deletion():
			pan.fermer()
	_fin_affaire = -1e9
	for u: UnitePolice in unites.duplicate():
		retirer(u)
	circulation.supplement = []
	infractions.reinitialiser()
	_chrono = 0.0
	nouveau_tirage()


# ═══════════ Patrouille ═══════════

## À chaque carrefour : au hasard, rarement un demi-tour, plutôt la même classe de route ; null au bout.
## Une patrouille qui a déjà vu le joueur s'éloigne de lui : elle passe, elle ne tourne pas autour (arrêtée aux feux, elle
## le verrait sinon plus souvent que sur le web, où elle les ignore).
func _choisir(v: RoutesPolice.Voie, u: UnitePolice = null) -> RoutesPolice.Voie:
	var n: Array = v.suivantes.map(func(id: int) -> RoutesPolice.Voie: return routes.voies[id])
	var droit := n.filter(func(w: RoutesPolice.Voie) -> bool: return w.genre != "demi")
	if droit.is_empty():
		return null if n.is_empty() else n[0]
	if u and u.deja_vu:
		var loin := func(w: RoutesPolice.Voie) -> float:
			var bout := routes.voies[w.suivantes[0]] if w.genre == "raccord" and not w.suivantes.is_empty() else w
			return bout.pts[bout.pts.size() - 1].distance_to(_joueur)
		var ici := v.pts[v.pts.size() - 1].distance_to(_joueur)
		var s_eloignent := droit.filter(func(w: RoutesPolice.Voie) -> bool: return loin.call(w) > ici)
		if not s_eloignent.is_empty():
			droit = s_eloignent
	var memes := droit.filter(func(w: RoutesPolice.Voie) -> bool: return w.cls == v.cls and w.cls != "chemin")
	var liste := memes if not memes.is_empty() and _rng.randf() < 0.6 else droit
	return liste[_rng.randi() % liste.size()]


func _patrouiller(u: UnitePolice, dt: float) -> void:
	var vise := RoutesPolice.vitesse(u.voie) * (0.88 if u.voie.cls == "autoroute" else 0.82)
	if u.attente > 0.0:
		u.attente -= dt
		vise = 0.0
	var devant := circulation.obstacle_devant(u.obstacle)
	vise = minf(vise, devant.vs)
	var reste := u.voie.longueur - u.s
	_contourner(u, dt, devant, reste)
	if u.voie == null:
		return
	if u.voie.carrefour != Vector2.INF:
		# feux : arrêt à la ligne (à 11,2 m du centre ; la voie s'arrête à 9 m), et carrefour encore occupé
		var ligne := reste - (Circulation.ARRET - RoutesPolice.DEMI_CARREFOUR) - u.L * 0.5
		var feu := circulation.feux.etat(u.voie.o)
		var stop := feu == FeuxVille.ROUGE or (feu == FeuxVille.ORANGE and u.v * u.v / 10.0 < ligne + 0.4)
		if ligne > -1.2 and (stop or (ligne < 25.0 and not _passage_libre(u))):
			vise = minf(vise, sqrt(8.0 * maxf(0.0, ligne - 0.3)))
			if stop:
				u.reserve = Vector2.INF
		elif ligne < u.v * u.v / 8.0 + 2.0:
			u.reserve = u.voie.carrefour
	if u.suivante and u.suivante.limite < u.voie.limite:
		var vn := RoutesPolice.vitesse(u.suivante) * 0.8
		vise = minf(vise, sqrt(vn * vn + 6.0 * maxf(0.0, reste - 3.0)))
	u.v = minf(vise, u.v + 3.0 * dt) if u.v < vise else maxf(vise, u.v - 8.0 * dt)
	if u.v < 0.05 and vise < 0.05:
		u.v = 0.0
	u.s += u.v * dt
	var garde := 0
	while u.s > u.voie.longueur and garde < 8:
		garde += 1
		if u.suivante == null:
			# sortie de la ville (les routes des régions ne sont pas encore là) : la patrouille s'en va
			u.voie = null
			return
		u.s -= u.voie.longueur
		u.voie = u.suivante
		u.suivante = _choisir(u.voie, u)
	if u.voie.genre == "rue" and u.voie.carrefour != u.reserve and u.s > u.L * 0.5 + 2.0:
		u.reserve = Vector2.INF
	var q := routes.at(u.voie, u.s)
	u.x = q[0].x + q[1].y * u.decalage
	u.z = q[0].y - q[1].x * u.decalage
	u.ry += wrapf(atan2(q[1].x, q[1].y) - u.ry, -PI, PI) * minf(1.0, dt * 10.0)


## Obstacle arrêté depuis 6 s sur la voie (voiture laissée là par le joueur…) : si l'autre file est libre, on le contourne
## par la gauche, puis on se rabat quand la voie est dégagée.
func _contourner(u: UnitePolice, dt: float, devant: Dictionary, reste: float) -> void:
	u.bloquee = u.bloquee + dt if u.v < 0.3 and devant.garee and devant.vs < 0.5 else 0.0
	const ECART := 5.0
	if u.bloquee > 30.0 and not dans_le_champ(u.x, u.z):      # impossible à contourner (en travers, près d'un carrefour) : elle s'en va dès qu'on ne la regarde plus
		u.voie = null
		return
	if not u.contourne and u.bloquee > 6.0 and u.voie.genre == "rue" and reste > 35.0:
		u.contourne = _file_libre(u, ECART, 0.0, 30.0) and _personne_en_face(u)
	elif u.contourne and (reste < 22.0 or _file_libre(u, 0.0, -7.0, 14.0)):
		u.contourne = false
	u.decalage = move_toward(u.decalage, ECART if u.contourne else 0.0, 2.4 * dt if u.v > 0.3 or u.contourne else 0.0)


## Aucun obstacle sur la file décalée de `ecart` vers la gauche, de `de` à `a` mètres devant l'unité.
func _file_libre(u: UnitePolice, ecart: float, de: float, a: float) -> bool:
	var q := routes.at(u.voie, u.s)
	var t: Vector2 = q[1]
	var p: Vector2 = q[0] + Vector2(t.y, -t.x) * ecart
	return circulation.bande_libre(p + t * de, t, a - de, u.W * 0.5 + 0.2, u.obstacle)


func _personne_en_face(u: UnitePolice) -> bool:
	var t: Vector2 = routes.at(u.voie, u.s)[1]
	for o in circulation.voitures:
		if o.on and Vector2(sin(o.ry), cos(o.ry)).dot(t) < -0.5:
			var rel := Vector2(o.x - u.x, o.z - u.z)
			if absf(rel.dot(t.orthogonal())) < 9.0 and rel.dot(t) > -6.0 and rel.dot(t) < 60.0:
				return false
	return true


## La voie de sortie et le carrefour sont-ils libres ? À gauche, on laisse passer les voitures d'en face.
func _passage_libre(u: UnitePolice) -> bool:
	if u.suivante == null or u.suivante.suivantes.is_empty():
		return true
	var c := u.voie.carrefour
	var sens: Vector2 = routes.at(u.voie, u.voie.longueur)[1]
	var sortie := routes.voies[u.suivante.suivantes[0]]
	var q := routes.at(sortie, u.L * 0.5 + 1.0)
	var a_gauche := sens.cross(q[1]) < -0.5
	# les autres voitures de police : une seule à la fois (deux patrouilles face à face qui tournaient à gauche se
	# bloquaient nez à nez) ; le carrefour est réservé par la première qui ne peut plus s'arrêter
	for o in unites:
		if o == u or o.etat == "radar" or o.etat == "barrage":
			continue
		if (o.etat == "patrouille" and o.reserve == c) or maxf(absf(o.x - c.x), absf(o.z - c.y)) < 9.0:
			return false
	for o in circulation.voitures:
		if not o.on:
			continue
		var p := Vector2(o.x, o.z)
		var cap := Vector2(sin(o.ry), cos(o.ry))
		if p.distance_to(q[0]) < u.L * 0.5 + 3.0 and o.v * cap.dot(q[1]) < 6.0:
			return false
		var rel := p - c
		if maxf(absf(rel.x), absf(rel.y)) < 8.5 and (o.etat == "virage" or absf(cap.dot(sens)) < 0.5):
			return false
		if a_gauche and cap.dot(sens) < -0.8 and absf(rel.dot(sens.orthogonal())) < 6.0:
			var d := rel.dot(sens)
			if d > -8.0 and (d < 10.0 or (o.v > 1.5 and d < 7.0 + o.v * 5.0)):
				return false
	return true


# ═══════════ Regard ═══════════

## L'unité voit-elle ce point ? Moins de 95 m le jour, 66 m la nuit (× 1,4 en poursuite), sans bâtiment entre les deux.
func voit(u: UnitePolice, p: Vector2) -> bool:
	var a := Vector2(u.x, u.z)
	var d := a.distance_to(p)
	if d < 14.0:
		return true
	if d > (PORTEE_NUIT if est_nuit() else PORTEE_JOUR) * (1.4 if u.etat == "poursuite" else 1.0):
		return false
	return vue_degagee(a, p)


## Aucun bâtiment ne coupe le segment (les bouts touchant un mur ne comptent pas, comme js/62v).
## Hors de la ville : rayon contre les murs, à hauteur d'yeux (au-dessus des glissières).
func vue_degagee(a: Vector2, b: Vector2) -> bool:
	if maxf(maxf(absf(a.x), absf(a.y)), maxf(absf(b.x), absf(b.y))) > RoutesPolice.SORTIE:
		var rayon := PhysicsRayQueryParameters3D.create(Vector3(a.x, _sol(a) + 1.4, a.y), Vector3(b.x, _sol(b) + 1.4, b.y), Outils3D.COUCHE_MURS)
		return get_world_3d().direct_space_state.intersect_ray(rayon).is_empty()
	var boite := Rect2(a, Vector2.ZERO).expand(b)
	var d := b - a
	for r in jeu.ville.emprises:
		if not boite.intersects(r, true):
			continue
		var t0 := 0.0
		var t1 := 1.0
		for k in 2:
			if absf(d[k]) < 1e-6:
				if a[k] < r.position[k] or a[k] > r.end[k]:
					t0 = 2.0
			else:
				var ta := (r.position[k] - a[k]) / d[k]
				var tb := (r.end[k] - a[k]) / d[k]
				t0 = maxf(t0, minf(ta, tb))
				t1 = minf(t1, maxf(ta, tb))
		if t0 <= t1 and t1 > 0.02 and t0 < 0.98:
			return false
	return true


## L'unité libre la plus proche qui voit ce point (témoin d'une infraction), ou null.
func temoin(p: Vector2) -> UnitePolice:
	var best: UnitePolice = null
	var dmin := INF
	for u in unites:
		var d := Vector2(u.x, u.z).distance_to(p)
		if u.etat in ["patrouille", "garee", "radar", "repart"] and d < dmin and voit(u, p):
			best = u
			dmin = d
	return best


# ═══════════ Chocs ═══════════

## Choc de la voiture du joueur : impulsion entre les deux masses ; la patrouille reste arrêtée un moment.
func choc(u: UnitePolice, p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
	var autre := u.phys                  # conduite physique : elle reçoit l'impulsion
	if autre == null:
		autre = PhysiqueVoiture.new()
		autre.m = UnitePolice.MASSE
		autre.Iz = autre.m * (u.L * u.L + u.W * u.W) / 12.0 * 1.15
		autre.ry = u.ry
		autre.u = u.v
	# faute du joueur (js/62i) : l'essentiel de la vitesse de rapprochement venait de lui, pas de la voiture de police
	var vers_joueur := maxf(0.0, Vector2(sin(u.ry), cos(u.ry)).dot(Vector2(n.x, n.z)) * u.v)
	var vitesse := PhysiqueVoiture.choc_deux_voitures(p, autre, n.x, n.z,
		Vector2(contact.x - centre.x, contact.z - centre.z), Vector2(contact.x - u.x, contact.z - u.z))
	if vitesse > 0.0:
		if u.phys == null:
			u.v = 0.0
			u.attente = maxf(u.attente, 2.5)
		var faute := vitesse > 3.0 and vers_joueur < vitesse * 0.5 and jeu.est_conduite(p)
		Partie.emettre("police:choc", {"vitesse": vitesse, "unite": u, "faute": faute})
		if faute:
			u.heurt = affaire != null
			u.force_heurt = vitesse
			infractions.choc_police(u, vitesse)
	return vitesse
