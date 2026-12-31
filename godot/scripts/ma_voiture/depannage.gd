class_name Depannage
extends Node
## Le métier de dépanneur (portage de js/63, MWDEP) : de temps en temps, un automobiliste est en panne sur une rue de la ville (feux de
## détresse, triangle, conducteur qui attend). Le joueur est prévenu, y va s'il le veut, parle, examine, répare sur place (procédure
## guidée ou vrais gestes), remorque jusqu'à son garage ou appelle une dépanneuse. Rien n'est imposé : ignorer ne coûte rien, refuser
## non plus ; une erreur coûte un peu de temps et de récompense, comme sur le web. Jamais de panne au-dessus du niveau du joueur.
##
## ═══ API (`Depannage.de(jeu)`) ═══
##   actif ({} = personne) · creer({id, pos, cap}) · retirer() · refuser() · examiner("ecoute" | "capot" | "tour" | "valise") → indice
##   reparer() → raison du refus ou "" · remorquer() → raison · depanneuse() · ordre() · stats · hasard (faux : pas d'apparition, tests)
## Événements : depannage:panne {id, nom, position}, depannage:fini {id, nom, gain}. Sauvegarde : section « depannage ».

## mode : « procedure » (gestes dans l'ordre), « job » (vrais gestes), « remorque » (trop grave pour la route).
## cle : l'examen qui révèle la cause ; garage : travaux du client une fois remorqué ; gain : euros au niveau 1.
const PANNES := {
	"batterie_plate": {"mode": "procedure", "proc": "cables", "comp": "electricite", "poids": 30, "gain": [30, 55], "xp": 6, "cle": "ecoute", "garage": ["batterie"],
		"txt": "Ça ne démarre plus… j’ai dû laisser les feux allumés cette nuit.",
		"ecoute": "Vous tournez la clé : un simple clic, les voyants du tableau de bord s’éteignent. Le démarreur n’a plus de courant.",
		"capot": "Les bornes sont propres et bien serrées, mais la batterie est à plat : 10,9 V au multimètre, il en faudrait plus de 12.",
		"tour": "Rien d’anormal autour de la voiture. Les feux de position sont restés allumés."},
	"pneu": {"mode": "procedure", "proc": "roue", "comp": "liaison", "poids": 28, "gain": [35, 60], "xp": 6, "cle": "tour", "garage": ["pneus"],
		"txt": "J’ai roulé sur quelque chose… la voiture tire et je n’ose plus avancer.",
		"ecoute": "Le moteur tourne normalement. Le problème n’est pas là.",
		"capot": "Rien d’anormal sous le capot.",
		"tour": "Le pneu avant droit est complètement à plat : un clou est planté dans la bande de roulement."},
	"seche": {"mode": "procedure", "proc": "bidon", "comp": "entretien", "poids": 20, "gain": [25, 45], "xp": 4, "cle": "tour", "garage": [],
		"txt": "Elle a calé en roulant, et depuis elle ne repart pas… Je crois que la jauge est tout en bas.",
		"ecoute": "Le démarreur tourne à plein régime, mais le moteur ne prend pas : l’essence n’arrive plus aux injecteurs.",
		"capot": "Batterie et durites sont en bon état. Le problème vient de l’alimentation.",
		"tour": "Vous regardez le tableau de bord : l’aiguille est à zéro. C’est une panne sèche."},
	"batterie_hs": {"mode": "job", "travaux": ["batterie"], "comp": "electricite", "poids": 22, "gain": [55, 85], "xp": 0, "cle": "capot", "garage": [],
		"txt": "Même en poussant la voiture, rien… Un voisin m’a prêté des câbles et ça n’a tenu que deux minutes.",
		"ecoute": "Le démarreur ne fait même plus de clic : la batterie ne tient plus la charge.",
		"capot": "Les bornes sont blanches de sulfate et la batterie est gonflée : elle est morte, il faut la remplacer.",
		"tour": "Rien d’anormal autour de la voiture."},
	"durite": {"mode": "job", "travaux": ["durite"], "comp": "moteur", "poids": 14, "gain": [80, 120], "xp": 0, "cle": "capot", "garage": ["durite"],
		"txt": "De la fumée blanche sort de sous le capot et le voyant de température est rouge !",
		"ecoute": "Le moteur tourne mais une odeur sucrée de liquide de refroidissement flotte autour de la voiture.",
		"capot": "Une durite de refroidissement est fendue : le liquide s’est écoulé sur la route, le moteur a chauffé.",
		"tour": "Une flaque verdâtre s’étend sous l’avant de la voiture."},
	"courroie": {"mode": "remorque", "travaux": ["courroie_dist"], "comp": "moteur", "poids": 8, "gain": [90, 140], "xp": 0, "cle": "ecoute", "garage": ["courroie_dist"],
		"txt": "J’ai entendu un claquement sec et le moteur s’est arrêté net. Depuis, il tourne mais ne démarre pas.",
		"ecoute": "Le démarreur tourne trop facilement, sans compression : on dirait que la distribution, la courroie qui synchronise le moteur, a lâché.",
		"capot": "Le carter, le couvercle de la distribution, est intact, mais le moteur tourne sans résistance : la courroie a cassé.",
		"tour": "Rien d’anormal autour de la voiture."},
}
const NOMS := ["Mme Lambert", "M. Girard", "Mme Roux", "M. Fabre", "Mme Perrin", "M. Colas", "Mme Vidal", "M. Barbier", "Mme Noël", "M. Aubert"]
const COULEURS := [0xb7c0c9, 0x8d3b36, 0x2f4f7a, 0xd9d3bd, 0x3a6b4b, 0x2a2a2e, 0xc79a2e, 0x6e5a8a]
const PRES := 14.0             ## la voiture du joueur doit être à cette distance (câbles, sangle)
const ZONE := "depannage"
const LOIN := Vector3(9100, 0, 9000)

var jeu: Jeu
var ma: MaVoiture
var hasard := true
var actif := {}                ## {id, nom, pos: [x, z], cap, mdl, marque, modele, couleur, etat, indices, capot, depuis, fautes}
var stats := stats_neuves()
var fideles: Array = []        ## [{nom, jour}] : automobilistes dépannés qui repasseront au garage
var prochain := -1.0           ## minute absolue de la prochaine panne (−1 : pas encore tirée)
var procedure: ProcedureGuidee
var voiture: Voiture
var _rng := RandomNumberGenerator.new()
var _conducteur: Personnage
var _decor: Node3D             ## triangle du joueur, câbles
var _cables: MeshInstance3D
var _feux: StandardMaterial3D
var _point: Node3D
var _garage: GarageAtelier
var _chandelles: Chandelles
var _ouverture := 0.0
var _t := 0.0
var _pneu_a_plat := false
var _affaisse: MeshInstance3D
var _cap := 0.0               ## sens de la voiture, gardé pour son départ
var _minute := -1
var _partis: Array = []        ## [{voiture, conducteur, pilote}] : ceux qui s'en vont, retirés hors de vue


static func stats_neuves() -> Dictionary:
	return {"aidees": 0, "refus": 0, "remorques": 0, "dep": 0, "gains": 0.0, "fideles": 0}


static func de(p_jeu: Jeu) -> Depannage:
	return p_jeu.get_node_or_null("Depannage") as Depannage


func _ready() -> void:
	add_to_group("dessins_carte")
	process_priority = 10      # après la voiture, qui règle l'assiette de sa caisse
	_rng.randomize()
	_feux = StandardMaterial3D.new()
	_feux.albedo_color = Color(1.0, 0.55, 0.05)
	_feux.emission_enabled = true
	_feux.emission = Color(1.0, 0.5, 0.0)
	_chandelles = Chandelles.new()
	_chandelles.position = LOIN
	_chandelles.voitures = func() -> Array: return [voiture] if is_instance_valid(voiture) else []
	add_child(_chandelles)
	_garage = GarageAtelier.new()
	_garage.id = ZONE
	_garage.nom = "Bord de route"
	_garage.ponts.assign([_chandelles])
	_garage.rangement_bac = Node3D.new()
	_chandelles.add_child(_garage.rangement_bac)
	_garage.rangement_bac.position = Vector3(1.9, 0, -0.6)
	_garage.places = [[LOIN, 0.0]]
	_garage.chemin_depart = _chemin_depart
	jeu.atelier.enregistrer_garage(_garage, false)
	_point = Node3D.new()
	_point.position = LOIN
	add_child(_point)
	var i := Interactif.creer("depannage:parler", _point, func() -> String:
		return ("Parler à %s (voiture en panne)" if actif.get("etat", "") == "attend" else "Dépannage : %s") % actif.get("nom", ""), func() -> void: PanneauxDepannage.dialogue(self))
	i.visible = func() -> bool: return not actif.is_empty()
	i.rayon = 0.6
	i.portee = 3.4
	jeu.interactions.ajouter(i)
	Partie.evenement.connect(_sur_evenement)


func _exit_tree() -> void:
	Partie.evenement.disconnect(_sur_evenement)


func _sur_evenement(nom: String, d: Dictionary) -> void:
	if nom == "atelier:voiture_rendue" and str(d.get("ext", "")) == "dep" and not actif.is_empty():
		# réparée avec les vrais gestes : déjà payée par l'atelier, qui fait repartir la voiture
		_eteindre(voiture)
		var pilote := jeu.atelier.get_node_or_null("Conducteur_" + str(d.id)) as ConducteurAuto
		if pilote:
			pilote.recul = _recul(voiture)
		voiture = null
		_remercier(float(d.get("pay", 0.0)), 0)


# ═══════════ Choix de la panne et du lieu ═══════════

func panne() -> Dictionary:
	return PANNES.get(actif.get("id", ""), {})


static func _comp(p: Dictionary) -> String:
	return str(Catalogues.piece(p.travaux[0]).comp) if p.has("travaux") else str(p.comp)


## Le joueur a-t-il le niveau de cette panne ?
func possible(id: String) -> bool:
	var p: Dictionary = PANNES[id]
	var niv := 1
	for t: String in p.get("travaux", []):
		niv = maxi(niv, int(Catalogues.piece(t).niv))
	return jeu.atelier.niveau(_comp(p)) >= niv


func tirer_panne() -> String:
	var l := PANNES.keys().filter(possible)
	var total := 0
	for id: String in l:
		total += int(PANNES[id].poids)
	var r := _rng.randf() * total
	for id: String in l:
		r -= float(PANNES[id].poids)
		if r <= 0.0:
			return id
	return l[0]


func _joueur() -> Vector3:
	return jeu.pieton.global_position if jeu.mode == "pieton" else jeu.voiture_conduite.global_position


## Place de stationnement libre au bord d'une rue de la ville, à droite dans le sens de la marche, à 70-190 m du joueur
## (40 m au moins) : {pos, cap} ou {}.
func choisir_site() -> Dictionary:
	var pres := []
	var loin := []
	var j := _joueur()
	for essai in 90:
		var nord_sud := _rng.randf() < 0.5
		var axe: float = (Monde.RX if nord_sud else Monde.RZ)[_rng.randi() % 3]
		var bornes: Array = [[-265.0, -175.0], [-125.0, -25.0], [25.0, 125.0], [175.0, 265.0]][_rng.randi() % 4]
		var s := _rng.randf_range(bornes[0], bornes[1])
		var sens := 1.0 if _rng.randf() < 0.5 else -1.0
		var pos := Vector3(axe - sens * Ville.STATIONNEMENT, 0, s) if nord_sud else Vector3(s, 0, axe + sens * Ville.STATIONNEMENT)
		var cap := (0.0 if sens > 0.0 else PI) if nord_sud else PI * 0.5 * sens
		var d := Vector2(pos.x - j.x, pos.z - j.z).length()
		if d < 40.0 or not _libre(pos, cap):
			continue
		if d > 70.0 and d < 190.0:
			return {"pos": pos, "cap": cap}
		loin.append([d, {"pos": pos, "cap": cap}])
	loin.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return loin[0][1] if not loin.is_empty() and loin[0][0] < 400.0 else {}


## Rien dans l'emprise de la voiture ni juste devant (elle doit pouvoir repartir).
func _libre(pos: Vector3, cap: float) -> bool:
	for v: Voiture in jeu.voitures:
		if v.global_position.distance_to(pos) < 9.0:
			return false
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.2, 1.2, 9.0)
	q.shape = b
	q.transform = Transform3D(Basis(Vector3.UP, cap), pos + Vector3(sin(cap), 0, cos(cap)) * 1.5 + Vector3(0, 0.95, 0))
	return jeu.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# ═══════════ Apparition ═══════════

## Fait apparaître une panne : options {id, pos: Vector3, cap} (sinon tirées au sort).
func creer(o := {}) -> Dictionary:
	if not actif.is_empty():
		return {}
	var id: String = o.id if o.has("id") else tirer_panne()
	var site := {"pos": o.pos, "cap": float(o.get("cap", 0.0))} if o.has("pos") else choisir_site()
	if site.is_empty():
		return {}
	var mod := ReglesAtelier.voiture_pour("garage1", PANNES[id].get("travaux", []), {}, _rng)
	actif = {"id": id, "nom": NOMS[_rng.randi() % NOMS.size()], "pos": [site.pos.x, site.pos.z], "cap": site.cap, "mdl": str(mod[3]), "marque": str(mod[0]), "modele": str(mod[1]),
		"couleur": COULEURS[_rng.randi() % COULEURS.size()], "etat": "attend", "indices": [], "capot": false, "depuis": jeu.atelier.t_abs()}
	_batir()
	Interface.notifier("Une voiture est en panne à %d m, %s : si vous voulez aider, cherchez les feux de détresse (triangle orange sur la carte)." % [roundi(distance()), cap_vers()], "info")
	Partie.emettre("depannage:panne", {"id": id, "nom": actif.nom, "position": site.pos})
	return actif


func position() -> Vector3:
	return Vector3(float(actif.pos[0]), 0, float(actif.pos[1]))


func distance() -> float:
	var j := _joueur()
	return Vector2(j.x - float(actif.pos[0]), j.z - float(actif.pos[1])).length()


func cap_vers() -> String:
	var d := position() - _joueur()
	var a := atan2(d.x, -d.z)
	return ["au nord", "au nord-est", "à l’est", "au sud-est", "au sud", "au sud-ouest", "à l’ouest", "au nord-ouest"][posmod(roundi(a / (PI / 4.0)), 8)]


func _batir() -> void:
	var pos := position()
	var cap: float = actif.cap
	_cap = cap
	var avant := Vector3(sin(cap), 0, cos(cap))
	var droite := Vector3(-cos(cap), 0, sin(cap))
	voiture = jeu.ajouter_voiture(RenduTuning.couleur(int(actif.couleur)), pos, cap, str(actif.mdl))
	voiture.name = "VoitureEnPanne"
	voiture.nom_affiche = "%s %s de %s" % [actif.marque, actif.modele, actif.nom]
	voiture.verrouillee = true
	_ouverture = 0.0
	var c := voiture.carrosserie
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var f := Outils3D.boite(c.suspendu, Vector3(0.12, 0.05, 0.03), Vector3(sx * (c.W * 0.5 - 0.2), 0.68, sz * (c.L * 0.5 + 0.0)), _feux)
			f.name = "Detresse"
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if actif.id == "pneu":
		_crever(c)
	else:
		_pneu_a_plat = false
	_decor = Node3D.new()
	_decor.name = "DecorPanne"
	add_child(_decor)
	if actif.get("triangle", false):
		_montrer_triangle()
	_conducteur = Personnage.new()
	_conducteur.habiller(ApparencePersonnage.de("panne|%.0f|%.0f" % [pos.x, pos.z]))
	add_child(_conducteur)
	_conducteur.global_position = pos + droite * 2.4 + avant * (c.L * 0.12)
	_conducteur.regard = pos - droite * 6.0
	_point.global_position = _conducteur.global_position + Vector3(0, 1.25, 0)


func _montrer_triangle() -> void:
	var cap: float = actif.cap
	var tri := Node3D.new()
	tri.name = "Triangle"
	tri.position = position() - Vector3(sin(cap), 0, cos(cap)) * (voiture.carrosserie.L * 0.5 + 14.0)
	tri.rotation.y = cap
	_decor.add_child(tri)
	var rouge := Outils3D.materiau(Color(0.9, 0.1, 0.07), 0.4, 0.0, 0.5)
	for k in 3:
		var b := Outils3D.boite(tri, Vector3(0.5, 0.055, 0.02), Vector3(sin(k * TAU / 3.0) * 0.145, 0.2 - cos(k * TAU / 3.0) * 0.145, 0), rouge)
		b.rotation.z = k * TAU / 3.0


## Le triangle du joueur peut-il servir ici ? (jamais demandé : sans lui, rien ne change)
func triangle_possible() -> bool:
	return actif.get("etat", "") == "aide" and not actif.get("triangle", false) and ma.outil("triangle") > 0


## Pose son triangle derrière la voiture en panne : l'automobiliste est rassuré (pourboire, réputation). On le reprend en partant.
func poser_triangle() -> bool:
	if not triangle_possible():
		return false
	actif.triangle = true
	jeu.atelier.avancer_minutes(1)
	_montrer_triangle()
	return true


## Pourboire de l'automobiliste rassuré par le triangle : 10 % de la récompense, 2 € au moins ; 0 sans triangle.
func _pourboire(gain: float) -> float:
	if not actif.get("triangle", false):
		return 0.0
	var plus := maxf(2.0, roundf(gain * 0.1))
	Partie.gagner(plus, "Pourboire de " + str(actif.nom))
	jeu.atelier.reputation = clampf(ReglesAtelier.r2(jeu.atelier.reputation + 0.4), 0.0, 100.0)
	return plus


## Pneu avant droit à plat : la jante descend, le caoutchouc s'étale sur la route, la caisse penche de ce côté (_process).
func _crever(c: Carrosserie) -> void:
	_pneu_a_plat = true
	c.roues[1].position.y -= 0.06
	var m := SphereMesh.new()
	m.radius = 0.5
	m.height = 1.0
	_affaisse = MeshInstance3D.new()
	_affaisse.name = "PneuAffaisse"
	_affaisse.mesh = m
	_affaisse.material_override = Outils3D.materiau(Color(0.03, 0.03, 0.033), 0.95)
	_affaisse.scale = Vector3(0.31, 0.13, 0.5)
	c.add_child(_affaisse)
	_affaisse.position = Vector3(c.roues[1].position.x, 0.035, c.roues[1].position.z)


# ═══════════ Diagnostic ═══════════

## Un examen livre un indice ("" : rien, ou pas de valise).
func examiner(quoi: String) -> String:
	var p := panne()
	if p.is_empty():
		return ""
	var texte := str(p.get(quoi, ""))
	if quoi == "valise":
		if not jeu.atelier.inventaire.a_outil("valise"):
			return ""
		texte = "Valise : aucun code défaut mémorisé, la voiture n’a rien signalé. Le problème est ailleurs que dans l’électronique." if p.mode == "procedure" else "Valise : un code défaut est mémorisé. " + str(p.capot)
	if quoi == "capot":
		actif.capot = true
	jeu.atelier.avancer_minutes(2 if quoi == "capot" else 1)
	if not (actif.indices as Array).has(quoi):
		(actif.indices as Array).append(quoi)
	return texte


func indice(quoi: String) -> String:
	var p := panne()
	if quoi != "valise":
		return str(p.get(quoi, ""))
	return "Valise : aucun code défaut mémorisé, la voiture n’a rien signalé." if p.mode == "procedure" else "Valise : un code défaut est mémorisé. " + str(p.capot)


func diagnostique() -> bool:
	var l: Array = actif.get("indices", [])
	return l.has(panne().get("cle", "")) or l.has("valise") or l.size() >= 2


# ═══════════ Réparer sur place ═══════════

func ordre() -> Dictionary:
	for o: Dictionary in jeu.atelier.ordres:
		if Atelier.sur_route(o) and not Atelier.a_moi(o) and o.get("etat", "") == "travail":
			return o
	return {}


func trop_loin() -> String:
	return "" if jeu.voiture.global_position.distance_to(position()) <= PRES else "Votre voiture est trop loin : rapprochez-la de l’autre."


func prix(fautes: int) -> float:
	var p := panne()
	var base := _rng.randi_range(p.gain[0], p.gain[1])
	return maxf(10.0, ReglesTuning.rond(base * (1.0 + 0.06 * (jeu.atelier.niveau(_comp(p)) - 1)) * (1.0 - 0.12 * fautes)))


## Commence la réparation ; renvoie ce qui l'empêche, ou "".
func reparer() -> String:
	var p := panne()
	if p.is_empty() or not diagnostique():
		return "Diagnostiquez d’abord la panne."
	if p.mode == "remorque":
		return "C’est trop grave pour la route : remorquez la voiture jusqu’à votre garage, ou appelez une dépanneuse."
	if p.mode == "procedure":
		procedure = ProcedureGuidee.new()
		procedure.ma = ma
		procedure.id = p.proc
		if p.proc == "cables":
			procedure.refus = trop_loin
		procedure.effet = _effet
		procedure.arret = _arreter_procedure
		procedure.fin = _fin_procedure
		procedure.montrer()
		return ""
	if jeu.atelier.ordres.any(Atelier.sur_route):
		return "Terminez d’abord le travail en cours sur votre voiture."
	_chandelles.global_position = position()
	_chandelles.rotation.y = actif.cap
	_chandelles.equipe = ma.outil("cric") > 0
	_chandelles.regler_hauteur(0.0, null)
	_garage.cour = Rect2(float(actif.pos[0]) - 20.0, float(actif.pos[1]) - 20.0, 40.0, 40.0)
	_garage.places = [[position(), float(actif.cap)]]
	var convenu := prix(0)
	var o := jeu.atelier.ouvrir_a_moi(ZONE, (p.travaux as Array).duplicate(), "Dépannage sur la route", actif.mdl, _rng.randi_range(40000, 160000), voiture, {"ext": "dep", "prix": convenu}, actif.nom)
	if o.is_empty():
		_ranger_cric()
		return "Impossible de préparer la voiture ici."
	o.st.capot = 1 if actif.capot else 0
	for id: String in p.travaux:
		if ma.piece(id) > 0 and jeu.atelier.inventaire.trouver("neuve", id) < 0 and jeu.atelier.inventaire.ajouter({"k": "neuve", "id": id, "src": "coffre"}):
			ma.prendre("piece", id)
	Interface.notifier("Récompense convenue : %s en liquide. Mêmes gestes qu’au garage ; pour finir : habitacle, « Rendre la voiture »." % Partie.euros(convenu), "info")
	return ""


func raison_levage() -> String:
	return "" if ma.outil("cric") > 0 else "Pas de pont ici : il faut le cric et les chandelles dans le coffre (Pièces Auto Express, équipement de dépannage)."


func _ranger_cric() -> void:
	_chandelles.regler_hauteur(0.0, null)
	_chandelles.equipe = false
	_chandelles.global_position = LOIN
	_garage.cour = Rect2(LOIN.x, LOIN.z, 1.0, 1.0)
	_chandelles._appliquer()


func _arreter_procedure() -> void:
	procedure = null
	_remettre_debout()
	PanneauxDepannage.dialogue(self)


## Ce que chaque geste change à l'image.
func _effet(i: int) -> void:
	var c := voiture.carrosserie
	match "%s:%d" % [procedure.id, i]:
		"cables:0":
			actif.capot = true
			ma.ouvrir_capot(true)
		"cables:2":
			_tracer_cables()
		"cables:7":
			if _cables:
				_cables.queue_free()
				_cables = null
			actif.capot = false
			ma.ouvrir_capot(false)
		"roue:1":
			voiture.hauteur_imposee = 0.16
		"roue:2":
			c.roues[1].visible = false
			_affaisse.visible = false
		"roue:3":
			c.roues[1].visible = true
			c.roues[1].position.y = (c.ancres.hubFR as Vector3).y
			_pneu_a_plat = false
		"roue:4":
			voiture.hauteur_imposee = NAN


func _remettre_debout() -> void:
	if is_instance_valid(voiture):
		voiture.hauteur_imposee = NAN
		voiture.carrosserie.roues[1].visible = true
		if _pneu_a_plat:
			_affaisse.visible = true
	if _cables:
		_cables.queue_free()
		_cables = null
		ma.ouvrir_capot(false)


## Câbles rouge et noir d'un capot à l'autre, qui pendent un peu.
func _tracer_cables() -> void:
	var mesh := ArrayMesh.new()
	var a: Vector3 = voiture.carrosserie.to_global(voiture.carrosserie.ancre("battery"))
	var b: Vector3 = jeu.voiture.carrosserie.to_global(jeu.voiture.carrosserie.ancre("battery"))
	for k in 2:
		var pts := PackedVector3Array()
		for n in 17:
			var t := n / 16.0
			pts.append(a.lerp(b, t) + Vector3(0.12 * k, 0.12 - minf(0.75, a.distance_to(b) * 0.12) * sin(PI * t), 0.08 * k))
		GeoVoiture.tube(pts, 0.014, 6).vers_surface(mesh, MateriauxVoiture.uni(Color(0.8, 0.06, 0.05) if k == 0 else Color(0.03, 0.03, 0.035), 0.5))
	_cables = MeshInstance3D.new()
	_cables.mesh = mesh
	_decor.add_child(_cables)


func _fin_procedure() -> void:
	var fautes := procedure.fautes
	procedure = null
	var gain := prix(fautes)
	Partie.gagner(gain, "Dépannage : " + str(actif.nom))
	jeu.atelier.ajouter_xp(panne().comp, float(panne().xp))
	_remercier(gain, fautes)


func _remercier(gain: float, fautes: int) -> void:
	var a := jeu.atelier
	stats.aidees = int(stats.aidees) + 1
	var plus := _pourboire(gain)
	stats.gains = float(stats.gains) + gain + plus
	a.reputation = clampf(ReglesAtelier.r2(a.reputation + (0.8 if fautes > 0 else 1.6)), 0.0, 100.0)
	var fidele := _rng.randf() < 0.3
	if fidele:
		fideles.append({"nom": actif.nom, "jour": Partie.jour})
		stats.fideles = int(stats.fideles) + 1
	Interface.notifier(ReglesAtelier.accord(actif.nom, "%s repart, soulagé(e) : « Merci infiniment ! »%s%s%s") % [actif.nom, " Votre triangle l’a rassuré : %s de pourboire." % Partie.euros(plus) if plus > 0.0 else "", " Quelques erreurs ont réduit votre récompense." if fautes > 0 else "", ReglesAtelier.accord(actif.nom, " Il/elle passera sûrement au garage.") if fidele else ""], "bien")
	Partie.emettre("depannage:fini", {"id": actif.id, "nom": actif.nom, "gain": gain})
	_faire_repartir()


# ═══════════ Remorquer, appeler, refuser ═══════════

## Remorque jusqu'au garage où l'on travaille : l'automobiliste en devient un client. Renvoie la raison du refus, ou "".
func remorquer() -> String:
	var p := panne()
	var a := jeu.atelier
	if p.is_empty() or (p.garage as Array).is_empty():
		return "Cette voiture ne se remorque pas jusqu’à un garage."
	if ma.outil("sangle") < 1:
		return "Il vous faut une sangle de remorquage dans le coffre (Pièces Auto Express, équipement de dépannage)."
	if trop_loin() != "":
		return "Rapprochez votre voiture de la sienne pour l’attacher."
	var z := a.zone_emploi()
	var g: GarageAtelier = a.garages.get(z)
	if g == null or a._en_cours(z).size() >= ReglesAtelier.voitures_max(g.capacite, a.niveau_max()) or g.place_libre(jeu.voitures) < 0:
		return "Vous n’avez pas de garage où l’emmener : il faut y travailler (ou l’avoir à soi) et une place de libre."
	var nom := str(actif.nom)
	var mdl := str(actif.mdl)
	var couleur := int(actif.couleur)
	var gratif := float(_rng.randi_range(12, 25))
	var plus := _pourboire(gratif)
	_tout_retirer()
	var o := a.faire_venir_client(true, {"travaux": (p.garage as Array).duplicate(), "client": nom, "mdl": mdl, "couleur": couleur}, z)
	a.avancer_minutes(35)
	# on arrive au garage avec lui
	var i := g.place_libre(jeu.voitures.filter(func(v: Voiture) -> bool: return v != jeu.voiture))
	var porte: Vector2 = Monde.zone(z).get("porte", Vector2(g.cour.get_center()))
	var place: Array = g.places[i] if i >= 0 else [Vector3(porte.x + 6.0, 0, porte.y), 0.0]
	jeu.voiture.placer(place[0], place[1])
	jeu.pieton.placer(g.attente_client + Vector3(0.8, 0, 0.8), 0.0)
	Partie.gagner(gratif, "Remorquage de " + nom)
	stats.remorques = int(stats.remorques) + 1
	stats.gains = float(stats.gains) + gratif + plus
	a.reputation = clampf(ReglesAtelier.r2(a.reputation + 1.5), 0.0, 100.0)
	Interface.notifier(ReglesAtelier.accord(nom, "%s est remorqué(e) %s : sa voiture est maintenant une cliente du garage.") % [nom, StockAtelier.au(g.nom)], "bien")
	return "" if not o.is_empty() else "Le garage n’a pas pu prendre la voiture."


func depanneuse() -> void:
	if actif.is_empty():
		return
	jeu.atelier.avancer_minutes(25)
	var gratif := float(_rng.randi_range(6, 14))
	Partie.gagner(gratif, "Merci de " + str(actif.nom))
	stats.dep = int(stats.dep) + 1
	stats.gains = float(stats.gains) + gratif + _pourboire(gratif)
	jeu.atelier.reputation = clampf(ReglesAtelier.r2(jeu.atelier.reputation + 0.5), 0.0, 100.0)
	jeu.atelier.ajouter_xp(panne().comp, 2.0)
	Interface.notifier("Vous restez avec %s jusqu’à l’arrivée de la dépanneuse." % actif.nom, "bien")
	_tout_retirer()


## Refuser ne coûte rien : quelqu'un d'autre s'en occupera.
func refuser() -> void:
	if actif.is_empty():
		return
	stats.refus = int(stats.refus) + 1
	Interface.notifier("%s fait signe à quelqu’un d’autre." % actif.nom, "info")
	retirer()


## Laisser en plan un travail commencé : aucune pénalité, une dépanneuse emmène la voiture.
func abandonner() -> void:
	var o := ordre()
	if o.is_empty():
		return
	stats.refus = int(stats.refus) + 1
	voiture = null
	for g: GestesTravail in jeu.atelier.familles_de(o):
		g.arreter()
	jeu.atelier._gestes.erase(o.id)
	jeu.interactions.retirer_par_nom("atelier:%s:" % o.id)
	jeu.atelier._fin_client(o)
	Interface.notifier("%s fait emmener sa voiture par une dépanneuse. Sans rancune." % actif.nom, "info")
	_tout_retirer()


# ═══════════ Départ et ménage ═══════════

## La scène se termine : la voiture reste jusqu'à ce que le joueur soit loin (elle ne disparaît pas sous ses yeux).
func retirer() -> void:
	if actif.is_empty():
		return
	_partis.append({"voiture": voiture, "conducteur": _conducteur, "decor": _decor, "pilote": null})
	voiture = null
	_conducteur = null
	_decor = null
	_oublier()


func _faire_repartir() -> void:
	_ouverture = 0.0
	if is_instance_valid(voiture):
		voiture.carrosserie.regler_capot(0.0)
		_eteindre(voiture)
		var pilote := ConducteurAuto.new()
		add_child(pilote)
		pilote.vitesse_finale = 30.0
		pilote.recul = _recul(voiture)
		var trajet := _chemin_depart(voiture.global_position)
		pilote.demarrer(voiture, trajet)
		var parti := {"voiture": voiture, "conducteur": null, "decor": null, "pilote": pilote}
		_partis.append(parti)
		pilote.termine.connect(func() -> void: parti.fini = true, CONNECT_ONE_SHOT)
	if is_instance_valid(_conducteur):
		_conducteur.queue_free()
	if is_instance_valid(_decor):
		_decor.queue_free()
	voiture = null
	_conducteur = null
	_decor = null
	_oublier()


func _eteindre(v: Voiture) -> void:
	for f in v.carrosserie.suspendu.find_children("Detresse*", "", true, false):
		f.queue_free()


## Une voiture est garée juste devant (celle du joueur, pour les câbles) : il faut d'abord reculer un peu.
func _recul(v: Voiture) -> float:
	var avant := Vector3(sin(_cap), 0, cos(_cap))
	for x: Voiture in jeu.voitures:
		var d := x.global_position - v.global_position
		if x != v and d.dot(avant) > 0.0 and d.dot(avant) < 13.0 and absf(d.dot(Vector3(avant.z, 0, -avant.x))) < 2.3:
			return 7.0
	return 0.0


## Pour repartir : rejoindre la voie, puis tout droit.
func _chemin_depart(p: Vector3) -> Array[Vector3]:
	var cap := _cap
	var avant := Vector3(sin(cap), 0, cos(cap))
	var gauche := Vector3(cos(cap), 0, -sin(cap)) * (Ville.STATIONNEMENT - Circulation.VOIE)
	if is_instance_valid(voiture) and _recul(voiture) > 0.0:
		var serre: Array[Vector3] = [p + avant * 1.0 + gauche * 1.35, p + avant * 14.0 + gauche * 1.35, p + avant * 40.0 + gauche, p + avant * 85.0 + gauche]
		return serre
	var l: Array[Vector3] = [p + avant * 11.0 + gauche, p + avant * 30.0 + gauche, p + avant * 75.0 + gauche]
	return l


func _oublier() -> void:
	actif = {}
	_cables = null
	procedure = null
	_point.global_position = LOIN
	_ranger_cric()
	prochain = jeu.atelier.t_abs() + _rng.randi_range(120, 360)


func _liberer(x: Dictionary) -> void:
	for k: String in ["pilote", "conducteur", "decor"]:
		if x.get(k) != null and is_instance_valid(x[k]):
			(x[k] as Node).queue_free()
	if x.voiture != null and is_instance_valid(x.voiture):
		jeu.retirer_voiture(x.voiture)


func _tout_retirer() -> void:
	if actif.is_empty():
		return
	_liberer({"voiture": voiture, "conducteur": _conducteur, "decor": _decor})
	voiture = null
	_conducteur = null
	_decor = null
	_oublier()


# ═══════════ Le temps qui passe ═══════════

func _process(delta: float) -> void:
	var m := int(jeu.atelier.t_abs())
	if m != _minute:
		_minute = m
		_chaque_minute()
	for x: Dictionary in _partis.duplicate():
		var loin: bool = not is_instance_valid(x.voiture) or _joueur().distance_to((x.voiture as Voiture).global_position) > 90.0
		if loin or x.get("fini", false):
			_partis.erase(x)
			_liberer(x)
	_t += delta
	_feux.emission_energy_multiplier = 3.0 if fmod(_t, 0.9) < 0.45 else 0.05
	if is_instance_valid(voiture) and not actif.is_empty():
		var p := voiture.global_position      # poussée par le joueur : l'histoire suit la voiture
		actif.pos = [p.x, p.z]
		actif.cap = voiture.physique.ry
		_cap = actif.cap
		if _pneu_a_plat:
			voiture.carrosserie.suspendu.rotation = Vector3(voiture._tangage + 0.016, 0, voiture._roulis + 0.026 * signf(voiture.carrosserie.roues[1].position.x) * -1.0)
		if ordre().is_empty():
			var but := 1.0 if actif.capot else 0.0
			if _ouverture != but:
				_ouverture = move_toward(_ouverture, but, delta * 2.0)
				voiture.carrosserie.regler_capot(_ouverture)
	if is_instance_valid(_conducteur):
		var loin := distance()
		if loin < 60.0:
			_conducteur.regard = _joueur()
		# il fait de grands signes quand on approche, tant que personne ne s'occupe de lui
		_conducteur.pose = "salue" if loin < 60.0 and loin > 5.0 and actif.get("etat", "") == "attend" else "idle"


func _chaque_minute() -> void:
	var a := jeu.atelier
	if int(a.stats.rendues) < 1:
		return
	var t := a.t_abs()
	if prochain < 0.0:
		prochain = t + _rng.randi_range(150, 400)
	if not actif.is_empty():
		var age := t - float(actif.depuis)
		if actif.etat == "attend" and ordre().is_empty() and procedure == null and (age > 300.0 or (age > 90.0 and distance() > 260.0)):
			retirer()        # quelqu'un d'autre s'est arrêté
	elif not PrechauffageVoitures.pret(jeu):
		return
	elif hasard and t >= prochain and jeu.ciel.dedans < 0.5 and creer().is_empty():
		prochain = t + 20.0
	_fidele()


## Un automobiliste dépanné repasse un jour au garage : un client ordinaire (une chance sur deux chaque matin).
func _fidele() -> void:
	var a := jeu.atelier
	if not PrechauffageVoitures.pret(jeu):
		return
	if fideles.is_empty() or int(fideles[0].jour) >= Partie.jour or not a.ouvert() or a.zone_emploi() == "":
		return
	var f: Dictionary = fideles[0]
	f.jour = Partie.jour
	var z := a.zone_emploi()
	var g: GarageAtelier = a.garages.get(z)
	if _rng.randf() > 0.5 or g == null or g.place_libre(jeu.voitures) < 0 or a._en_cours(z).size() >= ReglesAtelier.voitures_max(g.capacite, a.niveau_max()):
		return
	fideles.pop_front()
	if not a.faire_venir_client(false, {"client": f.nom}, z).is_empty():
		Interface.notifier("%s, que vous aviez dépanné, repasse au garage avec sa voiture." % f.nom, "bien")


# ═══════════ Carte et sauvegarde ═══════════

func dessiner_carte(plan: PlanCarte) -> void:
	if actif.is_empty():
		return
	var c := plan.vers_ecran(Vector2(float(actif.pos[0]), float(actif.pos[1])))
	var r := 8.0 if plan.mini else 10.0
	for k: Array in [[r + 2.0, Color(0.1, 0.05, 0.0)], [r, Color("ff9a1a")]]:
		plan.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -k[0]), c + Vector2(k[0] * 0.95, k[0] * 0.75), c + Vector2(-k[0] * 0.95, k[0] * 0.75)]), k[1])


func ecrire() -> Dictionary:
	return {"v": 1, "actif": actif.duplicate(true), "stats": stats.duplicate(), "fideles": fideles.duplicate(true), "prochain": prochain}


func lire(d: Dictionary) -> void:
	var o := ordre()
	if not o.is_empty():
		voiture = null
		jeu.atelier._fin_client(o)
	_tout_retirer()
	for x: Dictionary in _partis:
		_liberer(x)
	_partis.clear()
	stats = stats_neuves()
	stats.merge(d.get("stats", {}), true)
	fideles = (d.get("fideles", []) as Array).duplicate(true)
	prochain = float(d.get("prochain", -1.0))
	var a: Dictionary = d.get("actif", {})
	if PANNES.has(a.get("id", "")) and not Catalogues.voiture(str(a.get("mdl", ""))).is_empty():
		actif = a.duplicate(true)
		_batir()
