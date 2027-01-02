class_name Voiture
extends CharacterBody3D
## Une voiture : physique de conduite (PhysiqueVoiture, portée de la version web), carrosserie, son, phares.
## Le joueur peut la conduire ; sinon elle reste garée (frein à main) ou suit une commande externe (client, tests).
##
## Le déplacement horizontal vient de la physique ; les collisions contre les murs passent par le moteur physique
## de Godot (move_and_collide) puis sont rendues à la physique comme une impulsion (rebond doux, rotation si le choc
## est décentré). La hauteur suit le sol (trottoirs, pont élévateur), la caisse plonge et prend du roulis.

signal choc(vitesse: float)

const FICHE := preload("res://scripts/vehicule/fiche_compacte.gd")

@export var couleur := Color(0.13, 0.32, 0.62)
var fiche: Dictionary = FICHE.FICHE  ## fiche au format du catalogue web (Catalogues.voiture(id))
@export var modele_id := "compacte"  ## identifiant du modèle (catalogue web), « compacte » pour la voiture générique
var reglages := {}                  ## réglages de conduite (MW.drv : tuning, js/58) passés à PhysiqueVoiture.creer
var degrade := {}                   ## mode dégradé d'une panne : {eng, vm (km/h), grip, brk, cle} ; vide = voiture saine
var physique: PhysiqueVoiture
var carrosserie: Carrosserie
var plaque := ""                   ## immatriculation (celle de la fiche du client) ; "" : numéro au hasard
var son: SonMoteur
var _sous_les_roues: Array[float] = []      ## hauteur du sol sous chaque roue, à l'image d'avant
var pilote := false                 ## le joueur est au volant
var commande_externe := {}          ## si non vide : {gaz, volant, frein} imposés (client, tests)
var phares_allumes := false
var appel_phares := 0.0          ## s : de jour, un appui fait un simple appel de phares
var pleins_phares := false       ## au choix du conducteur, feux allumés seulement (Jeu) ; éteints avec eux
var hauteur_imposee := NAN          ## pont élévateur : hauteur du sol sous la voiture (NAN = sol de la ville)
var sol: Callable                   ## fonction (x, z) → hauteur du sol
var nom_affiche := "Compacte"
var verrouillee := false            ## voiture d'un client pas encore confiée : on ne peut pas y monter
var kilometres := 0.0

var _angle_roues := 0.0
var _y := 0.0
var _tangage := 0.0
var _roulis := 0.0
var _au_repos_depuis := 0.0
var _forme: CollisionShape3D
var choc_recent := 0.0              ## vitesse (m/s) du dernier choc, lue puis remise à zéro par la caméra (secousse)


## Pannes qui ne coupent jamais le moteur : la voiture passe en mode dégradé pour rejoindre un garage (js/63b PANNES).
## eng = part de la puissance, vm = vitesse maxi (km/h), grip = adhérence.
const PANNES := {
	"huile": {"eng": 0.4, "vm": 50.0, "grip": 1.0},
	"surchauffe": {"eng": 0.5, "vm": 60.0, "grip": 1.0},
	"crevaison": {"eng": 1.0, "vm": 40.0, "grip": 0.8},
	"batterie": {"eng": 0.75, "vm": 70.0, "grip": 1.0},
}


func _ready() -> void:
	# modèle choisi avant l'entrée dans la scène (Voiture.new(), modele_id = …) : sa fiche du catalogue
	if modele_id != "compacte" and fiche == FICHE.FICHE:
		var f := Catalogues.fiche_physique(modele_id)
		if not f.is_empty():
			fiche = f
			nom_affiche = str(f.get("nom_complet", modele_id))
	physique = _creer_physique()
	_construire_carrosserie()
	collision_layer = Outils3D.COUCHE_VOITURES
	collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
	_forme = CollisionShape3D.new()
	_forme.name = "Forme"
	_forme.shape = BoxShape3D.new()
	add_child(_forme)
	_ajuster_forme()
	safe_margin = 0.02
	son = SonMoteur.new()
	son.name = "Son"
	son.position = Vector3(0, 0.6, 1.4)
	add_child(son)
	son.regler_moteur(physique.gmp, fiche)
	physique.placer(position.x, position.z, rotation.y)
	_y = position.y


## Carrosserie du modèle : celle du lot Voitures si elle sait construire ce modèle (construire_modele), sinon la
## carrosserie générique aux dimensions de la fiche.
func _construire_carrosserie() -> void:
	if carrosserie:
		remove_child(carrosserie)
		carrosserie.queue_free()
	carrosserie = Carrosserie.new()
	carrosserie.name = "Carrosserie"
	add_child(carrosserie)
	if modele_id != "compacte" and carrosserie.has_method("construire_modele"):
		carrosserie.call("construire_modele", modele_id, couleur)
	else:
		carrosserie.construire(couleur, physique.L, physique.W, physique.WB, fiche)


## Boîte de collision aux dimensions de la caisse.
func _ajuster_forme() -> void:
	(_forme.shape as BoxShape3D).size = Vector3(physique.W, 1.05, physique.L)
	_forme.position = Vector3(0, 0.78, 0.06)


func _creer_physique() -> PhysiqueVoiture:
	var r := reglages.duplicate()
	if not degrade.is_empty():
		var d := degrade.duplicate()
		d.vm = float(d.get("vm", 0.0)) / 3.6          # la physique attend des m/s (js/63b : vm / 3.6)
		r.degrade = d
	return PhysiqueVoiture.creer(fiche, r)


## Recrée la physique (après un changement de fiche, de réglages ou de panne) sans arrêter la voiture.
func _rebatir_physique() -> void:
	var ancien := physique
	physique = _creer_physique()
	if ancien:
		physique.placer(ancien.x, ancien.z, ancien.ry)
		physique.u = ancien.u
		physique.w = ancien.w
		physique.r = ancien.r
		physique.gmp.rapport = ancien.gmp.rapport
		physique.gmp.rpm = ancien.gmp.rpm
	if son:
		son.regler_moteur(physique.gmp, fiche)


## Numéro écrit sur les plaques, déjà posées ou à venir.
func immatriculer(numero: String) -> void:
	plaque = numero
	if carrosserie:
		for txt in carrosserie.find_children("Numero", "Label3D", true, false):
			(txt as Label3D).text = numero


## Change de modèle d'après le catalogue web (id de Catalogues.voiture). La carrosserie propre au modèle est l'affaire
## du lot Voitures (Carrosserie.construire_modele) ; ici, physique, son et nom.
func changer_modele(id: String) -> bool:
	var f: Dictionary = FICHE.FICHE.duplicate(true) if id == "compacte" else Catalogues.fiche_physique(id)
	if f.is_empty():
		return false
	modele_id = id
	fiche = f
	nom_affiche = str(f.get("nom_complet", id)) if id != "compacte" else "Compacte"
	_rebatir_physique()
	if is_inside_tree() and carrosserie:
		_construire_carrosserie()
		_ajuster_forme()
	Partie.emettre("conduite:modele", {"voiture": self, "id": id})
	return true


## Mode dégradé d'une panne (js/63b) : « huile », « surchauffe », « crevaison », « batterie », ou "" pour réparer.
## Le moteur ne s'arrête jamais : puissance réduite et vitesse plafonnée, assez pour rejoindre un garage.
func regler_panne(cause: String) -> void:
	if cause == "":
		regler_degrade({})
		return
	var d: Dictionary = PANNES.get(cause, {}).duplicate()
	d.cle = cause
	regler_degrade(d)


## Mode dégradé brut {eng, vm (km/h), grip, brk, cle} (MW.drv.degrade) ; {} = voiture saine.
func regler_degrade(d: Dictionary) -> void:
	if d == degrade:
		return
	degrade = d.duplicate()
	if physique:
		_rebatir_physique()
	if son:
		son.panne = str(degrade.get("cle", ""))
	Partie.emettre("conduite:degrade", {"voiture": self, "degrade": degrade})


## Réglages de conduite (tuning) : {ch, nm, mass, vm, acc, brk, turn, grip, trac, demul, trainee, appui…}.
func regler_reglages(r: Dictionary) -> void:
	reglages = r.duplicate()
	if physique:
		_rebatir_physique()


## Place la voiture (arrêtée) à cet endroit, ce cap.
func placer(pos: Vector3, cap: float) -> void:
	position = pos
	rotation = Vector3(0, cap, 0)
	physique.placer(pos.x, pos.z, cap)
	_y = pos.y


func vitesse_kmh() -> float:
	return physique.vitesse_kmh()


func _entree() -> Dictionary:
	if not commande_externe.is_empty():
		return commande_externe
	if pilote and not Interface.bloque_le_jeu():
		var accel := maxf(Input.get_action_strength("avancer"), Input.get_action_strength("accelerer"))
		var frein := maxf(Input.get_action_strength("reculer"), Input.get_action_strength("freiner"))
		return {
			"gaz": accel - frein,
			"volant": Input.get_axis("gauche", "droite"),
			"frein": Input.is_action_pressed("frein_main"),
			"aides": Reglages.aides,
		}
	return {"gaz": 0.0, "volant": 0.0, "frein": true}


func _physics_process(delta: float) -> void:
	var entree := _entree()
	var p := physique
	# voiture garée et immobile : rien à calculer
	var immobile := absf(p.u) < 0.01 and absf(p.w) < 0.01 and absf(p.r) < 0.01
	if not pilote and commande_externe.is_empty() and immobile:
		_au_repos_depuis += delta
		son.actif = false
		son.vitesse = 0.0
		if _au_repos_depuis > 0.5:
			_suivre_sol(delta)
			return
	else:
		_au_repos_depuis = 0.0
	var avant := Vector3(p.x, 0, p.z)
	# boîte : le joueur choisit ses rapports si la boîte manuelle est réglée (les clients et les tests : automatique)
	p.gmp.manuel = (pilote and commande_externe.is_empty() and Reglages.boite_manuelle) or bool(commande_externe.get("manuel", false))
	if p.gmp.manuel and not Interface.bloque_le_jeu():
		if Input.is_action_just_pressed("rapport_plus"):
			p.gmp.demander(1)
		elif Input.is_action_just_pressed("rapport_moins"):
			p.gmp.demander(-1)
	p.pas(entree, delta)
	if not pilote and commande_externe.is_empty():
		# sans conducteur : la voiture s'arrête doucement
		p.u = move_toward(p.u, 0.0, 6.0 * delta)
		p.w = move_toward(p.w, 0.0, 6.0 * delta)
		p.r = move_toward(p.r, 0.0, 3.0 * delta)
	# déplacement avec collisions
	rotation.y = p.ry
	var mouvement := Vector3(p.x - position.x, 0, p.z - position.z)
	var collision := move_and_collide(mouvement)
	if collision:
		var n := collision.get_normal()
		n.y = 0.0
		if n.length() > 0.01:
			n = n.normalized()
			var rc := collision.get_position() - global_position
			var autre := collision.get_collider()
			var vitesse_choc := 0.0
			if autre is Voiture:
				# choc entre deux voitures : masses et inerties des deux, les deux tournent si le choc est décentré
				var o := autre as Voiture
				var rb := collision.get_position() - o.global_position
				vitesse_choc = PhysiqueVoiture.choc_deux_voitures(p, o.physique, n.x, n.z, Vector2(rc.x, rc.z), Vector2(rb.x, rb.z))
				o.reveiller()
				if vitesse_choc > 1.5:
					o.choc.emit(vitesse_choc)
					Partie.emettre("conduite:choc", {"voiture": self, "autre": o, "vitesse": vitesse_choc})
			elif autre is UnitePolice:
				vitesse_choc = (autre as UnitePolice).choc_voiture(p, n, collision.get_position(), global_position)
			elif autre is CorpsVoitureVille:
				# voiture de la circulation : impulsion entre les deux masses, calculée par la circulation
				vitesse_choc = (autre as CorpsVoitureVille).choc_voiture(p, n, collision.get_position(), global_position)
			else:
				vitesse_choc = p.impulsion(n.x, n.z, rc.x, rc.z, 0.2)
			if vitesse_choc > 1.5:
				choc_recent = maxf(choc_recent, vitesse_choc)
				choc.emit(vitesse_choc)
				if vitesse_choc > 1.5 and (son._choc < 0.001 or vitesse_choc > 4.0):
					son.choquer(vitesse_choc)
				if pilote:
					# retour de force à la manette : secousse proportionnelle au choc
					var f := clampf(vitesse_choc / 12.0, 0.2, 1.0)
					Input.start_joy_vibration(0, f * 0.6, f, 0.25 + 0.3 * f)
			# on glisse le long de l'obstacle pour le reste du mouvement
			var reste := collision.get_remainder().slide(n)
			move_and_collide(reste)
	p.x = position.x
	p.z = position.z
	kilometres += Vector2(p.x - avant.x, p.z - avant.z).length() / 1000.0
	_suivre_sol(delta)
	_animer(entree, delta)


## Sort la voiture garée de son repos (elle vient d'être heurtée) : sa physique reprend à l'image suivante.
func reveiller() -> void:
	_au_repos_depuis = 0.0


## Reçoit un changement de vitesse (m/s, monde) d'un choc.
func pousser(dv: Vector3) -> void:
	var p := physique
	var s := sin(p.ry)
	var c := cos(p.ry)
	var vx := p.u * s + p.w * c + dv.x
	var vz := p.u * c - p.w * s + dv.z
	p.u = vx * s + vz * c
	p.w = vx * c - vz * s
	_au_repos_depuis = 0.0


## Hauteur de la caisse : moyenne des quatre roues sur le sol (trottoirs), ou le pont élévateur.
func _suivre_sol(delta: float) -> void:
	var cible := 0.0
	var tangage_sol := 0.0
	var roulis_sol := 0.0
	if not is_nan(hauteur_imposee):
		cible = hauteur_imposee
	elif sol.is_valid():
		var b := global_transform.basis
		var av := physique.WB * 0.5
		var demi := carrosserie.voie * 0.5
		var h := []
		for o: Vector3 in [Vector3(demi, 0, av), Vector3(-demi, 0, av), Vector3(demi, 0, -av), Vector3(-demi, 0, -av)]:
			var q := global_position + b * o
			h.append(float(sol.call(q.x, q.z)))
		if pilote and _sous_les_roues.size() == 4:      # une bordure franchie : la marche la plus haute des quatre roues
			var marche := 0.0
			for i in 4:
				marche = maxf(marche, absf(float(h[i]) - _sous_les_roues[i]))
			if marche > 0.06 and marche < 0.5:
				son.cogner(marche, absf(physique.u))
		_sous_les_roues.assign(h)
		cible = (h[0] + h[1] + h[2] + h[3]) * 0.25
		tangage_sol = atan2((h[0] + h[1]) - (h[2] + h[3]), 2.0 * physique.WB)
		roulis_sol = atan2((h[0] + h[2]) - (h[1] + h[3]), 2.0 * carrosserie.voie)
	_y = cible if absf(_y - cible) > 0.5 else lerpf(_y, cible, minf(1.0, delta * 14.0))
	position.y = _y
	# tangage et roulis dus au sol (bordure) : on incline tout le véhicule
	rotation.x = lerpf(rotation.x, -tangage_sol, minf(1.0, delta * 12.0))
	rotation.z = lerpf(rotation.z, roulis_sol, minf(1.0, delta * 12.0))


func _animer(entree: Dictionary, delta: float) -> void:
	var p := physique
	_angle_roues += p.u * delta / carrosserie.rayon_roue
	_angle_roues = fmod(_angle_roues, TAU)
	var freine := float(entree.get("gaz", 0.0)) < -0.05 and p.u > 0.4
	appel_phares = maxf(0.0, appel_phares - delta)
	carrosserie.animer(p.steer, _angle_roues, p.volant, freine, phares_allumes or appel_phares > 0.0, pleins_phares or appel_phares > 0.0)
	carrosserie.regler_compteurs(vitesse_kmh(), p.gmp.rpm if (pilote or not commande_externe.is_empty()) else 0.0)
	# transfert de charge visible : la caisse plonge au freinage, s'accroupit à l'accélération, prend du roulis en virage
	# js/40s : ≈ 2° de roulis et 1,2° de tangage par g ; une suspension plus ferme (réglage « turn ») réduit les deux
	var fermete := maxf(0.6, float(reglages.get("turn", 1.0)))
	var t_cible := clampf(-0.021 * p.ax / 9.81 / fermete, -0.06, 0.06)
	var r_cible := clampf(0.035 * p.ay / 9.81 / (fermete * fermete), -0.06, 0.06)
	var k := 1.0 - exp(-7.0 * delta)
	_tangage += (t_cible - _tangage) * k
	_roulis += (r_cible - _roulis) * k
	carrosserie.suspendu.rotation = Vector3(_tangage, 0, _roulis)
	# son
	son.du_joueur = pilote
	son.actif = pilote or not commande_externe.is_empty()
	son.rpm = p.gmp.rpm if son.actif else 0.0
	# pied levé le temps d'un passage de rapport (js/40w) : c'est ce creux qu'on entend entre deux rapports
	son.charge = clampf(float(entree.get("gaz", 0.0)), 0.0, 1.0) * (0.15 if p.gmp.en_passage > 0.0 else 1.0)
	son.frein = clampf(-float(entree.get("gaz", 0.0)), 0.0, 1.0) if p.u > 0.4 else 0.0
	son.vitesse = absf(p.u)
	son.limiteur = not p.gmp.ev and p.gmp.rpm > p.gmp.rouge * 0.985 and float(entree.get("gaz", 0.0)) > 0.5
	son.passage = p.gmp.en_passage > 0.0
	son.glissement = p.slip if son.actif else 0.0
	# manette : légère vibration quand les pneus crissent (au volant seulement)
	if pilote and son.crissement > 0.15:
		Input.start_joy_vibration(0, 0.25 * son.crissement, 0.0, 0.1)
	son.klaxon = pilote and Input.is_action_pressed("klaxon")


## Rapport engagé lisible : « 1 » à « 6 » (« M3 » en boîte manuelle), « R » en marche arrière, « N » à l'arrêt.
func rapport_texte() -> String:
	var g := physique.gmp
	if g.rapport < 0:
		return "R"
	if absf(physique.u) < 0.3 and float(_entree().get("gaz", 0.0)) <= 0.05 and not g.manuel:
		return "N"
	return ("M" if g.manuel else "") + str(g.rapport)


## Point de sortie du conducteur (côté gauche, porte conducteur) ; à droite si la gauche est bloquée.
func point_de_sortie(espace: PhysicsDirectSpaceState3D) -> Vector3:
	var b := global_transform.basis
	for cote: float in [1.0, -1.0]:
		var p := global_position + b.x * cote * (physique.W * 0.5 + 0.55) + b.z * 0.1
		p.y = global_position.y
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.3
		q.shape = s
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.9, 0))
		q.collision_mask = Outils3D.COUCHE_MURS | Outils3D.COUCHE_VOITURES
		if espace.intersect_shape(q, 1).is_empty():
			return p
	return global_position + b.z * (physique.L * 0.5 + 0.8)
