class_name Atelier
extends Node3D
## L'atelier (portage de js/41-meca-travaux.js, MWJ, et js/59-meca-stock.js, MWST) : les clients arrivent en voiture au
## garage de votre employeur, se présentent au comptoir (devis), vous confient leur voiture ; vous la montez sur le pont,
## inspectez, démontez, prenez les pièces neuves à l'étagère (stock réel), montez, puis rendez la voiture dans la cour :
## facture, note sur 5, paie, réputation, expérience. Les règles chiffrées sont dans ReglesAtelier (mêmes valeurs que
## la version web), les fenêtres dans PanneauxAtelier, les gestes détaillés dans les familles GestesTravail (lot 4b).
##
## ═══ API (pour les autres domaines) ═══
##   faire_venir_client(instantane, options, zone) → ordre   options : {tpl} | {travaux, nom} | {symp} | {mdl} | {km} | {client}
##   accepter(ordre) · rendre(ordre) → job · evaluer(ordre) → évaluation (facture, note…) · pret_a_rendre(ordre) → raison
##   ordres (tous les ordres en cours) · ordres_de(zone) · voiture_de(ordre) · ordre_de_voiture(v) · garage_de(ordre)
##   employeur() → {id, nom, zone, part, paie, niveauxAutorises, net}   (fournisseur_employeur : Callable du lot carrière)
##   niveau(comp) · xp · reputation · stats · stock (StockAtelier) · inventaire (InventaireAtelier)
##   enregistrer_garage(GarageAtelier) : un garage de plus (lot monde) · enregistrer_gestes(classe) : une famille de gestes (lot 4b)
##   travail_auto(ordre, rendre) → message (js/55) · avancer_minutes(m)
## Événements : atelier:client_arrive {ordre}, atelier:travail_accepte {client, travail, ordre},
##   atelier:piece_posee {ordre, piece}, atelier:voiture_rendue {job…}, atelier:client_parti {ordre, raison},
##   atelier:file_perdue {zone} (reparti sans qu'un pont se libère).

signal travail_rendu(job: Dictionary)

const PAS_CLIENT := 2.1             ## m/s : d'un bon pas, de sa voiture au comptoir (à 1,3 on l'attendait près de 30 s à chaque voiture)
const PREMIER_CLIENT := 6.0          ## minutes avant le premier client d'une partie (prototype)

var jeu: Jeu
var stock := StockAtelier.new()
var occasion := OccasionPieces.new()   ## revente des pièces usagées (js/48)
var _marche := -1.0                    ## instant jusqu'où les annonces d'occasion ont eu leurs heures de marché
var inventaire := InventaireAtelier.new()
var xp := {}                          ## compétence → points d'expérience (js/41 MW.S.xp)
var reputation := 0.0                 ## 0 à 100 (js/41 MW.S.rep)
var stats := {"rendues": 0, "note": 0, "gain": 0.0, "faits": {}}      ## « faits » : travaux rendus au moins une fois ; absent d'une partie d'avant (lire)
var hist: Array = []                  ## 15 dernières voitures rendues
var mal_placees := {}              ## ordre → descentes de suite sans être bien placé sur le pont (PlacementPont)
var ordres: Array = []                ## ordres en cours (dictionnaires JSON, voir ReglesAtelier)
var file: Array = []                  ## clients en attente à l'accueil (sans voiture) : {client, ot, zone, warn}
var seq := 0
var prochain := {}                    ## zone → minute absolue de la prochaine arrivée
var vidange_vue := false
var valise_vue := false                ## le rappel de la valise de diagnostic a été donné
var gestes_detailles := true          ## faux : toutes les pièces se font par les boutons du panneau (menus classiques)
var fournisseur_employeur: Callable   ## lot carrière : Callable() → employeur ; sinon mécanicien du Garage du Coin
var garages := {}                     ## id → GarageAtelier
var familles_gestes: Array = [GestesVidange]
var arrivees_automatiques := true
## Caisse professionnelle (js/57 MWS.biz) : le compte du garage quand on travaille dans le sien (lot carrière), sinon votre
## argent. `caisse.call(dx, motif)` crédite (dx > 0) ou débite ; `solde_caisse.call()` → disponible.
var caisse: Callable
var solde_caisse: Callable
var alimenter: Callable               ## Callable(zone, montant) → bool : verse de l'argent du joueur au compte de ce garage (lot carrière)
## Lignes ajoutées en bas de la fiche à l'écran par d'autres domaines (carrière : objectif) : Callable() → String.
var textes_fiche: Array[Callable] = []
var fiche_entiere := false        ## premières voitures : toutes les étapes, demandées par le joueur
## Cartes ajoutées au comptoir d'un garage par d'autres domaines (carrière : embauche, poste…) : Callable(panneau, conteneur, zone).
var cartes_comptoir: Array[Callable] = []
var essai: EssaiRoute                 ## essai sur route (lot 4c)
## Réglages du patron d'un garage à soi (lot carrière, js/66) : Callable(zone) → {taux, pm, nm, flux, accepte, famille} ou {}.
var reglages_patron: Callable
## Ordinateur du bureau d'un garage à soi (lot carrière, js/60 menu) : `bureau.call(zone)` ouvre le menu du patron et renvoie
## vrai (sinon : commandes de pièces) ; `garage_a_soi.call(zone)` → bool.
var bureau: Callable
var garage_a_soi: Callable
var express_auto: Callable     ## Callable(zone) → le travail automatique commande-t-il en express pour ce garage à soi ? (réglage du bureau)
var patron_de: Callable        ## Callable(zone) → l'employeur « patron de ce garage », pour les voitures qu'on y dépose (Depots)
var payeur_ici: Callable      ## Callable(zone) → "emp" pour un lieu de travail sans clients d'atelier (préparateur, js/58), ou ""
var tuning_ici: Callable      ## Callable(zone) → bool : ce lieu travaille avec des pièces de personnalisation
## Travail au noir dans la cour du studio (lot carrière, js/43) : `geste_noir.call(ordre, geste, piece, minutes)` à chaque
## geste (bruit, temps en plus) ; `levage_noir.call(ordre)` → "" ou la raison qui empêche de lever (chandelles).
var geste_noir: Callable
var levage_noir: Callable
var aide_roues: Callable      ## Callable(ordre) → durée des gestes de roues (1 : normale ; moins avec le compresseur du joueur)
## Honnêteté (lot carrière, js/49) : relecture de la facture au comptoir `au_comptoir.call(ordre)`, suites
## `apres_rendu.call(ordre, job, évaluation)`, carte de l'écran de rendu `facturation.call(panneau, conteneur, ordre, évaluation,
## rouvrir)`, pièce neuve de l'employeur mise en vente `vol_de_stock.call(pièce, prix)`, textes du carnet.
var au_comptoir: Callable
var apres_rendu: Callable
var facturation: Callable
var vol_de_stock: Callable
var textes_carnet: Array[Callable] = []
## Accueil d'un garage où l'on ne travaille pas : renvoie vrai s'il a ouvert sa propre fenêtre (bien à vendre, js/52).
var accueil_garage: Callable
## Jeu à deux (AtelierADeux). Chez l'invité, `mandataire.call(action, ordre, argument)` envoie la demande à l'hôte, qui décide :
## aucune action de ce fichier ne change alors quoi que ce soit ici. Chez l'hôte, `mains_ami` est ce que porte l'invité.
var mandataire: Callable
var joueurs := 1
## À deux (js/41 claim, myCars) : chaque voiture a un responsable (`ordre.resp` : "h" hôte, "g" invité), le premier qui s'en occupe.
## L'étagère et le travail automatique ne servent que SES voitures ; on peut aider sur celle de l'autre.
var qui := ""                       ## "" seul ; "h" ou "g" à deux (l'hôte devient "g" le temps d'un geste de l'invité)
## Invité : réponses de l'hôte aux demandes, action → raison ("" : faite) ; absente tant qu'il n'a pas répondu.
var reponses := {}
var nom_ami := ""
var nom_invite := ""                 ## à deux, chez l'hôte : prénom de l'ami
var compte_ami := ""                 ## à deux : l'ami dans le suivi de gestion (« p: » et l'identifiant de sa partie)
var ou_je_suis := Vector3.INF       ## position de celui qui agit, si ce n'est pas nous
var payer_ami: Callable              ## pendant que l'hôte rend une voiture pour l'invité : payer_ami.call(job, employeur) → la part de l'invité
var mains_ami: InventaireAtelier
var paie_noir: Callable   ## Callable(ordre, évaluation) → somme payée en liquide (js/43 payOf)

var _gestes := {}                     ## ordre.id → Array de GestesTravail (une instance par famille)
var _scene := {}                      ## ordre.id → {voiture, client, conducteur}
var _rng := RandomNumberGenerator.new()
var _derniere_minute := -1.0           ## instant jusqu'où les minutes ont été jouées
var _e_vide := GestesVidange.etat_neuf()
var _hud_t := 0.0


# ═══════════ Compatibilité avec le prototype (tests du noyau, captures) ═══════════

## Voiture de l'ordre le plus récent encore à l'atelier.
var voiture_client: Voiture:
	get:
		return voiture_de(ordre_courant())
var client: Personnage:
	get:
		var o := ordre_courant()
		return _scene[o.id].client if not o.is_empty() and _scene.has(o.id) else null
## État des gestes de la vidange en cours (voir GestesVidange.etat_neuf).
var e: Dictionary:
	get:
		var g := _gestes_vidange()
		return g.e if g else _e_vide
var capacite: float:
	get:
		var g := _gestes_vidange()
		return g.capacite if g else 4.0
## Minutes avant le prochain client (INF : plus de client automatique, pour les tests).
var prochain_client: float:
	get:
		return float(prochain.get(zone_travail(), INF)) - t_abs()
	set(v):
		if is_inf(v):
			arrivees_automatiques = false
		else:
			arrivees_automatiques = true
			prochain[zone_travail()] = t_abs() + v


func _gestes_vidange() -> GestesVidange:
	var o := ordre_courant()
	for g: GestesTravail in familles_de(o):
		if g is GestesVidange:
			return g
	for id: String in _gestes:
		for g: GestesTravail in _gestes[id]:
			if g is GestesVidange:
				return g
	return null


# ═══════════ Mise en place ═══════════

func _ready() -> void:
	jeu.interactions.traduire = mots_du_point
	_rng.randomize()
	enregistrer_garage(_garage_du_coin())
	_garages_du_monde()
	Partie.evenement.connect(_sur_evenement)
	Partie.nouveau_jour.connect(reapprovisionner_matin.unbind(1))
	essai = EssaiRoute.new()
	essai.name = "EssaiRoute"
	essai.atelier = self
	add_child(essai)
	prochain["garage1"] = t_abs() + PREMIER_CLIENT
	Sauvegarde.enregistrer_section("atelier", ecrire, lire)


## Le Garage du Coin, décrit à partir de l'API Garage du lot monde (cour, place_client_garee, chemin_arrivee…) quand elle
## existe, sinon avec les positions du prototype (mêmes valeurs) : rien n'est codé en dur ailleurs dans l'atelier.
func _garage_du_coin() -> GarageAtelier:
	return garage_depuis_monde(jeu.garage, "garage1", "Garage du Coin")


## Décrit un garage du monde pour l'atelier. Lit les champs de l'API Garage (lot 2) s'ils existent.
func garage_depuis_monde(gc: Node3D, id: String, nom: String) -> GarageAtelier:
	var g := GarageAtelier.new()
	g.id = id
	g.nom = nom
	var ponts: Variant = gc.get("ponts")
	if ponts is Array and not (ponts as Array).is_empty():
		for p: PontElevateur in ponts:
			g.ponts.append(p)
	else:
		g.ponts = [gc.get("pont")]
	g.capacite = maxi(2, g.ponts.size())   # js/40 : le Garage du Coin a 2 ponts
	g.comptoir = gc.get("comptoir")
	g.place_client = gc.get("place_client")
	g.etagere = gc.get("etagere")
	g.rangement_bac = gc.get("rangement_bac")
	g.cour = gc.get("cour") if gc.get("cour") is Rect2 else Ville.COUR
	g.attente_client = gc.get("attente_client") if gc.get("attente_client") is Vector3 else Vector3(38.5, 0, -17.2)
	if gc is Garage:
		g.entree_client = (gc as Garage).entree_client
		g.passage_attente = (gc as Garage).passage_attente
		g.place_face = (gc as Garage).place_face
	var comptoir_pos: Vector3 = g.comptoir.global_position
	g.etabli = gc.get("etabli") if gc.get("etabli") is Node3D else _repere("Etabli_" + id, Vector3(Ville.GARAGE.position.x + Garage.EPAISSEUR + 0.4, 1.05, -24.0))
	g.ordinateur = gc.get("ordinateur") if gc.get("ordinateur") is Node3D else _repere("Ordinateur_" + id, comptoir_pos + Vector3(0.9, 0.2, -0.2))
	# places de la cour : la place du lot monde, puis deux autres le long de la cour
	var p0: Vector3 = gc.get("place_client_garee") if gc.get("place_client_garee") is Vector3 else Vector3(31.5, 0, -12.6)
	var cap0: float = float(gc.get("cap_client_gare")) if gc.get("cap_client_gare") != null else PI
	var lateral := Vector3(cos(cap0), 0, -sin(cap0))   # perpendiculaire au cap
	if lateral.x < 0.0:
		lateral = -lateral
	g.places = [[p0, cap0]]
	var places_api: Variant = gc.get("places_clients")
	if places_api is Array and (places_api as Array).size() > 1:
		g.places = (places_api as Array).map(func(pk: Vector3) -> Array: return [pk, cap0])
	for k: int in ([] if g.places.size() > 1 else [1, 2]):
		var pk: Vector3 = p0 + lateral * 6.0 * float(k)
		if g.cour.has_point(Vector2(pk.x, pk.z)):
			g.places.append([pk, cap0])
	var a_api := gc.has_method("chemin_arrivee")
	var places := g.places   # sans `g` dans la fonction : le garage se garderait lui-même en vie
	g.chemin_arrivee = func(i: int) -> Array[Vector3]:
		var pl: Vector3 = places[i][0]
		var chemin: Array[Vector3] = []
		if a_api:
			chemin.assign(gc.call("chemin_arrivee"))
			if not chemin.is_empty():
				var dep: Vector3 = gc.get("depart_client") if gc.get("depart_client") is Vector3 else chemin[0]
				chemin.push_front(dep)
				var decal := pl - p0
				for j in range(1, chemin.size()):
					chemin[j] += decal      # le même trajet, plus loin dans la rue
				return chemin
		return [Vector3(95.0, 0, -Ville.VOIE), Vector3(minf(pl.x + 12.5, 60.0), 0, -Ville.VOIE), Vector3(pl.x + 4.5, 0, -3.2), Vector3(pl.x + 0.7, 0, -7.5), pl]
	g.cap_arrivee = float(gc.get("cap_depart_client")) if gc.get("cap_depart_client") != null else -PI * 0.5
	g.chemin_depart = func(p: Vector3) -> Array[Vector3]:
		if gc.has_method("chemin_depart"):
			var c: Array[Vector3] = []
			c.assign(gc.call("chemin_depart", p))
			return c
		return [p + Vector3(0, 0, 4.0), Vector3(p.x + 4.0, 0, -3.0), Vector3(p.x + 14.0, 0, Ville.VOIE), Vector3(155.0, 0, Ville.VOIE)]
	return g


## Les autres garages de la ville (lot monde, Garage.par_zone) : leur accueil est la porte du lieu (AccesMonde) ; quand
## le joueur y travaille, elle ouvre le comptoir de l'atelier, sinon une présentation du garage.
func _garages_du_monde() -> void:
	for id: String in Garage.par_zone:
		var gm := Garage.de_zone(id)
		if id == "garage1" or gm == null or garages.has(id):
			continue
		var nom := str(Monde.zone(id).get("nom", StockAtelier.nom_lieu(id)))
		enregistrer_garage(garage_depuis_monde(gm, id, nom), false)
		AccesMonde.definir_porte(id, func(_z: Dictionary) -> void:
			if zone_travail() == id and zone_emploi() == id:
				PanneauxAtelier.comptoir(self, id)
			elif not (accueil_garage.is_valid() and bool(accueil_garage.call(id))):
				PanneauxAtelier.presentation_garage(self, id))


## Garage d'une région construit quand le joueur s'en approche : l'atelier le prend en charge à ce moment-là.
func _sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "joueur:descend" and d.get("voiture") is Voiture:
		PlacementPont.descendu(self, d.voiture)
	if nom == "monde:garage_construit":
		_garages_du_monde()
		for o: Dictionary in ordres:
			var sc: Variant = _scene.get(o.id, {}).get("a_replacer")
			if sc != null and garages.has(str(o.zone)):
				_scene[o.id].erase("a_replacer")
				_replacer(o, sc)


## Redescend d'un coup le pont et repose sa voiture sur ses roues (regler_hauteur seul laisse la voiture à la hauteur
## imposée par les bras).
func poser_au_sol(p: PontElevateur) -> void:
	var v := p.voiture
	p.regler_hauteur(0.0, null)
	if v and is_instance_valid(v):
		v.hauteur_imposee = NAN


func _repere(nom: String, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nom
	add_child(n)
	n.global_position = p
	return n


## Ajoute un garage (lot monde) : ses ponts, son comptoir, son étagère, son établi, son ordinateur deviennent actifs.
## `avec_comptoir` faux : l'accueil est déjà un point du monde (porte du lieu), l'atelier n'en ajoute pas un second.
func enregistrer_garage(g: GarageAtelier, avec_comptoir: bool = true) -> void:
	garages[g.id] = g
	for p: PontElevateur in g.ponts:
		p.bloqueurs_baisser.append(func() -> String: return _raison_baisser(p))
	PointsAtelier.points_du_garage(self, g, avec_comptoir)


## Ajoute une famille de gestes détaillés (lot 4b) ; elle passe avant celles déjà connues pour ses pièces.
func enregistrer_gestes(famille: GDScript) -> void:
	familles_gestes.push_front(famille)


# ═══════════ Temps ═══════════

## Minutes absolues (jour × 1440 + minute).
## `zone` : le garage à soi concerné, même quand on travaille ailleurs ("" : là où l'on travaille).
func mouvement(dx: float, motif: String, zone := "") -> void:
	if caisse.is_valid():
		caisse.call(dx, motif, zone)
	elif dx > 0.0:
		Partie.gagner(dx)
	else:
		Partie.argent += dx
		Partie.argent_change.emit(Partie.argent)


func disponible(zone := "") -> float:
	return float(solde_caisse.call(zone)) if solde_caisse.is_valid() else Partie.argent


func t_abs() -> float:
	return Partie.jour * 1440.0 + Partie.minute


## Minutes d'ouverture écoulées depuis le début de la partie (8 h – 19 h, js/41 openT) : les retards se comptent ainsi.
func t_ouvert() -> float:
	return Partie.jour * 660.0 + clampf(Partie.minute - ReglesAtelier.OUVERTURE, 0.0, 660.0)


func ouvert() -> bool:
	return Partie.minute >= ReglesAtelier.OUVERTURE and Partie.minute < ReglesAtelier.FERMETURE


## Un geste ou une action de l'atelier fait avancer l'horloge (js/40 MW.addMin).
func avancer_minutes(m: float) -> void:
	Partie.minute += m


# ═══════════ Employeur, compétences ═══════════

func employeur() -> Dictionary:
	if fournisseur_employeur.is_valid():
		var e2: Variant = fournisseur_employeur.call()
		if e2 is Dictionary:
			return e2
	var m := Catalogues.emploi("meca")
	return {"id": "meca", "nom": str(m.get("nom", "Mécanicien")), "lieu": "Garage du Coin", "zone": "garage1", "part": float(m.get("part", 0.55)),
		"paie": str(m.get("paie", "tache")), "niveauxAutorises": int(m.get("niv", 4)), "net": false}


## Pour cette voiture : une voiture déposée à son garage se répare comme patron, où que l'on travaille.
func employeur_de(o: Dictionary) -> Dictionary:
	if o.has("depot") and patron_de.is_valid() and str(employeur().get("zone")) != str(o.zone):
		return patron_de.call(str(o.zone))
	return employeur()


## Garage de l'emploi actuel, ou "" sans emploi dans un garage (pas de clients).
func zone_emploi() -> String:
	var z: Variant = employeur().get("zone")
	return str(z) if z != null else ""


func zone_travail() -> String:
	var z: Variant = employeur().get("zone")
	return str(z) if z != null and str(z) != "" else "garage1"


func niveau(comp: String) -> int:
	return ReglesAtelier.niveau(float(xp.get(comp, 0.0)))


func niveau_max() -> int:
	var m := 1
	for k: String in ReglesAtelier.competences():
		m = maxi(m, niveau(k))
	return m


func ajouter_xp(comp: String, n: float) -> void:
	if n <= 0.0:
		return
	var avant := niveau(comp)
	xp[comp] = float(xp.get(comp, 0.0)) + n
	if niveau(comp) > avant:
		Interface.notifier("Niveau %d en %s !" % [niveau(comp), ReglesAtelier.nom_competence(comp).to_lower()], "bien")


## Le poste ET le niveau permettent-ils de poser cette pièce ? (js/42 MWC.canDo)
func peut_faire(id: String, o: Dictionary = {}) -> bool:
	var p := Catalogues.piece(id)
	if o.has("noir"):   # noir : seul votre niveau compte, pas le poste
		return niveau(str(p.comp)) >= int(p.niv)
	return int(p.niv) <= int(employeur_de(o).get("niveauxAutorises", 3)) and niveau(str(p.comp)) >= int(p.niv)


## L'outil est-il disponible ? Les clés toujours ; l'atelier d'un grand garage prête les siens (js/41 outilOK).
func outil_ok(k: String, o: Dictionary = {}) -> bool:
	if inventaire.a_outil(k):
		return true
	if o.has("noir"):   # noir : vos propres outils
		return false
	var em := employeur_de(o)
	return str(em.get("zone", "garage1")) != "garage1" and not em.get("net", false)


# ═══════════ Ordres ═══════════

func ordre_courant() -> Dictionary:
	for i in range(ordres.size() - 1, -1, -1):
		if ordres[i].get("etat", "") != "depart" and not ordres[i].has("staff"):
			return ordres[i]
	return {}


func ordres_de(zone: String) -> Array:
	return ordres.filter(func(o: Dictionary) -> bool: return o.zone == zone)


func ordre_par_id(id: String) -> Dictionary:
	for o: Dictionary in ordres:
		if o.id == id:
			return o
	return {}


func voiture_de(o: Dictionary) -> Voiture:
	if o.is_empty() or not _scene.has(o.id):
		return null
	return _scene[o.id].voiture


func ordre_de_voiture(v: Voiture) -> Dictionary:
	for o: Dictionary in ordres:
		if voiture_de(o) == v:
			return o
	return {}


## Familles de gestes actives sur cet ordre (une par groupe de pièces : vidange, freins, roues… au lot 4b).
func familles_de(o: Dictionary) -> Array:
	return _gestes.get(o.get("id", ""), [])


## Première famille de gestes de l'ordre (ou null).
func gestes_de(o: Dictionary) -> GestesTravail:
	var l := familles_de(o)
	return l[0] if not l.is_empty() else null


func garage_de(o: Dictionary) -> GarageAtelier:
	return garages.get(o.get("zone", "garage1"), garages["garage1"])


func pont_de(v: Voiture) -> PontElevateur:
	if v == null:
		return null
	for g: GarageAtelier in garages.values():
		var p := g.pont_de(v)
		if p:
			return p
	return null


## Voiture levée en haut sur un pont (js/41 st.lifted).
func leve(o: Dictionary) -> bool:
	var v := voiture_de(o)
	var p := pont_de(v)
	return p != null and p.voiture == v and p.hauteur > float(p.get_meta("haut", PontElevateur.HAUT)) - 0.05   # chandelles : moins haut


func nom_voiture(o: Dictionary) -> String:
	return "%s %s" % [o.marque, o.modele]


## Ordres « au travail » (pas en route vers le garage ni sur le départ).
func _en_cours(zone: String) -> Array:
	return ordres.filter(func(o: Dictionary) -> bool: return o.zone == zone and o.get("etat", "") != "depart" and not o.has("staff"))


func _contexte(zone: String) -> Dictionary:
	seq += 1
	var ctx := {"zone": zone, "employeur": employeur(), "niveaux": niveau, "rendues": int(stats.rendues), "vidange_vue": vidange_vue,
		"seq": seq, "ot": t_ouvert(), "abs": t_abs(), "taux": Catalogues.taux_horaire(zone), "pannes": true}
	ctx.merge(reglages(zone), true)   # garage à soi : taux, marge (pm), exigence (nm), travaux acceptés (js/66)
	return ctx


## Réglages du patron pour un garage ({} hors d'un garage à soi) : {taux, pm, nm, flux, accepte: Callable(famille), famille: Callable(tpl)}.
func reglages(zone: String) -> Dictionary:
	return reglages_patron.call(zone) if reglages_patron.is_valid() else {}


## Fait venir un client (js/41 makeCar). Sans options, le travail est tiré au hasard selon les niveaux du joueur ;
## le tout premier client d'une partie demande une vidange (tutoriel, comme le prototype).
func faire_venir_client(instantane: bool = false, options: Dictionary = {}, zone: String = "") -> Dictionary:
	if zone == "":
		zone = zone_travail()
	if not garages.has(zone):          # pas encore bâti
		return {}
	var g: GarageAtelier = garages[zone]
	var ordre := ReglesAtelier.creer_ordre(_contexte(zone), _options_client(options, zone), _rng)
	if ordre.is_empty():
		return {}
	ordre["etat"] = "arrivee"
	var premiere := not vidange_vue and int(stats.rendues) == 0 and (ordre.ordre as Array).has("huile")
	if (ordre.ordre as Array).has("huile"):
		if premiere:                       # la toute première : on découvre le garage, sans être noté sur la vitesse (le web : 2 h 30, toujours dépassées)
			ordre.promis = float(ordre.promis) + 660.0
		vidange_vue = true
	ordres.append(ordre)
	var place := g.place_libre(jeu.voitures)
	if place < 0:
		place = 0
	var p: Vector3 = g.places[place][0]
	var cap: float = g.places[place][1]
	var chemin: Array[Vector3] = g.chemin_arrivee.call(place)
	if premiere and options.is_empty() and not g.place_face.is_empty() \
			and not jeu.voitures.any(func(x: Voiture) -> bool: return is_instance_valid(x) and x.global_position.distance_to(g.place_face[0]) < 3.6):
		p = g.place_face[0]                # on apprend d'abord : la porte et le pont sont droit devant
		cap = g.place_face[1]
		chemin.assign([chemin[0]] + (g.place_face[2] as Array))
	var v := jeu.ajouter_voiture(Color.hex((int(ordre.couleur) << 8) | 0xff), chemin[0] if not instantane else p, g.cap_arrivee if not instantane else cap, str(ordre.get("mdl", "")))
	v.name = "VoitureClient_" + str(ordre.id)
	v.nom_affiche = "%s de %s" % [nom_voiture(ordre), ordre.client]
	v.verrouillee = true
	_modele(v, ordre)
	_scene[ordre.id] = {"voiture": v, "client": null, "conducteur": null}
	PointsAtelier.points_de_voiture(self, ordre, v)
	Partie.emettre("atelier:client_arrive", {"ordre": ordre})
	_rappel_valise(ordre)
	_commande_employeur(ordre)
	if instantane:
		_client_descend(ordre)
		return ordre
	var conducteur := ConducteurAuto.new()
	conducteur.name = "Conducteur_" + str(ordre.id)
	add_child(conducteur)
	_scene[ordre.id].conducteur = conducteur
	conducteur.demarrer(v, chemin.slice(1), cap)
	conducteur.termine.connect(_client_descend.bind(ordre), CONNECT_ONE_SHOT)
	dire_ensuite("%s arrive %s : %s" % [ordre.client, StockAtelier.au(g.nom), demande_dite(ordre)], "info", cle_client(ordre.client))      # la voiture se voit, et son nom est au comptoir
	return ordre


## À l'image suivante : bâtir la voiture du client remplit déjà celle-ci.
func dire_ensuite(texte: String, genre := "info", cle := "") -> void:
	await get_tree().process_frame
	Interface.notifier(texte, genre, cle)


## La première panne reçue sans valise de diagnostic : où l'acheter, une seule fois par partie (js/41 makeCar, valiseVue).
func _rappel_valise(o: Dictionary) -> void:
	if valise_vue or not o.get("symp") is Dictionary or outil_ok("valise", o) or a_moi(o):
		return
	valise_vue = true
	Interface.notifier("Pour diagnostiquer une panne : la valise de diagnostic (%s) est en vente chez Pièces Auto Express." % Partie.euros(float(ReglesAtelier.outils_catalogue().valise.prix)), "attention")


# ═══════════ Clients au noir (js/41 makeCar avec o.noir, js/43 arrive) ═══════════

## Travail du joueur sur sa propre voiture (js/63b, scripts/ma_voiture/) : ordre « noir » dont `ext` vaut « moi ».
var fin_moi: Callable   ## Callable(ordre) → "" ou ce qui empêche de terminer


static func a_moi(o: Dictionary) -> bool:
	return o.get("noir") is Dictionary and str(o.noir.get("ext", "")) == "moi"


## Ordre au bord de la route : voiture du joueur (« moi ») ou automobiliste dépanné (« dep », js/63) ; ni enregistré, ni dans la cour.
static func sur_route(o: Dictionary) -> bool:
	return o.get("noir") is Dictionary and str(o.noir.get("ext", "")) != ""


## Ouvre un ordre sur une voiture déjà là, où elle est : celle du joueur (ni client, ni paie), ou `v` avec les termes `noir`.
func ouvrir_a_moi(zone: String, ids: Array, nom: String, mdl: String, km: float, v: Voiture = null, noir := {"ext": "moi", "prix": 0.0}, client := "Vous") -> Dictionary:
	var ctx := _contexte(zone)
	ctx.employeur = {"id": "noir", "zone": zone, "niveauxAutorises": 10}
	for k: String in ["pm", "nm", "accepte"]:
		ctx.erase(k)
	var o := ReglesAtelier.creer_ordre(ctx, {"travaux": ids, "mdl": mdl, "client": client, "rend": false, "km": km}, _rng)
	if o.is_empty():
		return {}
	o.noir = noir.merged({"zone": zone})
	o.nom = nom
	o.etat = "travail"
	ordres.append(o)
	_scene[o.id] = {"voiture": v if v else jeu.voiture, "client": null, "conducteur": null}
	PointsAtelier.points_de_voiture(self, o, _scene[o.id].voiture)
	_brancher_gestes(o)
	return o


## Ferme cet ordre et rend la voiture entière : ce qui était démonté sans pièce neuve est remis en place.
func fermer_a_moi(o: Dictionary, v: Voiture = jeu.voiture) -> void:
	for g: GestesTravail in familles_de(o):
		g.arreter()
	_gestes.erase(o.id)
	jeu.interactions.retirer_par_nom("atelier:%s:" % o.id)
	for i in range(inventaire.objets.size() - 1, -1, -1):
		var it: Dictionary = inventaire.objets[i]
		if it.k == "usagee" and str(it.get("job", "")) == str(o.id) and (o.rem as Dictionary).has(it.id):
			inventaire.retirer(i)
	_scene.erase(o.id)
	ordres.erase(o)
	if v == null or not is_instance_valid(v):
		return
	var p := pont_de(v)
	if p and p.voiture == v:
		poser_au_sol(p)
		p.voiture = null
	var c := v.carrosserie
	for motif: String in ["PointAtelier_*", "Point_*"]:
		for n in c.find_children(motif, "Node3D", true, false):
			n.queue_free()
	for r: Node3D in c.roues:
		r.visible = true
	c.bouchon_vidange.visible = not bool(c.modele.car.get("ev", false))
	c.bouchon_remplissage.visible = c.bouchon_vidange.visible
	c.filtre_ancien.visible = c.bouchon_vidange.visible and not c.filtre_neuf.visible


## Un client au noir pose sa voiture sur un emplacement libre de la cour (sans comptoir : le travail commence tout de suite).
## `noir` : {zone, mod: [marque, modèle, kind, id], color, client, taux, prix, req, service} ; `options` : {tpl} | {symp} | {travaux}.
func client_noir(noir: Dictionary, options: Dictionary) -> Dictionary:
	var zone := str(noir.get("zone", "cour"))
	var g: GarageAtelier = garages.get(zone)
	if g == null:
		return {}
	var libres := ponts_libres(zone).filter(func(i: int) -> bool: return i < int(noir.get("libres", g.ponts.size())))
	if libres.is_empty():
		return {}
	var ctx := _contexte(zone)
	ctx.employeur = {"id": "noir", "zone": zone, "niveauxAutorises": 10}
	ctx.taux = float(noir.get("taux", Catalogues.taux_horaire("garage1")))
	ctx.erase("pm")
	ctx.erase("nm")
	ctx.erase("accepte")
	var o := options.duplicate()
	o["rend"] = false
	o["client"] = str(noir.get("client", "Un client"))
	if noir.get("mod") is Array:
		o["mdl"] = str(noir.mod[3])
	var ordre := ReglesAtelier.creer_ordre(ctx, o, _rng)
	if ordre.is_empty():
		return {}
	ordre["noir"] = noir.duplicate(true)
	ordre["etat"] = "travail"
	ordre["pont"] = int(libres[0])
	if noir.has("color"):
		ordre["couleur"] = int(noir.color)
	ordres.append(ordre)
	var p: PontElevateur = g.ponts[int(libres[0])]
	var v := jeu.ajouter_voiture(Color.hex((int(ordre.couleur) << 8) | 0xff), p.global_position, p.global_rotation.y, str(ordre.get("mdl", "")))
	v.name = "VoitureNoir_" + str(ordre.id)
	_modele(v, ordre)
	_scene[ordre.id] = {"voiture": v, "client": null, "conducteur": null}
	PointsAtelier.points_de_voiture(self, ordre, v)
	_brancher_gestes(ordre)
	Partie.emettre("atelier:client_arrive", {"ordre": ordre})
	_rappel_valise(ordre)
	return ordre


## Plus un pont libre, mais une voiture finie est en train d'en quitter un : le suivant patiente quelques secondes.
func pont_se_libere(zone: String) -> bool:
	return garages.has(zone) and ponts_libres(zone).is_empty() and ordres.any(func(o: Dictionary) -> bool:
		var v := voiture_de(o) if o.get("etat", "") == "depart" and str(o.zone) == zone else null
		return v != null and (garages[zone] as GarageAtelier).ponts.any(func(p: PontElevateur) -> bool:
			return (v.global_position * Vector3(1, 0, 1)).distance_to(p.global_position * Vector3(1, 0, 1)) < LONGUEUR_PONT))


# ═══════════ Voitures de l'équipe d'un garage à soi (js/60 spawnFor, js/41 doneStaff) ═══════════

const LONGUEUR_PONT := 4.8      ## m : deux voitures l'une derrière l'autre

## Ponts sans voiture d'un garage (indices).
func ponts_libres(zone: String) -> Array:
	var g: GarageAtelier = garages.get(zone)
	if g == null:
		return []
	var l := []
	for i in g.ponts.size():
		var p := g.ponts[i]
		var prise := false
		for o: Dictionary in ordres:
			if str(o.zone) != zone:
				continue
			var v := voiture_de(o)
			# celle qui repart garde sa place tant qu'elle n'a pas dégagé : une autre, posée dessus, la poussait
			var pres := LONGUEUR_PONT if o.get("etat", "") == "depart" else 2.6
			if v and (p.voiture == v or (v.global_position * Vector3(1, 0, 1)).distance_to(p.global_position * Vector3(1, 0, 1)) < pres):
				prise = true
		if not prise and p.voiture_en_place() == null:
			l.append(i)
	return l


## Un client de l'équipe : sa voiture est posée directement sur un pont libre (les salariés l'ont accueilli). `equipe` :
## {niveaux: Callable(comp) → int, niv_max: int, accepte: Callable(ordre) → bool, facultatif}. Renvoie {} si aucun pont n'est libre, si aucun
## travail ne convient, ou si l'équipe n'accepte pas celui-là.
func client_equipe(zone: String, options: Dictionary, equipe: Dictionary) -> Dictionary:
	var g: GarageAtelier = garages.get(zone)
	var libres := ponts_libres(zone)
	if g == null or libres.is_empty():
		return {}
	var i_pont: int = equipe.get("pont", -1)      # pont choisi par l'équipe (pas celui où se trouve le joueur)
	if not libres.has(i_pont):
		i_pont = int(libres[0])
	var ctx := _contexte(zone)
	ctx.employeur = {"id": "staff", "zone": zone, "niveauxAutorises": int(equipe.get("niv_max", 3))}
	ctx.niveaux = equipe.niveaux
	ctx.rendues = 99
	ctx.vidange_vue = true
	var o := options.duplicate()
	o["rend"] = false
	var ordre := ReglesAtelier.creer_ordre(ctx, o, _rng)
	if ordre.is_empty() or equipe.has("accepte") and not bool(equipe.accepte.call(ordre)):
		return {}
	ordre["staff"] = true
	ordre["etat"] = "equipe"
	ordre["pont"] = i_pont
	ordres.append(ordre)
	var p: PontElevateur = g.ponts[i_pont]
	var v := jeu.ajouter_voiture(Color.hex((int(ordre.couleur) << 8) | 0xff), p.global_position, p.global_rotation.y, str(ordre.get("mdl", "")))
	v.name = "VoitureEquipe_" + str(ordre.id)
	v.verrouillee = true
	_modele(v, ordre)
	_scene[ordre.id] = {"voiture": v, "client": null, "conducteur": null}
	Partie.emettre("atelier:client_arrive", {"ordre": ordre})
	return ordre


## Un client laisse sa voiture dans la cour d'un garage à soi et la clé au comptoir (Depots) ; {} s'il n'y a pas de place, ou rien à la portée
## du joueur (niveau, outils). Il arrive par la rue si le joueur peut le voir.
func deposer(zone: String, options := {}) -> Dictionary:
	var g: GarageAtelier = garages.get(zone)
	var place := g.place_libre(jeu.voitures) if g else -1
	if place < 0 or not patron_de.is_valid():
		return {}
	var patron_: Dictionary = patron_de.call(zone)
	var ordre := {}
	for essai_ in 12:
		var ctx := _contexte(zone)
		ctx.employeur = patron_
		ctx.rendues = maxi(3, int(stats.rendues))
		ctx.vidange_vue = true
		ordre = ReglesAtelier.creer_ordre(ctx, options.duplicate(), _rng)
		if ordre.is_empty():
			return {}
		var utiles: Array = (ordre.ordre as Array) + ([ordre.symp.c] if ordre.get("symp") is Dictionary else [])
		ordre.depot = {"jour": Partie.jour}
		if utiles.all(func(id: String) -> bool: return peut_faire(id, ordre) and outil_ok(str(Catalogues.piece(id).outil), ordre)):
			break
		ordre = {}
	if ordre.is_empty():
		return {}
	ordre.etat = "depot"
	ordre.rend = false
	ordre.promis = 1.0e9            # pas de délai : la voiture attend qu'on ait le temps
	ordres.append(ordre)
	var p: Vector3 = g.places[place][0]
	var cap: float = g.places[place][1]
	var ici := jeu.voiture_conduite.global_position if jeu.mode == "volant" and jeu.voiture_conduite else jeu.pieton.global_position
	var vu := ici.distance_to(p) < 120.0
	var chemin: Array[Vector3] = g.chemin_arrivee.call(place)
	var v := jeu.ajouter_voiture(Color.hex((int(ordre.couleur) << 8) | 0xff), chemin[0] if vu else p, g.cap_arrivee if vu else cap, str(ordre.get("mdl", "")))
	v.name = "VoitureDeposee_" + str(ordre.id)
	v.verrouillee = true
	_modele(v, ordre)
	_scene[ordre.id] = {"voiture": v, "client": null, "conducteur": null}
	PointsAtelier.points_de_voiture(self, ordre, v)
	Partie.emettre("atelier:client_arrive", {"ordre": ordre})
	_rappel_valise(ordre)
	if vu:
		var conducteur := ConducteurAuto.new()
		conducteur.name = "Conducteur_" + str(ordre.id)
		add_child(conducteur)
		_scene[ordre.id].conducteur = conducteur
		conducteur.demarrer(v, chemin.slice(1), cap)
		conducteur.termine.connect(_depose.bind(ordre), CONNECT_ONE_SHOT)
	return ordre


## La voiture déposée est garée : son conducteur est reparti à pied.
func _depose(o: Dictionary) -> void:
	var s: Dictionary = _scene.get(o.id, {})
	if s.get("conducteur"):
		(s.conducteur as Node).queue_free()
		s.conducteur = null


## Garage où se trouve le joueur : dans sa cour ou ses murs, sinon le plus proche par son comptoir (à moins de 60 m), ou "".
func garage_ici() -> String:
	var ici := jeu.voiture_conduite.global_position if jeu.mode == "volant" and jeu.voiture_conduite else jeu.pieton.global_position
	var pres := ""
	var dmin := 60.0
	for id: String in garages:
		var g: GarageAtelier = garages[id]
		var z := Monde.zone(id)
		if g.dans_la_cour(ici) or not z.is_empty() and absf(ici.x - float(z.x)) < float(z.w) * 0.5 and absf(ici.z - float(z.z)) < float(z.d) * 0.5:
			return id
		if g.comptoir and g.comptoir.global_position.distance_to(ici) < dmin:
			dmin = g.comptoir.global_position.distance_to(ici)
			pres = id
	return pres


## Voiture déposée dans un garage où le joueur n'est pas en ce moment : ni fiche ni aide, il s'en occupera sur place.
func depot_loin(o: Dictionary) -> bool:
	if not o.has("depot"):
		return false
	var v := voiture_de(o)
	if v and (v == jeu.voiture_conduite or v.global_position.distance_to(jeu.pieton.global_position) < 6.0):
		return false
	return garage_ici() != str(o.zone)


## Pont de la voiture d'un ordre de l'équipe (ou null).
func pont_equipe(o: Dictionary) -> PontElevateur:
	var g: GarageAtelier = garages.get(str(o.zone))
	if g == null or int(o.get("pont", -1)) < 0 or int(o.pont) >= g.ponts.size():
		return null
	return g.ponts[int(o.pont)]


## Lève ou baisse le pont d'une voiture de l'équipe (sans animation quand personne ne regarde).
func pont_equipe_lever(o: Dictionary, haut: bool, instantane := false) -> void:
	var p := pont_equipe(o)
	var v := voiture_de(o)
	if p == null or v == null:
		return
	if instantane:
		p.regler_hauteur(PontElevateur.HAUT if haut else 0.0, v)
		if not haut:
			v.hauteur_imposee = NAN
	elif haut:
		p.lever()
	else:
		p.baisser()
	o.st.lifted = 1 if haut else 0
	o.pont_haut = haut   # position voulue : une partie enregistrée pendant la montée reprend pont levé


## Voiture rendue par un salarié (js/41 doneStaff) : la facture entre au compte du garage (par l'événement
## atelier:voiture_equipe, que la carrière encaisse), la réputation bouge de (note − 3) × 0,8.
func rendre_equipe(o: Dictionary, emp_id: String) -> Dictionary:
	var ev := evaluer(o)
	var job := {"id": o.id, "client": o.client, "voiture": nom_voiture(o), "plaque": o.plaque, "km": o.km,
		"travaux": (o.done as Dictionary).keys(), "symptome": o.symp.txt if o.get("symp") is Dictionary else null,
		"facture": ev.facture, "pieces": ev.pieces, "mainOeuvre": ev.mainOeuvre, "note": ev.note, "competences": ev.comp,
		"employeur": "staff", "jour": Partie.jour, "zone": o.zone, "heure": Partie.heure_texte(), "resolu": not ev.nonResolu,
		"staff": true, "emp": emp_id, "pay": 0.0, "garantie": o.get("garantie") is Dictionary, "suivi": suivi_de(o, ev)}
	var dr := ReglesAtelier.r2((float(ev.note) - 3.0) * 0.8)
	reputation = clampf(ReglesAtelier.r2(reputation + dr), 0.0, 100.0)
	job["rep"] = dr
	o.st.capot = 0
	o.st.av = 0
	o.st.ar = 0
	pont_equipe_lever(o, false, true)
	_faire_partir(o)
	Partie.emettre("atelier:voiture_equipe", job)
	return job


## Un client de l'équipe reprend sa voiture (trop d'attente) : elle repart sans facture.
func retirer_equipe(o: Dictionary) -> void:
	o.st.capot = 0
	o.st.av = 0
	o.st.ar = 0
	pont_equipe_lever(o, false, true)
	_faire_partir(o)


## Un client apporte un travail précis : l'employeur commande ce qui manque au stock (livraison demain 9 h, js/59 jobNew).
func _commande_employeur(o: Dictionary) -> void:
	if o.type != "travaux" or employeur().get("net", false):
		return
	var ids: Array = (o.ordre as Array).filter(func(id: String) -> bool: return not o.parts[id].has("na"))
	var r := stock.commander_manquantes(str(o.zone), ids, "emp", t_abs())
	if r.get("ord") is Dictionary:
		var noms: Array = (r.manque as Array).map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower())
		Interface.notifier("%s commande %s : livraison %s. %s attend." % [StockAtelier.nom_lieu(str(o.zone)), ", ".join(noms),
			StockAtelier.texte_echeance(int(r.ord.due), t_abs()), o.client], "info")


## Point de la cour, côté garage, à hauteur d'une voiture : le client y passe à pied.
func _bord_de_cour(g: GarageAtelier, p: Vector3) -> Vector3:
	var c := g.cour
	var q := Vector2(g.attente_client.x, g.attente_client.z)
	var bord := q.clamp(c.position, c.end)          # le bord de la cour le plus près de la salle d'attente
	var dedans := (c.get_center() - bord).sign() * 0.5
	if absf(q.x - bord.x) > absf(q.y - bord.y):       # porte à l'est ou à l'ouest
		return Vector3(bord.x + dedans.x, 0, clampf(p.z, c.position.y + 0.5, c.end.y - 0.5))
	return Vector3(clampf(p.x - 0.5, c.position.x + 0.5, c.end.x - 0.5), 0, bord.y + dedans.y)


## La voiture du client prend le modèle du catalogue (physique et dimensions, lot conduite) avant qu'on y pose les points.
func _modele(v: Voiture, o: Dictionary) -> void:
	if not str(o.get("mdl", "")) in ["", v.modele_id]:
		v.changer_modele(str(o.mdl))
	v.nom_affiche = "%s de %s" % [nom_voiture(o), o.client]
	if str(o.get("plaque", "")) != "":
		v.immatriculer(str(o.plaque))


func demande_dite(o: Dictionary) -> String:
	var t := demande(o)
	return t if t.trim_suffix(" »").right(1) in [".", "?", "!", "…"] else t + "."


func demande(o: Dictionary) -> String:
	return "« %s »" % o.symp.txt if o.get("symp") is Dictionary else str(o.nom)


func _client_descend(o: Dictionary) -> void:
	if not _scene.has(o.id):
		return
	var s: Dictionary = _scene[o.id]
	if s.conducteur:
		s.conducteur.queue_free()
		s.conducteur = null
	var v: Voiture = s.voiture
	var cl := Personnage.new()
	cl.name = "Client_" + str(o.id)
	cl.habiller(ApparencePersonnage.de_client(str(o.client), str(o.get("plaque", ""))))
	add_child(cl)
	s.client = cl
	cl.global_position = v.global_position + v.global_transform.basis.x * 1.3
	cl.vitesse = PAS_CLIENT
	var g := garage_de(o)
	var a_pied: Array[Vector3] = [_bord_de_cour(g, v.global_position)]
	a_pied.append_array(g.entree_client if not g.entree_client.is_empty() else [g.attente_client])
	a_pied.append(g.place_client)
	cl.aller(a_pied, g.comptoir.global_position)
	o.etat = "accueil"


## Le joueur accepte le travail au comptoir (le client lui confie ses clés).
func accepter(o: Dictionary = {}) -> void:
	if o.is_empty():
		for x: Dictionary in ordres:
			if x.get("etat", "") == "accueil":
				o = x
				break
	if o.is_empty():
		o = ordre_courant()
	if o.is_empty():
		return
	if mandataire.is_valid():
		mandataire.call("accepter", o.id, "")
		return
	prendre_en_charge(o)
	if o.get("etat", "") == "depot":
		if _scene.get(o.id, {}).get("conducteur"):
			return                      # il se gare encore
		confier(o)
		jeu.bruitages.jouer("fait")
		Partie.emettre("atelier:travail_accepte", {"client": o.client, "travail": o.nom, "ordre": o})
		Interface.notifier("Clé prise : %s de %s. Rien ne presse. Demande : %s" % [nom_voiture(o), o.client, demande_dite(o)], "info")
		return
	confier(o)
	jeu.bruitages.jouer("fait")
	Partie.emettre("atelier:travail_accepte", {"client": o.client, "travail": o.nom, "ordre": o})


## La première fois de chaque travail, le retard ne compte pas : on apprend (écart voulu avec le web, PARITE.md). Le web compte le délai
## depuis l'arrivée du client : quatre pneus faits pour la première fois dépassent toujours les 180 min promises.
func sans_delai(o: Dictionary) -> bool:
	return not o.has("noir") and not o.has("staff") and EtapeSuivante.nouveau(self, o)


## À la prise en charge, et pour une panne quand sa cause est connue. Chez l'invité, c'est l'hôte qui décide.
func _premiere_fois(o: Dictionary) -> void:
	if not mandataire.is_valid() and sans_delai(o):
		o.promis = 1.0e9
		o.premiere = true


## Le délai court à partir de la prise en charge : tant que le client attend à l'accueil, l'heure promise recule avec lui (écart voulu
## avec js/41, qui compte depuis son arrivée. PARITE.md).
func promesse(o: Dictionary) -> float:
	return float(o.promis) + (maxf(0.0, t_ouvert() - float(o.ot0)) if o.get("etat", "") in ["arrivee", "accueil"] else 0.0)


## Le client a donné ses clés : gestes, portières, et il va attendre dans la cour.
func confier(o: Dictionary) -> void:
	if not mandataire.is_valid():
		o.promis = promesse(o)
	o.etat = "travail"
	_premiere_fois(o)
	var v := voiture_de(o)
	if v:
		v.verrouillee = false
	_brancher_gestes(o)
	var cl: Personnage = _scene[o.id].client if _scene.has(o.id) else null
	if cl:
		var g := garage_de(o)
		var a_pied := g.passage_attente.duplicate()
		a_pied.append(_place_attente(o))
		cl.aller(a_pied, g.cour.get_center().x * Vector3.RIGHT + Vector3(0, 1.0, g.cour.get_center().y))


## Crée les gestes détaillés de l'ordre : une instance par famille qui prend en charge au moins une pièce de l'ordre
## (chaque voiture a les siennes : deux voitures aux freins se font en même temps). Renvoie la première.
func _brancher_gestes(o: Dictionary) -> GestesTravail:
	if not gestes_detailles or voiture_de(o) == null:
		return gestes_de(o)
	var liste: Array = _gestes.get(o.id, [])
	var prises_ailleurs := []
	var boutons: Dictionary = o.get("boutons", {})
	for g: GestesTravail in liste:
		g.completer()
		prises_ailleurs.append_array((g.get_script() as GDScript).call("pieces_prises"))
	for f: GDScript in familles_gestes:
		var prises: Array = f.call("pieces_prises")
		if not prises.any(func(id: String) -> bool: return Diagnostic.a_changer(o, id) and not boutons.has(id) and not prises_ailleurs.has(id)):
			continue
		if liste.any(func(g: GestesTravail) -> bool: return g.get_script() == f):
			continue
		var g: GestesTravail = f.new()
		g.atelier = self
		g.ordre = o
		g.voiture = voiture_de(o)
		add_child(g)
		g.commencer()
		liste.append(g)
		prises_ailleurs.append_array(prises)
	if not liste.is_empty():
		_gestes[o.id] = liste
	return gestes_de(o)


## Gestes détaillés ou boutons des panneaux (réglage du joueur). Une voiture déjà entamée à la main se termine à la main.
func regler_gestes(oui: bool) -> void:
	gestes_detailles = oui
	for o: Dictionary in ordres:
		if o.get("etat", "") != "travail":
			continue
		if oui:
			_brancher_gestes(o)
		elif familles_de(o).all(func(g: GestesTravail) -> bool: return g.intact()):
			for g: GestesTravail in familles_de(o):
				g.arreter()
			_gestes.erase(o.id)


## Pièces de l'ordre faites par des gestes détaillés (les boutons du panneau ne les proposent pas).
func pieces_par_gestes(o: Dictionary) -> Array:
	var l := []
	var boutons: Dictionary = o.get("boutons", {})
	for g: GestesTravail in familles_de(o):
		l.append_array(((g.get_script() as GDScript).call("pieces_prises") as Array).filter(func(id: String) -> bool: return not boutons.has(id) and g.prend(id)))
	return l


## Pièces neuves que les gestes ont déjà prises (inutile de les reprendre à l'étagère).
func pieces_fournies(o: Dictionary) -> Array:
	var l := []
	for g: GestesTravail in familles_de(o):
		l.append_array(g.pieces_fournies())
	return l


func piece_posee(o: Dictionary, id: String) -> void:
	_premier_geste(o)
	Partie.emettre("atelier:piece_posee", {"ordre": o, "piece": id})


## Début du travail du joueur sur cette voiture, en minutes d'ouverture (js/65 first : temps de travail du registre).
func _premier_geste(o: Dictionary) -> void:
	prendre_en_charge(o)
	if not o.has("staff") and not o.has("t1"):
		o.t1 = t_ouvert()


## Ce que le registre des voitures rendues retient (js/41 suiviOf) : séjour, retard, erreurs, coût d'achat des pièces posées
## (une pièce de réemploi ne coûte rien), pièces à refaire en cas de retour sous garantie.
func suivi_de(o: Dictionary, ev: Dictionary) -> Dictionary:
	var achat := 0.0
	for id: String in o.done:
		if not (o.get("reemp", {}) as Dictionary).has(id):
			achat += PiecesAuto.prix(str(o.mdl), id)
	var besoin: Array = (ev.manque as Array).duplicate()
	if ev.nonResolu and o.get("symp") is Dictionary:
		besoin.append(str(o.symp.c))
	return {"mdl": o.mdl, "an": o.get("an"), "couleur": o.couleur, "type": o.type, "nom": o.nom, "ot0": float(o.ot0), "fin": t_ouvert(),
		"t1": float(o.get("t1", o.ot0)), "travail": int(o.get("travail_min", 0)), "retard": maxf(0.0, t_ouvert() - float(o.promis)),
		"manque": (ev.manque as Array).duplicate(), "inut": (ev.inut as Array).duplicate(), "besoin": besoin, "achat": ReglesAtelier.r2(achat),
		"err": o.get("errK"), "garantie": o.garantie.rec if o.get("garantie") is Dictionary else null, "acc": o.get("acc")}


## Une pièce usagée déposée part dans l'inventaire (js/41 doDep).
func deposer_usagee(o: Dictionary, id: String) -> bool:
	var savait := Diagnostic.trouvee(o)
	o.rem[id] = 1
	o.insp[id] = 1
	if not savait and Diagnostic.trouvee(o):
		_premiere_fois(o)
	return inventaire.ajouter({"k": "usagee", "id": id, "u": int(o.parts[id].u), "job": o.id, "pv": PiecesAuto.prix(str(o.mdl), id),
		"car": nom_voiture(o), "rend": true if o.get("rend", false) else null})


# ═══════════ Rendre la voiture ═══════════

## Ce qui empêche de rendre la voiture (js/41 blocage), plus les règles du jeu en 3D : voiture dans la cour, joueur descendu.
func blocage(o: Dictionary) -> Array:
	var l := []
	if int(o.st.capot) == 1:
		l.append("le capot est ouvert")
	if int(o.st.av) == 1 or int(o.st.ar) == 1:
		l.append("des roues sont déposées")
	var v := voiture_de(o)
	var p := pont_de(v)
	if p and p.voiture == v and p.hauteur > 0.0:
		l.append("le pont est levé")
	var rem: Array = (o.rem as Dictionary).keys()
	if not rem.is_empty():
		l.append("une pièce est démontée (%s)" % ", ".join(rem.map(func(id: String) -> String: return PiecesAuto.nom(str(o.mdl), id).to_lower())))
	for g: GestesTravail in familles_de(o):
		l.append_array(g.blocage())
	return l


## Texte d'un geste, dit avec les mots du lieu : pont et étagère au garage, chandelles et coffre ailleurs.
func mots(o: Dictionary, texte: String) -> String:
	var g := garage_de(o) if not o.is_empty() else null
	return MotsChandelles.dire(texte) if g != null and g.etagere == null else texte


## Même chose pour un point visé (« vidange:j1:bouchon ») : son ordre est dans son nom.
func mots_du_point(nom: String, texte: String) -> String:
	var id := nom.get_slice(":", 1)
	for o: Dictionary in ordres:
		if str(o.id) == id:
			return mots(o, texte)
	return texte


func pret_a_rendre(o: Dictionary) -> String:
	if o.get("etat", "") != "travail":
		return "Le travail n'a pas commencé."
	var b := blocage(o)
	if not b.is_empty():
		return mots(o, "Avant de rendre la voiture : %s." % " ; ".join(b))
	if sur_route(o) and not a_moi(o) and not (o.ordre as Array).all(func(id: String) -> bool: return o.done.has(id)):
		return "La réparation n'est pas terminée."
	var v := voiture_de(o)
	if v and not a_moi(o) and not garage_de(o).dans_la_cour(v.global_position):
		return "Ramenez la voiture dans la cour du garage."
	if v and v.pilote:
		return "Descendez de la voiture du client."
	return ""


## Ce qui reste à faire (gestes, pièces demandées) : affiché au comptoir et dans la fiche.
func manque(o: Dictionary = {}) -> String:
	if o.is_empty():
		o = ordre_courant()
	if o.is_empty():
		return ""
	for g: GestesTravail in familles_de(o):
		if g.manque() != "":
			return mots(o, g.manque())
	if not Diagnostic.trouvee(o):
		return "Cherchez la cause de la panne : valise, inspections, essai sur route."
	var restants := Diagnostic.a_remplacer(o).filter(func(id: String) -> bool: return not o.done.has(id))
	if not restants.is_empty():
		return "Reste à remplacer : %s." % ", ".join(restants.map(func(id: String) -> String: return PiecesAuto.nom(str(o.mdl), id).to_lower()))
	return pret_a_rendre(o)


func evaluer(o: Dictionary) -> Dictionary:
	var malus := 0.0
	var remarques := []
	for g: GestesTravail in familles_de(o):
		malus += g.malus()
		remarques.append_array(g.remarques())
	var ctx := {"ot": t_ouvert(), "malus": malus,
		"pieces_rendues": func(id: String) -> bool: return id == "huile" or inventaire.trouver("usagee", id, str(o.id)) >= 0}
	var ev := ReglesAtelier.evaluer(o, ctx)
	ev["remarques"] = remarques
	return ev


## Rend la voiture (js/41 done) : facture, paie, réputation, expérience ; le client repart avec sa voiture.
func rendre(o: Dictionary = {}) -> Dictionary:
	if o.is_empty():
		for x: Dictionary in ordres:
			if x.get("etat", "") == "travail" and pret_a_rendre(x) == "":
				o = x
				break
	if o.is_empty() or o.get("etat", "") != "travail":
		return {}
	if a_moi(o):
		fin_moi.call(o)
		return {}
	if mandataire.is_valid():
		mandataire.call("rendre", o.id, "")
		return {}
	if not o.has("noir") and au_comptoir.is_valid():
		au_comptoir.call(o)   # le client relit la facture
	var em := employeur_de(o)
	var compte := str(o.zone) if o.has("depot") else ""      # la facture va au garage qui a reçu la voiture
	var ev := evaluer(o)
	var job := {"id": o.id, "client": o.client, "voiture": nom_voiture(o), "plaque": o.plaque, "km": o.km,
		"travaux": (o.done as Dictionary).keys(), "symptome": o.symp.txt if o.get("symp") is Dictionary else null,
		"facture": ev.facture, "pieces": ev.pieces, "mainOeuvre": ev.mainOeuvre, "main_oeuvre": ev.mainOeuvre, "note": ev.note,
		"competences": ev.comp, "employeur": em.get("id"), "jour": Partie.jour, "zone": o.zone, "heure": Partie.heure_texte(),
		"resolu": not ev.nonResolu, "lignes": ev.lignes, "remarques": ev.remarques, "taux": o.taux, "minutes": ev.minutes,
		"garantie": o.get("garantie") is Dictionary, "suivi": suivi_de(o, ev)}
	var noir: Variant = o.get("noir")
	if noir is Dictionary:   # noir : prix convenu en liquide, sans facture d'employeur ni remboursement de pièces (js/41 done)
		job.noir = true
		job.facture = float(noir.get("prix", 0.0))
		job.mainOeuvre = 0.0
		job.main_oeuvre = 0.0
		job.pieces = 0.0
		job.service = bool(noir.get("service", false))
		job.ext = str(noir.get("ext", ""))
		job.employeur = "noir"
	var paie_ := (float(paie_noir.call(o, ev)) if paie_noir.is_valid() else 0.0) if noir is Dictionary else ReglesAtelier.paie(job, em)
	var tip := (maxf(2.0, ReglesAtelier.rond(paie_ * 0.1)) if int(ev.note) == 5 and paie_ > 0.0 else 0.0) if noir is Dictionary else ReglesAtelier.pourboire(int(ev.note), paie_)
	var a_son_compte: bool = em.get("net", false)
	var rembourse := 0.0 if a_son_compte or noir is Dictionary else float(o.avance)
	if o.has("depot"):
		job.depot = true
		if float(o.avance) > 0.0 and compte != "" and employeur().get("zone") != o.zone:      # pièces payées de votre poche : le garage vous les rembourse
			mouvement(-float(o.avance), "Pièces avancées : %s" % nom_voiture(o), compte)
			Partie.gagner(float(o.avance))
	job["pay"] = ReglesAtelier.r2(paie_ + tip)
	job["part"] = paie_
	job["pourboire"] = tip
	job["avance"] = rembourse
	job["partPct"] = null if a_son_compte or noir is Dictionary or float(em.get("part", 0.0)) <= 0.0 else int(ReglesAtelier.rond(float(em.part) * 100.0))
	var dr := ReglesAtelier.delta_reputation(int(ev.note))
	reputation = clampf(ReglesAtelier.r2(reputation + dr), 0.0, 100.0)
	job["rep"] = dr
	for k: String in ev.comp:
		ajouter_xp(k, float(ev.comp[k]))
	var total := ReglesAtelier.r2(float(job.pay) + rembourse)
	if total > 0.0 and noir is Dictionary:
		Partie.gagner(total, ("Dépannage : %s" if sur_route(o) else "Travail au noir (liquide) : %s") % nom_voiture(o))
	elif payer_ami.is_valid():
		# rendue par l'autre joueur : la paie est à lui ; ici restent la facture d'un garage à soi et les pièces avancées
		var a_lui := float(payer_ami.call(job, em))
		total = ReglesAtelier.r2((float(job.pay) if a_son_compte else 0.0) + rembourse)
		if total > 0.0:
			mouvement(total, "Voiture rendue : %s" % nom_voiture(o), compte)
		if a_son_compte and a_lui > 0.0:
			mouvement(-a_lui, "Paie de l'équipier : %s" % nom_voiture(o), compte)
			total = ReglesAtelier.r2(total - a_lui)
	elif total > 0.0:
		mouvement(total, "Voiture rendue : %s" % nom_voiture(o), compte)
	stats.rendues = int(stats.rendues) + 1
	(stats.get_or_add("faits", {}) as Dictionary).merge(o.done)      # travaux déjà faits une fois (EtapeSuivante.nouveau) ; à deux, à celui qui rend la voiture
	if o.get("symp") is Dictionary:
		stats.pannes = int(stats.get("pannes", 0)) + 1
	stats.note = int(stats.note) + int(ev.note)
	stats.gain = ReglesAtelier.r2(float(stats.gain) + total)
	if (o.done as Dictionary).has("huile"):
		Partie.stats.vidanges = int(Partie.stats.vidanges) + 1
	hist.push_front({"jour": Partie.jour, "client": o.client, "voiture": nom_voiture(o), "facture": ev.facture, "pay": job.pay, "note": ev.note})
	while hist.size() > 15:
		hist.pop_back()
	# le client récupère ses anciennes pièces
	if o.get("rend", false):
		for i in range(inventaire.objets.size() - 1, -1, -1):
			var it: Dictionary = inventaire.objets[i]
			if it.k == "usagee" and str(it.get("job", "")) == str(o.id):
				inventaire.retirer(i)
	prochain[str(o.zone)] = maxf(float(prochain.get(o.zone, 0.0)), t_abs() + 4 + _rng.randi() % 7)
	jeu.bruitages.jouer("caisse")
	_faire_partir(o)
	if not o.has("noir") and apres_rendu.is_valid():
		apres_rendu.call(o, job, ev)
	travail_rendu.emit(job)
	Partie.emettre("atelier:voiture_rendue", job)
	Sauvegarde.sauvegarder()
	return job


## Le client reprend sa voiture et s'en va (rendue, ou reprise faute d'attente).
func _faire_partir(o: Dictionary) -> void:
	o.etat = "depart"
	for g: GestesTravail in familles_de(o):
		g.arreter()
	_gestes.erase(o.id)
	jeu.interactions.retirer_par_nom("atelier:%s:" % o.id)
	var s: Dictionary = _scene.get(o.id, {})
	var v: Voiture = s.get("voiture")
	if v == null:
		_fin_client(o)
		return
	v.verrouillee = true
	var cl: Personnage = s.get("client")
	if cl == null:
		_client_repart(o)
		return
	var b := v.global_transform.basis
	var g := garage_de(o)
	var a_pied: Array[Vector3] = []
	if not g.entree_client.is_empty():         # il sort par où il est entré
		a_pied.append_array(g.entree_client)
		if cl.global_position.distance_to(g.place_client) > 1.5:
			a_pied.append_array(g.passage_attente)
		a_pied.reverse()
	else:
		a_pied.append(g.attente_client)
	a_pied.append_array([_bord_de_cour(g, v.global_position), v.global_position + b.x * 1.2])
	cl.aller(a_pied, v.global_position)
	cl.arrive.connect(_client_repart.bind(o), CONNECT_ONE_SHOT)


const ATTENTE_SORTIE := 10.0       ## min : cour pleine, voiture enfermée ; au-delà, elle disparaît et libère son pont
const SORTIE_MIN := 2.0            ## min : ce que met une voiture finie à dégager son pont, à l'allure du jeu
var passe_vite := false:          ## la journée file (FinDeJournee) : une voiture finie ne roule pas, elle libère son pont après SORTIE_MIN
	set(oui):
		passe_vite = oui
		for o: Dictionary in ordres if oui else []:          # celles qui roulaient déjà vers la sortie : le temps file pour elles aussi
			if o.get("etat", "") == "depart":
				o.part_a = t_abs() + SORTIE_MIN
		if not oui:
			_partir_d_un_coup(INF)

func _partir_d_un_coup(t: float) -> void:
	for o: Dictionary in ordres.duplicate():
		if float(o.get("part_a", INF)) <= t and o.has("part_a"):
			_fin_client(o)


func _client_repart(o: Dictionary) -> void:
	var s: Dictionary = _scene.get(o.id, {})
	if passe_vite:
		o.part_a = t_abs() + SORTIE_MIN
		return
	if s.get("client"):
		(s.client as Personnage).queue_free()
		s.client = null
	var v: Voiture = s.get("voiture")
	if v == null:
		_fin_client(o)
		return
	var p := pont_de(v)
	if p and p.voiture == v:
		poser_au_sol(p)
	if not ManoeuvreAuto.mal_tournee(v, garage_de(o)):
		_prendre_la_rue(o)
		return
	var tr := []
	var depuis := t_abs()
	while tr.is_empty():
		tr = await ManoeuvreAuto.vers_la_rue(jeu, v, garage_de(o), str(o.zone))
		if tr.is_empty() and is_inside_tree():                  # la cour est pleine : il attend qu'une voiture bouge, et regarde à nouveau
			await get_tree().create_timer(2.0, false).timeout
		if not is_inside_tree() or _scene.get(o.id, {}) != s or passe_vite:
			return                     # partie fermée ou rechargée, ou la journée file : elle est partie autrement
		if tr.is_empty() and t_abs() - depuis > ATTENTE_SORTIE:
			ConducteurAuto.noter_pose("%s, aucun passage pour sortir en %d min" % [v.name, int(ATTENTE_SORTIE)])
			_fin_client(o)
			return
	var m := ManoeuvreAuto.new()
	m.name = "Recul_" + str(o.id)
	add_child(m)
	s.conducteur = m
	var bout: Array = tr[-1][0][-1]
	v.set_meta("recule_vers", Vector3(float(bout[0]) + sin(float(bout[2])) * v.physique.WB * 0.5, 0, float(bout[1]) + cos(float(bout[2])) * v.physique.WB * 0.5))
	m.demarrer(jeu, v, tr)
	m.termine.connect(func() -> void:
		m.queue_free()
		if is_instance_valid(v):
			v.remove_meta("recule_vers")
		if _scene.get(o.id, {}) == s:
			s.conducteur = null
			_prendre_la_rue(o), CONNECT_ONE_SHOT)


func _prendre_la_rue(o: Dictionary) -> void:
	var s: Dictionary = _scene[o.id]
	var v: Voiture = s.voiture
	var conducteur := ConducteurAuto.new()
	conducteur.name = "Conducteur_" + str(o.id)
	add_child(conducteur)
	s.conducteur = conducteur
	var chemin: Array[Vector3] = garage_de(o).chemin_depart.call(v.global_position)
	conducteur.vitesse_finale = 30.0
	conducteur.demarrer(v, chemin)
	conducteur.termine.connect(_fin_client.bind(o), CONNECT_ONE_SHOT)


func _fin_client(o: Dictionary) -> void:
	var s: Dictionary = _scene.get(o.id, {})
	if s.get("conducteur"):
		(s.conducteur as Node).queue_free()
	if s.get("client"):
		(s.client as Node).queue_free()
	if s.get("voiture"):
		var v: Voiture = s.voiture
		var p := pont_de(v)
		if p and p.voiture == v:
			poser_au_sol(p)
		jeu.retirer_voiture(v)
	_scene.erase(o.id)
	ordres.erase(o)


func _raison_baisser(p: PontElevateur) -> String:
	for o: Dictionary in ordres:
		var v := voiture_de(o)
		if v == null or p.voiture != v:
			continue
		if o.has("staff"):
			return ""                    # l'équipe suit son plan : ses pièces marquées déposées (`rem`) sont déjà remplacées
		if int(o.st.av) == 1 or int(o.st.ar) == 1:
			return "Remontez d'abord les roues."
		for id: String in o.rem:
			var z := str(Catalogues.piece(id).zone)
			if z == "dessous" or z == "roue":
				return "Une pièce est démontée sous la voiture."
		for g: GestesTravail in familles_de(o):
			if g.raison_baisser() != "":
				return g.raison_baisser()
	return ""


# ═══════════ Chaque image, chaque minute ═══════════

## Joue les minutes passées depuis le dernier appel (js/40 : un long travail ou une nuit les joue toutes).
func avancer() -> void:
	var t := t_abs()
	if _derniere_minute < 0.0 or t < _derniere_minute:
		_derniere_minute = t
		_minute()
	else:
		_derniere_minute = Partie.rejouer(_derniere_minute, t, _minute)


var _modeles_vus := 0             ## modèles dont on connaît déjà les pièces (PiecesAuto.applique) : un par image au début de la partie

func _process(delta: float) -> void:
	avancer()
	if _modeles_vus < Catalogues.voitures().size():
		for p: Dictionary in Catalogues.pieces():
			PiecesAuto.applique(str(Catalogues.voitures()[_modeles_vus].id), p.id)
		_modeles_vus += 1
	if Input.is_action_just_pressed("fiche") and (jeu.mode == "pieton" or jeu.hud.interieur) and not get_tree().paused and Interface.touches_libres() and not Interface.bloque_le_jeu():
		if jeu.mode == "pieton" and PanneauxAtelier.fiche_debutant(self):      # la fiche courte des premières voitures : on la voit entière, puis courte
			fiche_entiere = not fiche_entiere
		elif jeu.mode == "pieton":
			Reglages.modifier("fiche_repliee", not Reglages.fiche_repliee)
		else:                          # en vue intérieure : l'aide complète, même en roulant
			jeu.hud.aide_entiere = not jeu.hud.aide_entiere
		_hud_t = 0.0
	for o: Dictionary in ordres:
		_visuels(o, delta)
	_hud_t -= delta
	if _hud_t <= 0.0:
		_hud_t = 0.2
		jeu.hud.regler_fiche("" if Interface.bloque_le_jeu() else PanneauxAtelier.fiche(self))   # pas de fiche sous un panneau


## Une minute de jeu (js/41 onMinute, js/59 tick) : livraisons, patience des clients, arrivées.
func _minute() -> void:
	if mandataire.is_valid():
		return                  # clients et livraisons : chez l'hôte
	if _marche >= 0.0 and t_abs() > _marche:
		for h: int in Partie.heures_passees(_marche, t_abs()):
			occasion.heure_de_marche(reputation, false, h)   # js/48 : une heure de marché pour les annonces d'occasion
	_marche = t_abs()
	for c: Dictionary in stock.livrer(t_abs()):
		var t: Array = (c.items as Dictionary).keys().map(func(id: String) -> String: return "%d × %s" % [int(c.items[id]), str(Catalogues.piece(id).nom).to_lower()])
		Interface.notifier("Livraison reçue (%s) : %s." % [StockAtelier.nom_lieu(str(c.lieu)), ", ".join(t)], "bien")
	if passe_vite:
		_partir_d_un_coup(t_abs())
	var zone := zone_travail()
	for o: Dictionary in ordres.duplicate():
		if o.get("etat", "") == "depart" or o.get("etat", "") == "arrivee" or o.has("staff") or o.has("noir") or o.has("depot"):
			continue
		if t_ouvert() - float(o.ot0) > ReglesAtelier.ABANDON:
			reputation = clampf(ReglesAtelier.r2(reputation - 2.0), 0.0, 100.0)
			Interface.notifier("%s a repris sa %s : trop d'attente. Votre réputation en souffre." % [o.client, nom_voiture(o)], "alerte")
			Partie.emettre("atelier:client_parti", {"ordre": o, "raison": "attente"})
			_faire_partir(o)
	# js/41 onMinute : quand on travaille dans un autre garage, les voitures de l'ancien repartent avec leur client
	# (sans emploi, on peut encore finir les voitures présentes ; il n'en arrive plus de nouvelles). Un emploi hors des garages
	# (préparateur, carrossier, ingénieur) est un autre emploi : sinon les clients de l'ancien attendaient pour rien et coûtaient de la réputation
	var ze := zone_emploi()
	var ailleurs := ze != "" or not str(employeur().get("id", "aucun")) in ["", "aucun"]
	for o: Dictionary in ordres.duplicate():
		if ailleurs and o.get("etat", "") != "depart" and str(o.zone) != ze and not o.has("staff") and not o.has("noir") and not o.has("depot"):
			_faire_partir(o)
	file = file.filter(func(w: Dictionary) -> bool: return str(w.get("zone", ze)) == ze)      # ceux qui patientaient chez l'ancien employeur ne suivent pas le joueur
	if ze == "":
		file.clear()
	if not arrivees_automatiques or ze == "":
		return
	# file d'attente à l'accueil : les clients patientent, repartent si l'attente dure trop
	for w: Dictionary in file.duplicate():
		var att := t_ouvert() - float(w.ot)
		if att > ReglesAtelier.PATIENCE:
			file.erase(w)
			reputation = clampf(ReglesAtelier.r2(reputation - 1.0), 0.0, 100.0)
			_annoncer(ReglesAtelier.accord(w.client, "%s est reparti(e) : trop d'attente à l'accueil.") % w.client, "attention", cle_client(w.client))
			Partie.emettre("atelier:file_perdue", {"zone": zone})
		elif att > ReglesAtelier.PATIENCE * 0.66 and not w.get("warn", false):
			w["warn"] = true
			_annoncer("%s s'impatiente à l'accueil : libérez un pont rapidement." % w.client, "attention", cle_client(w.client))
	if Partie.minute >= ReglesAtelier.FERMETURE and not file.is_empty() and not _file_nuit:
		_file_nuit = true
		Interface.notifier("Fermeture : %s demain à l'ouverture." % ("les clients en attente laissent leurs clés, ils reviendront" if file.size() > 1 else "le client en attente laisse ses clés, il reviendra"), "info")
	if not ouvert():
		return
	_file_nuit = false
	if not garages.has(zone):          # garage d'une région pas encore bâti, le joueur est loin : personne n'arrive avant lui (les voitures se garaient au Garage du Coin)
		return
	var g: GarageAtelier = garages[zone]
	var max_ := ReglesAtelier.voitures_max(g.capacite, niveau_max(), joueurs)
	if not file.is_empty() and _en_cours(zone).size() < max_ and g.place_libre(jeu.voitures) >= 0:
		if _voiture_prete({"client": file[0].client}, zone):
			var w: Dictionary = file.pop_front()
			faire_venir_client(false, {"client": w.client}, zone)
		return
	if _en_chemin == zone:
		if _voiture_prete({}, zone):
			_en_chemin = ""
			faire_venir_client(false, {}, zone)
		return
	if t_abs() < float(prochain.get(zone, 0.0)):
		return
	prochain[zone] = t_abs() + ReglesAtelier.intervalle_client(zone, Partie.minute, _rng, joueurs, float(reglages(zone).get("flux", 1.0)))
	if _en_cours(zone).size() >= max_ or g.place_libre(jeu.voitures) < 0:
		if file.size() < ReglesAtelier.FILE_MAX and int(stats.rendues) > 0:      # la toute première voiture se fait sans que d'autres s'impatientent
			var noms: Array = Catalogues.donnees("travaux").get("noms_clients", ["Dupuis"])
			var w := {"client": "%s %s" % [ReglesAtelier.CIVILITES[_rng.randi() % 5], noms[_rng.randi() % noms.size()]], "ot": t_ouvert(), "zone": zone}
			file.append(w)
			_dire_la_file(w.client)
		return
	if _voiture_prete({}, zone):
		faire_venir_client(false, {}, zone)
	else:
		_en_chemin = zone


## Un client de plus attend : dit quand la file s'allonge, puis au plus toutes les deux heures. La fiche et le comptoir la montrent toujours.
func _dire_la_file(client: String) -> void:
	var t := t_abs()
	if file.size() == 1 or file.size() > int(_file_dite[0]) or t - float(_file_dite[1]) >= 120.0 or t < float(_file_dite[1]):
		_file_dite = [file.size(), t]
		_annoncer("%s attend à l'accueil." % client if file.size() == 1 else "%d clients attendent à l'accueil." % file.size(), "info", "file")


## Les messages d'un même client se remplacent : il s'impatiente, puis arrive ou s'en va. Celui qui attendait sa place n'est plus dit.
static func cle_client(client: String) -> String:
	return "c%x" % client.hash()


## Message qui concerne tout le garage : à deux, l'autre joueur le reçoit aussi (AtelierADeux).
func _annoncer(texte: String, genre: String, cle := "") -> void:
	Interface.notifier(texte, genre, cle)
	Partie.emettre("atelier:annonce", {"texte": texte, "genre": genre, "cle": cle})


var _file_dite := [0, -1e9]      ## [clients dans la file, heure] la dernière fois qu'elle a été dite
var _file_nuit := false          ## les clients de la file ont laissé leurs clés pour la nuit : dit une fois par soir (js/41 fileNuit)
var _en_chemin := ""             ## garage dont le prochain client attend que sa voiture soit calculée


## Le modèle de la voiture qui va arriver est-il déjà calculé ? Sinon il passe devant les autres et le client arrive un instant
## plus tard : au début d'une partie, avant la fin du préchauffage, sa voiture figeait l'image un tiers de seconde.
func _voiture_prete(options: Dictionary, zone: String) -> bool:
	var prechauffage := jeu.get_node_or_null("ModuleVoitures/Prechauffage") as PrechauffageVoitures
	if prechauffage == null or prechauffage.fini:
		return true
	var hasard := _rng.state
	var numero := seq
	var ordre := ReglesAtelier.creer_ordre(_contexte(zone), _options_client(options, zone), _rng)
	_rng.state = hasard              # le même tirage servira pour de bon
	seq = numero
	if ordre.is_empty() or FabriqueVoitures.est_en_cache(str(ordre.mdl)):
		return true
	prechauffage.prioriser(str(ordre.mdl))
	return false


## La toute première voiture d'une partie vient pour une vidange.
func _options_client(options: Dictionary, zone: String) -> Dictionary:
	var o := options.duplicate()
	if o.is_empty() and int(stats.rendues) == 0 and not vidange_vue and _en_cours(zone).is_empty():
		o["tpl"] = "vidange"
	return o


func _visuels(o: Dictionary, delta: float) -> void:
	var v := voiture_de(o)
	if v == null:
		return
	o.st.lifted = 1 if leve(o) else 0
	var c := v.carrosserie
	var ouverture := move_toward(c.capot.rotation.x / -deg_to_rad(Carrosserie.OUVERTURE_CAPOT), float(o.st.capot), delta * 1.8)
	c.regler_capot(ouverture)
	c.regler_levee(int(o.st.lifted) == 1)
	if (c._baie_detaillee == null or not c._baie_detaillee.attendue) and pont_de(v) != null:
		c.preparer_mecanique()
	# la journée file : une voiture partie pendant le calcul de sa mécanique figerait l'image jusqu'à ce qu'il finisse ; il attend la reprise
	if c._baie_detaillee != null:
		c._baie_detaillee.set_process(not passe_vite)
	for i in 4:
		c.roues[i].visible = int(o.st.av if i < 2 else o.st.ar) == 0


# ═══════════ Actions du panneau (js/41 togCapot, togPont, togRoues, doInspect, doDep, doPose, doRem, doValise) ═══════════

## Accès à la zone de la pièce : "" si on peut y travailler, sinon ce qu'il faut faire (js/41 acces).
func acces(o: Dictionary, id: String) -> String:
	var p := Catalogues.piece(id)
	match str(p.zone):
		"capot":
			return "" if int(o.st.capot) == 1 else "Ouvrez le capot."
		"cabine":
			return ""
	if not leve(o):
		return "Levez le pont."
	if p.zone == "dessous":
		return ""
	if p.ax == "*":
		return "" if int(o.st.av) == 1 and int(o.st.ar) == 1 else "Déposez les quatre roues."
	return "" if int(o.st[p.ax]) == 1 else "Déposez les roues %s." % ("avant" if p.ax == "av" else "arrière")


## Raison qui interdit un geste sur cette pièce (accès, niveau, outil), ou "".
func raison_geste(o: Dictionary, id: String) -> String:
	var a := acces(o, id)
	if a != "":
		return a
	var p := Catalogues.piece(id)
	if not peut_faire(id, o):
		if niveau(str(p.comp)) >= int(p.niv):      # c'est le poste qui bloque, pas le savoir-faire
			return "Réservé à un poste plus élevé : ici, on ne vous confie pas encore ce travail (%s)." % ReglesAtelier.nom_competence(str(p.comp)).to_lower()
		return "Réservé aux mécaniciens plus expérimentés : %s niveau %d requis (vous : niveau %d)." % [ReglesAtelier.nom_competence(str(p.comp)).to_lower(), int(p.niv), niveau(str(p.comp))]
	if not outil_ok(str(p.outil), o):
		return "Il vous faut : %s (en vente chez %s)." % [str(ReglesAtelier.outils_catalogue()[p.outil].nom).to_lower(), magasin()]
	return ""


func basculer_capot(o: Dictionary) -> String:
	if mandataire.is_valid():
		mandataire.call("capot", o.id, "0" if int(o.st.capot) == 1 else "1")
		return ""
	prendre_en_charge(o)
	if int(o.st.capot) == 1:
		for id: String in o.rem:
			if Catalogues.piece(id).zone == "capot":
				return "Une pièce est démontée sous le capot."
		o.st.capot = 0
	else:
		o.st.capot = 1
	avancer_minutes(1)
	_ng(o, "capot", "", 1)
	return ""


## Geste dans la cour du travail au noir : bruit pour la voisine, temps en plus (js/41 NG → js/43 geste).
func _ng(o: Dictionary, k: String, id: String, m: float) -> void:
	if o.has("noir") and geste_noir.is_valid():
		geste_noir.call(o, k, id, m)


func basculer_pont(o: Dictionary) -> String:
	var v := voiture_de(o)
	var p := pont_de(v)
	if p == null:
		return "Amenez d'abord la voiture sur un pont élévateur."
	if mandataire.is_valid():
		mandataire.call("pont", o.id, "0" if p.cible > 0.01 else "1")
		return ""
	if p.en_mouvement():
		return "Attendez la fin du mouvement du pont."
	prendre_en_charge(o)
	if p.hauteur > 0.01:
		var r := p.raison_baisser()
		if r != "":
			return r
		p.baisser()
		avancer_minutes(2)
		_ng(o, "baisser", "", 2)
	else:
		var r := p.raison_lever()
		if r != "":
			return r
		if o.has("noir") and levage_noir.is_valid():
			var rn := str(levage_noir.call(o))
			if rn != "":
				return rn
		p.lever()
		avancer_minutes(3)
		_ng(o, "lever", "", 3)
	return ""


func facteur_roues(o: Dictionary) -> float:
	return float(aide_roues.call(o)) if aide_roues.is_valid() else 1.0


func basculer_roues(o: Dictionary, ax: String) -> String:
	if mandataire.is_valid():
		mandataire.call("roues", o.id, ax + ("0" if int(o.st[ax]) == 1 else "1"))
		return ""
	if not leve(o):
		return "Levez d'abord le pont."
	if int(o.st[ax]) == 1:
		for id: String in o.rem:
			var p := Catalogues.piece(id)
			if p.zone == "roue" and (p.ax == ax or p.ax == "*"):
				return "Une pièce est démontée sur ces roues."
	var deposer := int(o.st[ax]) == 0
	for g: GestesTravail in familles_de(o):
		if g.tient_essieu(ax):
			var r := g.regler_essieu(ax, deposer)
			if r != "":
				return r
	o.st[ax] = 1 if deposer else 0
	var minutes := roundf(8.0 * facteur_roues(o))
	avancer_minutes(minutes)
	_ng(o, "roues", "", minutes)
	return ""


func inspecter(o: Dictionary, id: String) -> String:
	if mandataire.is_valid():
		mandataire.call("inspecter", o.id, id)
		return ""
	var a := acces(o, id)
	if a != "":
		return a
	_premier_geste(o)
	avancer_minutes(4)
	_ng(o, "insp", id, 4)
	if not o.insp.has(id):
		var savait := Diagnostic.trouvee(o)
		o.insp[id] = 1
		if o.get("symp") is Dictionary and Diagnostic.trouvee(o):
			if not savait:
				_premiere_fois(o)
				Interface.notifier("Cause trouvée : %s. Les étapes de la réparation sont affichées." % PiecesAuto.nom(str(o.mdl), id).to_lower(), "bien")
			_brancher_gestes(o)
		o.ni = int(o.ni) + 1
		if int(o.ni) <= 8:
			o.comp["diagnostic"] = float(o.comp.get("diagnostic", 0.0)) + 2.0
	return ""


func demonter(o: Dictionary, id: String) -> String:
	if mandataire.is_valid():
		mandataire.call("demonter", o.id, id)
		return ""
	if o.done.has(id) or o.rem.has(id):
		return "Pièce déjà démontée."
	var r := raison_geste(o, id)
	if r != "":
		return r
	if inventaire.plein():
		return "Inventaire plein : jetez ou revendez des pièces usagées."
	var m_dep := maxf(4.0, ReglesAtelier.rond(float(Catalogues.piece(id).mo) * 0.4))
	prendre_en_charge(o)
	if not pieces_par_gestes(o).has(id):
		o.get_or_add("boutons", {})[id] = 1      # commencée au panneau : elle s'y finit
	avancer_minutes(m_dep)
	_ng(o, "dep", id, m_dep)
	deposer_usagee(o, id)
	Interface.notifier("Pièce déposée : %s. Elle est dans votre inventaire%s." % [PiecesAuto.nom(str(o.mdl), id), " (le client veut la récupérer)" if o.get("rend", false) else ""], "info")
	return ""


func monter(o: Dictionary, id: String) -> String:
	if mandataire.is_valid():
		mandataire.call("monter", o.id, id)
		return ""
	if not o.rem.has(id):
		return "Démontez d'abord l'ancienne pièce."
	var r := raison_geste(o, id)
	if r != "":
		return r
	var i := inventaire.trouver_a_monter(o, id, ordres)
	if i < 0:
		return "Il vous faut %s neuf(ve) : prenez-le à l'étagère ou achetez-le chez %s." % [PiecesAuto.nom(str(o.mdl), id).to_lower(), magasin()]
	var it := inventaire.retirer(i)
	var m_pose := maxf(4.0, ReglesAtelier.rond(float(Catalogues.piece(id).mo) * 0.6))
	avancer_minutes(m_pose)
	_ng(o, "pose", id, m_pose)
	if str(it.get("src", "")) == "achat":
		o.avance = ReglesAtelier.r2(float(o.avance) + float(it.get("paye", 0.0)))
	var occasion: bool = it.k == "usagee"
	o.rem.erase(id)
	o.done[id] = 1
	o.parts[id].u = int(it.get("u", 0)) if occasion else 0
	if occasion:
		o.reemp[id] = {"u": it.get("u", 0), "ren": it.get("ren", false)}
	else:
		o.reemp.erase(id)
	if id == "huile" and str(o.mdl) != "":
		Interface.notifier("%s : %s l versés, niveau au repère maxi." % [PiecesAuto.nom(str(o.mdl), id), PiecesAuto._fm(PiecesAuto.huile_l(str(o.mdl)))], "bien")
	else:
		Interface.notifier("%s : %s." % ["Pièce de réemploi montée" if occasion else "Pièce neuve montée", PiecesAuto.nom(str(o.mdl), id)], "bien")
	piece_posee(o, id)
	return ""


func remettre_ancienne(o: Dictionary, id: String) -> String:
	if mandataire.is_valid():
		mandataire.call("remettre", o.id, id)
		return ""
	if not o.rem.has(id):
		return ""
	var i := inventaire.trouver("usagee", id, str(o.id))
	if i < 0:
		return "L'ancienne pièce n'est plus dans votre inventaire."
	inventaire.retirer(i)
	var m_rem := maxf(3.0, ReglesAtelier.rond(float(Catalogues.piece(id).mo) * 0.3))
	avancer_minutes(m_rem)
	_ng(o, "rem", id, m_rem)
	o.rem.erase(id)
	if o.has("boutons"):
		(o.boutons as Dictionary).erase(id)
	_brancher_gestes(o)
	return ""


## Valise de diagnostic (js/41 doValise, codesOf) : codes des pièces à capteur très usées et du coupable de la panne.
func lire_valise(o: Dictionary) -> String:
	if mandataire.is_valid():
		mandataire.call("valise", o.id, "")
		return ""
	if not outil_ok("valise", o):
		return "Il vous faut une valise de diagnostic (en vente chez %s)." % magasin()
	if niveau("electricite") < 2:
		return "Lire la valise demande de l'électronique : niveau 2 en électricité."
	avancer_minutes(10)
	_ng(o, "valise", "", 10)
	var l := Diagnostic.codes(o)
	o.codes = l if not l.is_empty() else ["Aucun défaut mémorisé."]
	if not o.get("vu", false):
		o.vu = 1
		o.comp["diagnostic"] = float(o.comp.get("diagnostic", 0.0)) + 4.0
	return ""


## Texte d'inspection d'une pièce (js/41 inspLine), avec une majuscule pour le panneau.
func texte_inspection(o: Dictionary, id: String) -> String:
	var t := Diagnostic.inspection(o, id)
	return t.left(1).to_upper() + t.substr(1)


# ═══════════ Stock et magasin ═══════════

## Prend une pièce neuve à l'étagère du garage (js/41 etagere, take).
func prendre_etagere(zone: String, id: String) -> String:
	if mandataire.is_valid():
		mandataire.call("prendre", zone, id)
		return ""
	if stock.qte(zone, id) <= 0:
		return "%s : en rupture, à commander." % Catalogues.piece(id).nom
	if inventaire.plein():
		return "Inventaire plein."
	stock.prendre(zone, id)
	inventaire.ajouter({"k": "neuve", "id": id, "src": "etagere", "lieu": zone})
	return ""


func a_ami(o: Dictionary) -> bool:
	return qui != "" and str(o.get("resp", "")) != "" and o.resp != qui


## Je m'occupe de cette voiture ; `reprendre` : même si l'autre l'avait prise (bouton « Je prends cette voiture »).
func prendre_en_charge(o: Dictionary, reprendre := false) -> String:
	if mandataire.is_valid():
		if reprendre:
			mandataire.call("reclamer", o.id, "")
		return ""
	if qui != "" and not o.is_empty() and not o.has("noir") and not o.has("staff") and (reprendre or str(o.get("resp", "")) == ""):
		o.resp = qui
		if reprendre and o.get("etat", "") == "travail":
			_premiere_fois(o)               # reprise à l'autre : pour lui, c'est peut-être nouveau
	return ""


## « (Tom) » ou « (vous) » après le nom d'une voiture ; rien quand on joue seul.
func etiquette(o: Dictionary) -> String:
	if qui == "" or str(o.get("resp", "")) == "":
		return ""
	return " (%s)" % nom_ami if a_ami(o) else " (vous)"


## Les voitures dont je m'occupe : à deux, celles à mon nom ; sinon la voiture libre la plus proche de moi (js/41 myCars).
func mes_ordres(zone: String) -> Array:
	var l := _en_cours(zone)
	if qui == "":
		return l
	var m := l.filter(func(o: Dictionary) -> bool: return o.get("resp", "") == qui)
	if not m.is_empty():
		return m
	var ici := ou_je_suis if ou_je_suis != Vector3.INF else jeu.pieton.global_position
	var mieux := []
	var dmin := INF
	for o: Dictionary in l:
		var v := voiture_de(o)
		if str(o.get("resp", "")) == "" and v and v.global_position.distance_to(ici) < dmin:
			dmin = v.global_position.distance_to(ici)
			mieux = [o]
	return mieux


## Pièces neuves qui manquent pour les ordres en cours de ce garage : [à prendre au stock], [à commander]. Une pièce y figure
## autant de fois que des voitures l'attendent.
func besoins(zone: String) -> Array:
	var reste := {}
	var en_main := {}
	for it: Dictionary in inventaire.objets:
		if it.k == "neuve":
			en_main[it.id] = int(en_main.get(it.id, 0)) + 1
	var prendre := []
	var commander := []
	for o: Dictionary in mes_ordres(zone):      # à deux, ce que j'ai en main est pour mes voitures, pas pour celle de l'autre
		if o.get("etat", "") != "travail" and o.get("etat", "") != "accueil":
			continue
		var fournies := pieces_fournies(o)
		for id: String in Diagnostic.a_remplacer(o):
			if o.done.has(id) or fournies.has(id):
				continue
			if int(en_main.get(id, 0)) > 0:
				en_main[id] = int(en_main[id]) - 1
				continue
			if not reste.has(id):
				reste[id] = stock.qte(zone, id)
			if int(reste[id]) > 0:
				reste[id] = int(reste[id]) - 1
				prendre.append(id)
			else:
				commander.append(id)
	return [prendre, commander]


## Rapporte au stock les pièces neuves prises à l'étagère (js/41 putall) ; renvoie le nombre rangé.
func rapporter_neuves(zone: String) -> int:
	if mandataire.is_valid():
		mandataire.call("rapporter", zone, "")
		return inventaire.objets.filter(func(it: Dictionary) -> bool: return it.k == "neuve").size()
	var n := 0
	for i in range(inventaire.objets.size() - 1, -1, -1):
		var it: Dictionary = inventaire.objets[i]
		if it.k == "neuve" and it.get("src", "") == "etagere":
			if stock.ajouter(zone, str(it.id)) != 1:
				break
			inventaire.retirer(i)
			n += 1
	return n


## Range au stock les pièces achetées au magasin (js/41 rangeachat, garage à son compte) : le garage rembourse leur prix.
func ranger_achats(zone: String) -> Array:
	if mandataire.is_valid():
		return [0, 0.0]
	var n := 0
	var rembourse := 0.0
	for i in range(inventaire.objets.size() - 1, -1, -1):
		var it: Dictionary = inventaire.objets[i]
		if it.k == "neuve" and it.get("src", "") == "achat":
			if stock.ajouter(zone, str(it.id)) != 1:
				break
			inventaire.retirer(i)
			n += 1
			rembourse += float(it.get("paye", 0.0))
	# js/41 : remboursement au joueur par le compte du garage ; tant que le compte de la société (lot entreprise) n'existe
	# pas, le compte du garage est l'argent du joueur : les deux mouvements s'annulent.
	return [n, rembourse]


func prendre_besoins(zone: String) -> int:
	if mandataire.is_valid():
		mandataire.call("besoins", zone, "")
		return (besoins(zone)[0] as Array).size()
	var n := 0
	for id: String in besoins(zone)[0]:
		if prendre_etagere(zone, id) == "":
			n += 1
	return n


## Ce qu'on dit après avoir pris les pièces : combien, et, s'il en reste faute de place, pourquoi et quoi faire (« 0 pièce prise » n'aidait personne).
func dire_prises(zone: String, n: int) -> void:
	if not mandataire.is_valid() and inventaire.plein() and not (besoins(zone)[0] as Array).is_empty():
		var usagees := inventaire.objets.any(func(it: Dictionary) -> bool: return it.k == "usagee" and not InventaireAtelier.bloquee(it, ordres))
		Interface.notifier("Inventaire plein (%d/%d)%s : %s." % [inventaire.objets.size(), ReglesAtelier.INV_MAX, "" if n == 0 else ", %d pièce(s) prise(s) seulement" % n,
			"jetez ou revendez vos pièces usagées à l'établi" if usagees else "montez d'abord les pièces que vous portez, ou rendez une voiture"], "attention")
		return
	Interface.notifier("%d pièce(s) prise(s) à l'étagère." % n, "bien")


## Le magasin de pièces le plus proche du garage où l'on travaille (en région, ce n'est pas celui de la ville).
func magasin() -> String:
	return str(StockAtelier.magasin_proche(zone_travail()).get("nom", "Pièces Auto Express"))


## Refus d'un achat au magasin : le patron paie avec le compte de son garage, pas avec l'argent affiché à l'écran.
func _trop_cher() -> String:
	if not employeur().get("net", false):
		return "Pas assez d'argent."
	return "Le compte du garage ne contient que %s. Ordinateur du bureau, « Compte du garage » : apportez-y de votre argent." % Partie.euros(disponible())


## Achat au comptoir de Pièces Auto Express (js/41 shop) : la pièce va dans l'inventaire ; remboursée à la facture.
func acheter_piece(id: String) -> String:
	if mandataire.is_valid():
		return "À deux, l'hôte s'en occupe."
	var prix := float(Catalogues.piece(id).prix)
	if inventaire.plein():
		return "Inventaire plein."
	if disponible() < prix:
		return _trop_cher()
	mouvement(-prix, str(Catalogues.piece(id).nom))
	inventaire.ajouter({"k": "neuve", "id": id, "src": "achat", "paye": prix})
	for o: Dictionary in ordres:         # plus rien à attendre : le travail automatique peut reprendre cette voiture sans la livraison
		if o.has("attendLivraison") and not o.has("staff") and not a_ami(o) and _auto_reste(o).has(id) and auto_absentes(o).is_empty():
			o.erase("attendLivraison")
	return ""


func acheter_outil(k: String) -> String:
	if mandataire.is_valid():
		return "À deux, l'hôte s'en occupe."
	var o: Dictionary = ReglesAtelier.outils_catalogue().get(k, {})
	if o.is_empty() or inventaire.a_outil(k):
		return "Vous l'avez déjà."
	if disponible() < float(o.prix):
		return _trop_cher()
	mouvement(-float(o.prix), str(o.nom))
	inventaire.outils[k] = 1
	return ""


## Vend une pièce usagée à la ferraille, ou la dépose au recyclage si elle ne vaut rien (js/41 shop, « sell »).
func vendre_une_ferraille(i: int) -> String:
	if mandataire.is_valid():
		return "À deux, l'hôte s'en occupe."
	if i < 0 or i >= inventaire.objets.size():
		return ""
	var it: Dictionary = inventaire.objets[i]
	if it.k != "usagee" or InventaireAtelier.bloquee(it, ordres):
		return "Cette pièce est à rendre au client."
	var v := InventaireAtelier.valeur_ferraille(it)
	inventaire.retirer(i)
	if v > 0.0:
		mouvement(v, "Ferraille : %s" % Catalogues.piece(str(it.id)).nom)
	else:
		Interface.notifier("%s : au recyclage." % Catalogues.piece(str(it.id)).nom, "info")
	return ""


## Vend à la ferraille toutes les pièces usagées qui ne sont pas à rendre à un client ; renvoie la somme.
func vendre_ferraille() -> float:
	if mandataire.is_valid():
		return 0.0
	var t := 0.0
	for i in range(inventaire.objets.size() - 1, -1, -1):
		var it: Dictionary = inventaire.objets[i]
		if it.k == "usagee" and not InventaireAtelier.bloquee(it, ordres):
			t += InventaireAtelier.valeur_ferraille(it)
			inventaire.retirer(i)
	if t > 0.0:
		mouvement(t, "Ferraille")
	return t


## Payeur des commandes à l'ordinateur de ce garage (js/59 payer) : l'employeur, le compte du garage, ou personne.
func payeur(zone: String) -> String:
	if stock.est_maison(zone):
		return "perso"
	var em := employeur()
	if str(em.get("zone", "")) != zone or em.get("id", "aucun") == "aucun":
		if not Partie.invite and garage_a_soi.is_valid() and bool(garage_a_soi.call(zone)):
			return "biz"                     # patron qui travaille ailleurs : le compte de son garage paie ses pièces
		return str(payeur_ici.call(zone)) if payeur_ici.is_valid() else ""
	return "biz" if em.get("net", false) else "emp"


func commander(zone: String, panier: Dictionary, mode: String) -> Dictionary:
	if mandataire.is_valid():               # à deux : l'hôte commande, si c'est l'employeur qui paie (js/59 stkq)
		if payeur(zone) != "emp":
			return {"ok": false, "why": "Le compte du garage paie ces pièces : c'est %s qui commande." % nom_ami}
		mandataire.call("commander", zone, JSON.stringify(panier))
		return {"ok": true, "hote": true}
	return stock.commander(zone, panier, mode, payeur(zone), t_abs(),
		(func() -> float: return Partie.argent) if payeur(zone) == "perso" else disponible.bind(zone if payeur(zone) == "biz" else ""),
		func(m: float, motif: String) -> void:
			if payeur(zone) == "perso":
				Partie.depenser(m)
			else:
				mouvement(-m, motif, zone if payeur(zone) == "biz" else ""))


## Nouveau jour : l'employeur réapprovisionne les pièces courantes (js/59 matin).
func reapprovisionner_matin() -> void:
	if mandataire.is_valid():
		return                  # à deux : la réserve de l'hôte
	var z := zone_travail()
	for atelier_tuning: String in ["tune1", "tune2"]:      # préparateur, carrossier : leur lieu n'est pas une zone de clients (js/59 lieuDeTravail)
		if payeur_ici.is_valid() and str(payeur_ici.call(atelier_tuning)) == "emp":
			z = atelier_tuning
	if payeur(z) != "emp":
		return
	var n := stock.reapprovisionner(z)
	if n > 0:
		Interface.notifier("%s : l'employeur a réapprovisionné les pièces courantes (%d)." % [StockAtelier.nom_lieu(z), n], "info")


# ═══════════ Travail automatique (js/55) ═══════════

## Une compétence au niveau 2 débloque le travail automatique de ses travaux.
const NIVEAU_AUTO := 2


func competences_de(o: Dictionary) -> Array:
	var ks := []
	for id: String in o.ordre:
		var k := str(Catalogues.piece(id).comp)
		if not ks.has(k):
			ks.append(k)
	if o.get("symp") is Dictionary:
		for k: String in ["diagnostic", str(Catalogues.piece(str(o.symp.c)).comp)]:
			if not ks.has(k):
				ks.append(k)
	return ks


func auto_manque(o: Dictionary) -> Array:
	return competences_de(o).filter(func(k: String) -> bool: return niveau(k) < NIVEAU_AUTO)


## Pièces que le travail automatique doit encore changer : celles de l'ordre, et la cause de la panne.
func _auto_reste(o: Dictionary) -> Array:
	var ids: Array = (o.ordre as Array).duplicate()
	if o.get("symp") is Dictionary and not ids.has(o.symp.c):
		ids.append(o.symp.c)
	return ids.filter(func(id: String) -> bool: return not o.done.has(id) and not o.parts[id].has("na"))


## Celles que ni le stock du garage ni les mains du joueur n'ont.
func auto_absentes(o: Dictionary) -> Array:
	var fournies := pieces_fournies(o)
	return _auto_reste(o).filter(func(id: String) -> bool: return not fournies.has(id) and inventaire.trouver_a_monter(o, id, ordres) < 0 and stock.qte(str(o.zone), id) < 1)


## Travail automatique, avant les gestes : la voiture est acceptée, les pièces sont prises (stock du garage, sinon commandées et la
## voiture attend sa livraison), la panne est diagnostiquée. Renvoie "" ou ce qui l'empêche. Voir aussi TravailContinu.
func auto_preparer(o: Dictionary) -> String:
	if mandataire.is_valid():
		return "À deux, l'hôte s'en occupe."
	if a_ami(o):
		return "%s s'occupe de cette voiture." % nom_ami
	var manque_ := auto_manque(o)
	if not manque_.is_empty():
		return "Travail automatique pas encore débloqué : il faut le niveau %d en %s." % [NIVEAU_AUTO,
			", ".join(manque_.map(func(k: String) -> String: return ReglesAtelier.nom_competence(k).to_lower()))]
	if o.get("etat", "") in ["accueil", "depot"]:
		accepter(o)
	o.erase("attendLivraison")
	var fournies := pieces_fournies(o)
	var absentes: Array[String] = []
	for id: String in _auto_reste(o):
		if fournies.has(id):
			continue
		if inventaire.trouver_a_monter(o, id, ordres) >= 0:
			continue
		if inventaire.plein():               # de la place : les pièces usagées qui ne sont pas à rendre vont à la ferraille (js/55)
			vendre_ferraille()
			if inventaire.plein():
				return "Inventaire plein : rangez des objets pour que le mécanicien prenne les pièces."
		if (not sur_route(o) or garage_a_soi.call(str(o.zone))) and prendre_etagere(str(o.zone), id) == "":
			continue
		if sur_route(o):
			return "Il vous faut : %s (Pièces Auto Express)." % str(Catalogues.piece(id).nom).to_lower()
		absentes.append(id)
	if not absentes.is_empty():            # toutes d'un coup : une par une (js/55), la voiture attendait un jour par pièce
		var zone := str(o.zone)
		var noms := ", ".join(absentes.map(func(id: String) -> String: return str(Catalogues.piece(id).nom).to_lower()))
		var titre := "Pièce manquante" if absentes.size() == 1 else "Pièces manquantes"
		var comment := ""                  # comment la commande part, et pourquoi pas en express
		var sans_express := ""
		var besoin := {}
		for id: String in absentes:
			if stock.en_commande(zone, id) < 1:
				besoin[id] = 1
		if not besoin.is_empty():
			var a_mes_frais := payeur(zone) in ["biz", "perso"]      # garage à soi : le compte paie, comme à l'ordinateur
			if a_mes_frais and qui == "g":                           # l'ami travaille ici : il ne dépense pas notre argent
				return "%s : %s. Le compte du garage paie : c'est %s qui commande." % [titre, noms, nom_ami]
			var r := {"ok": false}
			if payeur(zone) == "biz" and express_auto.is_valid() and bool(express_auto.call(zone)):      # comme les salariés (js/60) : la pièce arrive dans l'heure et demie
				if StockAtelier.express_possible(t_abs(), "biz"):
					r = commander(zone, besoin, "express")
					comment = " en express (%s de port)" % Partie.euros(StockAtelier.frais("express"))
				else:
					r.why = "il est plus de %d h." % (StockAtelier.EXPRESS_MAX / 60)
			if not r.ok:                                      # express coupé, trop tard, ou pas de quoi le payer
				var why := str(r.get("why", ""))
				comment = "" if why == "" else " en livraison normale (%s de port)" % Partie.euros(StockAtelier.frais("next"))
				sans_express = "" if why == "" else " Pas d'express : %s" % (why.left(1).to_lower() + why.substr(1))
				r = commander(zone, besoin, "next") if a_mes_frais else stock.commander_manquantes(zone, besoin.keys(), "emp", t_abs())
			if not r.ok:
				return "%s : %s. Commande impossible : %s" % [titre, noms, r.why]
		var due := 0
		for id: String in absentes:
			var arrive := INF
			for c: Dictionary in stock.commandes(zone):
				if c.items.has(id):
					arrive = minf(arrive, float(c.due))
			if is_finite(arrive):
				due = maxi(due, int(arrive))
		o.attendLivraison = due
		return "%s : %s. %s%s, livraison %s.%s La voiture attend sa livraison." % [titre, noms, "Commandée" if absentes.size() == 1 else "Commandées", comment, StockAtelier.texte_echeance(due, t_abs()), sans_express]
	o.auto = 1
	if o.get("symp") is Dictionary and not o.get("autoDiag", false):
		o.autoDiag = 1
		avancer_minutes(20)
		o.insp[o.symp.c] = 1
		_brancher_gestes(o)
	return ""


## Le mécanicien fait tout le travail de cette voiture (ou ce qu'il en reste) d'un coup ; si `rendre_aussi`, il la rend.
## Renvoie "" ou la raison de l'arrêt. Expérience divisée par deux.
func travail_auto(o: Dictionary, rendre_aussi: bool = false) -> String:
	var r0 := auto_preparer(o)
	if r0 != "":
		return r0
	var ids := _auto_reste(o)
	for g: GestesTravail in familles_de(o):
		g.faire_tout()
	for id: String in ids:
		if o.done.has(id):
			continue
		var minutes := float(Catalogues.piece(id).mo)
		avancer_minutes(minutes)
		if id != "huile" and not o.rem.has(id) and not inventaire.plein():
			deposer_usagee(o, id)    # l'ancienne pièce part dans l'inventaire (rendue au client, ou à la ferraille)
		var i := inventaire.trouver_a_monter(o, id, ordres)
		if i >= 0:
			var it := inventaire.retirer(i)
			if str(it.get("src", "")) == "achat":
				o.avance = ReglesAtelier.r2(float(o.avance) + float(it.get("paye", 0.0)))
		o.done[id] = 1
		o.parts[id].u = 0
		o.rem.erase(id)
		piece_posee(o, id)
	o.st.capot = 0
	o.st.av = 0
	o.st.ar = 0
	if not rendre_aussi:
		return ""
	if a_moi(o):
		return str(fin_moi.call(o))
	# le mécanicien ramène la voiture dans la cour, puis la rend
	var v := voiture_de(o)
	if v and not garage_de(o).dans_la_cour(v.global_position):
		var p := pont_de(v)
		if p and p.voiture == v:
			poser_au_sol(p)
		var place := garage_de(o).place_libre(jeu.voitures.filter(func(x: Voiture) -> bool: return x != v))
		var pl: Array = garage_de(o).places[maxi(place, 0)]
		v.placer(pl[0], pl[1])
	var job := rendre(o)
	if job.is_empty():
		return pret_a_rendre(o)
	# les pièces usagées déposées par le mécanicien partent à la ferraille (js/55 ferraille)
	var t := 0.0
	for i in range(inventaire.objets.size() - 1, -1, -1):
		var it: Dictionary = inventaire.objets[i]
		if it.k == "usagee" and str(it.get("job", "")) == str(o.id):
			t += InventaireAtelier.valeur_ferraille(it)
			inventaire.retirer(i)
	if t > 0.0:
		Partie.gagner(t)
	return ""


# ═══════════ Sauvegarde ═══════════

## Section « atelier » : ordres, file, stock, inventaire, expérience, et la scène (voitures des clients, pont).
func ecrire() -> Dictionary:
	var scene := {}
	var gestes := {}
	for o: Dictionary in ordres:
		var v := voiture_de(o)
		if v == null or o.get("etat", "") == "depart" or sur_route(o):
			continue
		var p := pont_de(v)
		var chauffeur: ConducteurAuto = _scene.get(o.id, {}).get("conducteur") if o.get("etat", "") == "depot" else null
		if chauffeur:                         # une voiture qu'on vient déposer : au chargement, elle est garée
			scene[o.id] = {"x": chauffeur.points[-1].x, "z": chauffeur.points[-1].z, "ry": chauffeur.cap_final, "pont": -1.0}
			continue
		scene[o.id] = {"x": v.physique.x, "z": v.physique.z, "ry": v.physique.ry, "pont": p.cible if p and p.voiture == v else float(_scene[o.id].get("a_replacer", {}).get("pont", -1.0))}
		var par_famille := {}
		for g: GestesTravail in familles_de(o):
			par_famille[(g.get_script() as GDScript).get_global_name()] = g.ecrire()
		if not par_famille.is_empty():
			gestes[o.id] = par_famille
	return {"v": 2, "ordres": Sauvegarde.copie(ordres.filter(func(o: Dictionary) -> bool: return o.get("etat", "") != "depart" and not sur_route(o))),
		"file": Sauvegarde.copie(file), "seq": seq, "prochain": prochain.duplicate(), "stats": stats.duplicate(true), "hist": Sauvegarde.copie(hist),
		"xp": xp.duplicate(), "rep": reputation, "vidange_vue": vidange_vue, "valise_vue": valise_vue, "inventaire": inventaire.ecrire(), "stock": stock.ecrire(), "occ": occasion.ecrire(),
		"scene": scene, "gestes": gestes, "mains_ami": mains_ami.ecrire().objets if mains_ami else []}


## Pièces que portait l'autre joueur (il part, est coupé, ou la partie s'est arrêtée avec elles) : les neuves reviennent à leur
## étagère, le reste dans l'inventaire ; rien ne se perd, même si la réserve est pleine.
func reprendre_mains(objets: Array) -> void:
	for it: Dictionary in objets:
		if it.get("k") == "neuve" and it.get("src", "") == "etagere" and stock.ajouter(str(it.get("lieu", "garage1")), str(it.id)) == 1:
			continue
		inventaire.objets.append(it)
	if not objets.is_empty():
		inventaire.change.emit()


func _vider() -> void:
	mal_placees.clear()
	_en_chemin = ""
	for o: Dictionary in ordres.filter(a_moi):
		fermer_a_moi(o)      # c'est la voiture du joueur : elle reste
	for id: String in _gestes:
		for g: GestesTravail in _gestes[id]:
			g.arreter()
	_gestes.clear()
	for o: Dictionary in ordres:
		var s: Dictionary = _scene.get(o.id, {})
		for k: String in ["conducteur", "client"]:
			if s.get(k):
				(s[k] as Node).queue_free()
		var v: Voiture = s.get("voiture")
		if v:
			var p := pont_de(v)
			if p and p.voiture == v:
				poser_au_sol(p)
			jeu.retirer_voiture(v)
		jeu.interactions.retirer_par_nom("atelier:%s:" % o.id)
	_scene.clear()
	ordres.clear()


func lire(d: Dictionary) -> void:
	_marche = -1.0
	_derniere_minute = -1.0
	_vider()
	file.clear()
	if not d.has("v"):
		_lire_prototype(d)
		return
	seq = int(d.get("seq", 0))
	file = (d.get("file", []) as Array).duplicate(true)
	prochain = (d.get("prochain", {}) as Dictionary).duplicate()
	stats = {"rendues": 0, "note": 0, "gain": 0.0}
	stats.merge((d.get("stats", {}) as Dictionary).duplicate(true), true)
	hist = (d.get("hist", []) as Array).duplicate(true)
	xp = (d.get("xp", {}) as Dictionary).duplicate()
	if not stats.has("faits"):          # partie d'avant : ce qui a déjà rapporté de l'expérience n'est plus nouveau
		stats.faits = {}
		for p: Dictionary in Catalogues.pieces():
			if float(xp.get(p.comp, 0.0)) > 0.0:
				stats.faits[p.id] = 1
		if int(stats.rendues) >= EtapeSuivante.PREMIERS:
			stats.aide_dite = true
	reputation = float(d.get("rep", 0.0))
	vidange_vue = bool(d.get("vidange_vue", false))
	valise_vue = bool(d.get("valise_vue", false))
	inventaire.lire(d.get("inventaire", {}))
	stock.lire(d.get("stock", {}))
	occasion.lire(d.get("occ"))
	reprendre_mains((d.get("mains_ami", []) as Array).duplicate(true))
	var scene: Dictionary = d.get("scene", {})
	var gestes: Dictionary = d.get("gestes", {})
	for o0: Dictionary in d.get("ordres", []):
		var o := o0.duplicate(true)
		if o.get("symp") == null:
			o.symp = null
		if o.get("etat", "") == "arrivee":
			o.etat = "accueil"
		_restaurer(o, scene.get(o.id, {}), gestes.get(o.id, {}))


## Remet en scène un ordre relu : voiture à sa place (sur le pont s'il y était), client au comptoir ou en attente.
func _restaurer(o: Dictionary, sc: Dictionary, gestes: Dictionary) -> void:
	ordres.append(o)
	var g := garage_de(o)
	var pos := Vector3(float(sc.get("x", g.places[0][0].x)), 0, float(sc.get("z", g.places[0][0].z)))
	var v := jeu.ajouter_voiture(Color.hex((int(o.couleur) << 8) | 0xff), pos, float(sc.get("ry", PI)), str(o.get("mdl", "")))
	v.name = "VoitureClient_" + str(o.id)
	v.nom_affiche = "%s de %s" % [nom_voiture(o), o.client]
	v.verrouillee = o.etat != "travail"
	_modele(v, o)
	_scene[o.id] = {"voiture": v, "client": null, "conducteur": null}
	var loin := not garages.has(str(o.zone))          # région pas encore bâtie : pont et client à leur place quand le garage le sera
	if loin:
		_scene[o.id].a_replacer = sc
	if o.has("staff"):   # voiture de l'équipe : sur son pont, sans client ni points d'interaction
		var pe := pont_equipe(o)
		if pe and o.get("pont_haut", false):
			pe.regler_hauteur(PontElevateur.HAUT, v)
		return
	PointsAtelier.points_de_voiture(self, o, v)
	if not loin:
		_remonter(o, sc)
	if o.etat == "travail":
		_brancher_gestes(o)
		for ge: GestesTravail in familles_de(o):
			var nom := (ge.get_script() as GDScript).get_global_name()
			if gestes.has(nom):
				ge.lire(gestes[nom])
			elif gestes.has("phase") and ge is GestesVidange:   # sauvegarde de la 1re livraison, ou du prototype : l'état de la vidange
				ge.lire(gestes)
	if o.has("noir") or o.has("depot"):
		return   # au noir, voiture déposée : pas de client dans la cour
	var cl := Personnage.new()
	cl.name = "Client_" + str(o.id)
	cl.habiller(ApparencePersonnage.de_client(str(o.client), str(o.get("plaque", ""))))      # le même qu'avant la sauvegarde
	add_child(cl)
	_scene[o.id].client = cl
	if loin:
		cl.global_position = v.global_position + v.global_transform.basis.x * 1.6
	else:
		_au_comptoir(o)


func _au_comptoir(o: Dictionary) -> void:
	var g := garage_de(o)
	var cl: Personnage = _scene[o.id].client
	cl.global_position = g.place_client if o.etat == "accueil" else _place_attente(o)
	cl.regard = g.comptoir.global_position


## Remet le pont à la hauteur enregistrée, sous sa voiture.
func _remonter(o: Dictionary, sc: Dictionary) -> void:
	var g := garage_de(o)
	var v := voiture_de(o)
	if float(sc.get("pont", -1.0)) > 0.0:
		for p: PontElevateur in g.ponts:
			if p.voiture_en_place() == v or g.ponts.size() == 1:
				p.regler_hauteur(float(sc.pont), v)
				break


## Le garage de cette voiture vient d'être bâti : ce que `_restaurer` n'a pas pu faire.
func _replacer(o: Dictionary, sc: Dictionary) -> void:
	if o.has("staff"):
		var pe := pont_equipe(o)
		if pe and o.get("pont_haut", false):
			pe.regler_hauteur(PontElevateur.HAUT, voiture_de(o))
		return
	var v := voiture_de(o)
	var g := garage_de(o)
	if (garages["garage1"] as GarageAtelier).dans_la_cour(v.global_position):      # parties d'avant : le client d'une région s'était garé au Garage du Coin
		var place: Array = g.places[maxi(0, g.place_libre(jeu.voitures))]
		v.placer(place[0], place[1])
	_remonter(o, sc)
	if _scene[o.id].get("client"):
		_au_comptoir(o)


## Où ce client attend sa voiture : la première place libre de la file, à 60 cm du précédent. Jamais deux clients l'un dans l'autre, ni après
## un chargement, ni quand l'un d'eux est reparti.
func _place_attente(o: Dictionary) -> Vector3:
	var pris := {}
	for x: Dictionary in ordres:
		if x != o and str(x.zone) == str(o.zone) and x.get("etat", "") == "travail" and _scene.get(x.id, {}).has("rang"):
			pris[int(_scene[x.id].rang)] = true
	var rang := 0
	while pris.has(rang):
		rang += 1
	_scene[o.id].rang = rang
	return garage_de(o).attente_client + Vector3(0.0, 0, 0.6 * rang)


## Ancienne sauvegarde du prototype (une vidange, section {e, nom, prochain, voiture}).
func _lire_prototype(d: Dictionary) -> void:
	var sauve: Dictionary = d.get("e", {})
	if not d.has("voiture") or not (sauve.get("phase", "") in ["travail", "accueil"]):
		return
	var o := ReglesAtelier.creer_ordre(_contexte("garage1"), {"tpl": "vidange", "client": str(d.get("nom", "M. Lefèvre"))}, _rng)
	o["etat"] = sauve.phase
	vidange_vue = true
	var vd: Dictionary = d.voiture
	o.couleur = Color.html(str(vd.get("couleur", "#c0c0c0"))).to_rgba32() >> 8
	_restaurer(o, {"x": vd.x, "z": vd.z, "ry": vd.ry, "pont": vd.get("pont", -1.0)}, sauve)
