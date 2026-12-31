class_name Circulation
extends Node3D
## Vie de la ville (portage de js/53, MWV) : voitures de la circulation et piétons.
##
## Voitures : elles roulent à droite sur leur voie (3,2 m de l'axe), s'arrêtent aux feux (FeuxVille), tournent aux
## carrefours en suivant une courbe, freinent derrière une voiture plus lente, devant un piéton, une voiture garée ou le
## joueur, cèdent le passage en tournant à gauche, et klaxonnent si on les gêne ou si on les heurte. Une voiture heurtée
## par le joueur reçoit l'impulsion du choc (masses des deux voitures) et s'arrête un moment.
## Piétons : ils marchent sur les trottoirs (graphe de trottoirs et de passages piétons), traversent quand les voitures ont
## le rouge, s'arrêtent devant une vitrine ou pour discuter, s'écartent du joueur et des voitures.
##
## Performance : rien n'est simulé loin du joueur (piétons au-delà de 85 m, voitures au-delà de 150 m : retirés et
## replacés près de lui, hors de sa vue si possible) ; tout est dessiné en MultiMesh (une carrosserie par modèle de la
## flotte, 12 au plus, roues, piétons en un seul maillage animé par son shader). Le nombre de voitures et de piétons suit la qualité graphique
## et l'heure. Chaque voiture a un corps cinématique (AnimatableBody3D) : elle est solide pour le joueur.
##
## API (tests) : etape(dt) avance la simulation ; stats() ; imposer_densite(pietons, voitures) ; poser_voiture(o, ax, dir,
## s, v) ; poser_pieton(x, z) ; vider() ; feux ; voitures / pietons (données en lecture).

const RX := Monde.RX
const RZ := Monde.RZ
const FIN := 282.0           ## bout des rues pour les voitures
const PORTE := 300.0         ## porte de la ville : la rue centrale (ax = 1) y devient une nationale
const TROTTOIR := 8.5        ## axe des trottoirs
const VOIE := 3.2            ## axe des voies (on roule à droite)
const FREINAGE_URGENCE := 12.0   ## m/s² : devant le joueur à pied
const CARREFOUR := 7.0       ## demi-largeur du carrefour
const DECALAGE_MAX := 1.0      ## m : jusqu'où l'on se décale à gauche dans sa voie devant une voiture garée qui dépasse (ligne blanche non franchie)
const ARRET := 11.2          ## ligne d'arrêt (distance au centre du carrefour)
const R_PIETON := 85.0
const R_VOITURE := 175.0     ## au-delà, la voiture est retirée
const A_VUE := 150.0         ## dans le champ de vision, rien n'apparaît ni ne disparaît plus près
const MAX_P := 80
const MAX_V := 56            ## 50 voulues au plus, et de la place pour celles qui arrivent des régions
const FLOTTE := 12
const PAS_TAMPON := 20       ## flottants par piéton dans MultiMesh.buffer
## [piétons, voitures] voulus selon la qualité (Basse, Moyenne, Haute, Ultra) ; Ultra = densité maximale du PLAN.
const DENSITES := [[14, 8], [30, 16], [48, 24], [80, 50]]
## densité selon l'heure (js/53 : PD, CD)
const PD := [[0, .08], [5, .1], [6.5, .35], [8, 1], [9.5, .8], [11.5, .9], [13, 1], [15, .8], [17, 1], [19, .9], [20.5, .4], [22, .2], [24, .08]]
const CD := [[0, .25], [5, .25], [6.5, .55], [8, 1], [10, .75], [12, .9], [14, .75], [17, 1], [19, .85], [21, .5], [24, .25]]
const COULEURS_VOITURES := ["b03030", "2a4a8a", "e0e0e0", "202428", "3a7a4a", "d8a020", "8a8f98", "6a2a5a", "c4c4c0", "7a4a2a",
	"f0f0f0", "1a1a1a", "5a7a9a", "a04020", "9aa4b0", "2f3a4a", "8a1a24"]
const COULEURS_UTILITAIRES := ["f0f0f0", "f0f0f0", "e0e0e0", "c4c4c0", "2a4a8a", "b03030", "8a8f98"]
const PEAUX := ["f0c8a0", "e0b088", "c88c60", "a86c44", "7a4a30", "5a3422", "f4d4b8"]
const CHEVEUX := ["1a1410", "3a2616", "5a3a1c", "8a5a2a", "c8a050", "8a8a8a", "d8d0c0", "602018",
	"8a8a8a", "d8d0c0", "b8b4ac"]   ## les trois dernières : personnes âgées
const HAUTS := ["c8302a", "2a5aa8", "e8e0d0", "2a8a5a", "e0b020", "6a3a8a", "202428", "e87a2a", "8ab0d0", "d870a0", "5a6a2a", "9a9a9a", "f4f0e6", "3a3a5a"]
const BAS := ["2a3a5a", "1c1c20", "4a4036", "6a5a46", "8a8070", "3a4a6a", "5a2a2a", "2a2a3a", "6a7a8a"]
const CHAUSSURES := ["1a1a1a", "3a2a1c", "e8e8e8", "2a3a6a", "5a1a1a"]
const CASQUETTES := ["c8302a", "2a5aa8", "202428", "e0b020", "2a8a5a"]
const SACS := ["3a2a1c", "1c1c20", "8a3a2a", "2a4a7a", "c8b080"]

var jeu: Jeu
var feux := FeuxVille.new()
var qualite := 2
var auto := true                    ## faux : la simulation n'avance que par etape() (tests)
var joueur_fixe := Vector3.INF      ## tests : position imposée du joueur (sinon : jeu)
var voitures: Array[Dictionary] = []
var pietons: Array[Dictionary] = []
var noeuds: Array[Dictionary] = []  ## graphe des piétons : {x, z, adj: [indices d'arêtes]}
var aretes: Array[Dictionary] = []  ## {a, b, ux, uz, len, genre ("w" trottoir, "c" passage), o (rue traversée), bx, bz}
var accidents := 0                  ## chevauchements entre voitures de la ville (contrôlés si controle_accidents)
var supplement_regions: Array = []  ## voitures des régions (lot 11), même format : obstacles pour la police
var supplement: Array = []          ## autres voitures à éviter (police) : [{x, z, ry, L, W, v, depasse: false}]
var vers_regions: Callable           ## (voiture) → bool : la nationale reprend la voiture à la porte (TraficRegions)
var controle_accidents := false     ## tests : compte les chevauchements à chaque pas
var bloquees_max := 0.0             ## plus long blocage d'une voiture hors feu (s)
var klaxons := 0
var temps := 0.0

var _force: Array = []
var _rng := RandomNumberGenerator.new()
var _flotte: Array[Dictionary] = []
var _mm_caisses := {}               ## id du modèle → MultiMeshInstance3D
var _mm_roues: MultiMeshInstance3D
var corps := CorpsVille.new()       ## vrais modèles pour les voitures proches
var vraies := [0, 0, 0]             ## voitures dessinées à cette image dans chaque finesse de CorpsVille
var _mm_vraies := {}                ## "finesse|id" → MultiMeshInstance3D
var _mm_roues_vraies: MultiMeshInstance3D
var _mm_roues_legeres: MultiMeshInstance3D
var ombres: OmbresVille
var _montrees := {}                 ## id du modèle → voitures dessinées à cette image
var foule: FouleAffichee            ## dessin des passants et des habitués, selon ce que voit la caméra
var habitues: Habitues              ## gens assis (terrasses, bancs) et voyageurs des abribus
var _tampon_p := PackedFloat32Array()   ## MultiMesh.buffer des piétons : 12 transformation, 4 couleurs, 4 animation
var _materiau_voitures: ShaderMaterial
var _corps: Array[AnimatableBody3D] = []
var _cercles: Array = []            ## [x, z, rayon, vx, vz, genre, propriétaire] ; genre 0 voiture, 1 piéton, 2 joueur, 3 voiture du joueur
var _grille := {}                   ## Vector2i → indices de _cercles (cases de 12 m)
var _recon := 0.0
var _voulu_p := 0
var _voulu_v := 0
var _joueur := Vector3.ZERO
var _joueur_voiture: Voiture
var _cam_pos := Vector3.ZERO
var _cam_dir := Vector3.FORWARD
var _nuit := 0.0
var _klaxon: KlaxonVille
var _dernier_choc := -9.0
var _par_rue: Array = [[], [], [], [], [], []]   ## voitures de chaque rue (o × 3 + ax), recalculé à chaque pas
var _occupants := {}                ## Vector2i (indices du carrefour) → voitures dans ou près du carrefour
var _pair := false
var _pair_rendu := false


## Tests : graine imposée à la création (flotte et apparitions reproductibles) ; −1 = hasard.
static var graine_imposee := -1


func _ready() -> void:
	name = "Circulation"
	if graine_imposee >= 0:
		_rng.seed = graine_imposee
	else:
		_rng.randomize()
	_graphe_pietons()
	_flotte = _choisir_flotte()
	habitues = Habitues.new(self)
	_construire_rendu()
	for i in MAX_P:
		pietons.append({"i": i, "on": false, "x": 0.0, "z": 0.0, "ry": 0.0, "etat": "marche", "ph": 0.0, "v": 1.3, "t": 0.0})
	for i in MAX_V:
		voitures.append({"i": i, "on": false, "x": 0.0, "z": 0.0, "ry": 0.0, "v": 0.0, "roule": 0.0, "frein": false})
		var c := CorpsVoitureVille.new()
		c.name = "VoitureVille%d" % i
		c.circulation = self
		c.indice = i
		add_child(c)
		_corps.append(c)
	_klaxon = KlaxonVille.new()
	add_child(_klaxon)


## Fin de partie : rien ne survit (les piétons qui discutent se référencent l'un l'autre).
func _exit_tree() -> void:
	for p in pietons:
		p.clear()
	for c in voitures:
		c.clear()
	pietons.clear()
	voitures.clear()
	habitues = null
	_cercles.clear()
	_grille.clear()
	_occupants.clear()
	for l in _par_rue:
		l.clear()


func _physics_process(delta: float) -> void:
	if auto and not get_tree().paused:
		etape(minf(delta, 0.05))


func _process(delta: float) -> void:
	habitues.ecrire(delta)
	_ecrire_instances()


func regler_qualite(q: int) -> void:
	qualite = clampi(q, 0, DENSITES.size() - 1)
	# ombre des piétons (≈ 700 000 primitives de plus à densité maximale) : en Ultra seulement
	foule.regler_ombres(qualite >= 3)
	_recon = 0.0


func regler_nuit(n: float) -> void:
	_nuit = n
	_materiau_voitures.set_shader_parameter("nuit", clampf((n - 0.3) / 0.5, 0.0, 1.0))
	ombres.regler_nuit(n)


## Graine du hasard (tests : résultats reproductibles).
func regler_graine(graine: int) -> void:
	_rng.seed = graine


## Impose le nombre de piétons et de voitures ([] = selon la qualité et l'heure).
func imposer_densite(p: int = -1, v: int = -1) -> void:
	_force = [] if p < 0 else [mini(p, MAX_P), mini(v, MAX_V)]
	_recon = 0.0


func stats() -> Dictionary:
	var np := 0
	var nv := 0
	var mp := 0
	var mv := 0
	for p in pietons:
		if p.on:
			np += 1
			if p.v > 0.2:
				mp += 1
	for c in voitures:
		if c.on:
			nv += 1
			if c.v > 0.5:
				mv += 1
	var appels := _flotte.size() + 3        # modèles de carrosserie, roues, gens de près et de loin
	return {"pietons": np, "voitures": nv, "pietons_en_marche": mp, "voitures_en_mouvement": mv, "voulus_p": _voulu_p,
		"voulus_v": _voulu_v, "appels": appels, "accidents": accidents, "bloquees_max": bloquees_max, "immobiles_max": bloquees_max, "klaxons": klaxons}


func vider() -> void:
	for p in pietons:
		_retirer_pieton(p)
	habitues.vider()
	for c in voitures:
		_retirer_voiture(c)


# ═══════════ Boucle ═══════════

func etape(dt: float) -> void:
	temps += dt
	feux.avancer(dt)
	_lire_joueur()
	_recon -= dt
	if _recon <= 0.0:
		_recon = 0.35
		_cibles()
		_reconcilier()
		if _voulu_p > 0 and jeu and jeu.ville and jeu.ville.mobilier:
			habitues.reconcilier(_places_proches(), fmod(Partie.minute / 60.0, 24.0))
	_construire_cercles()
	# les piétons à plus de 20 m sont simulés une étape sur deux (pas doublé) : moitié moins de calcul, invisible de loin
	_pair = not _pair
	for p in pietons:
		if p.on:
			var loin: bool = absf(p.x - _joueur.x) > 20.0 or absf(p.z - _joueur.z) > 20.0
			if not loin:
				_maj_pieton(p, dt)
			elif (p.i % 2 == 0) == _pair:
				_maj_pieton(p, dt * 2.0)
	_repartir_voitures()
	# voitures à plus de 35 m du joueur : un pas sur deux (pas doublé), alternées par indice
	for c in voitures:
		if c.on:
			var loin: bool = absf(c.x - _joueur.x) > 35.0 or absf(c.z - _joueur.z) > 35.0
			if not loin:
				_maj_voiture(c, dt)
			elif (c.i % 2 == 0) == _pair:
				_maj_voiture(c, dt * 2.0)
	if controle_accidents:
		_controler_accidents()


func _lire_joueur() -> void:
	_joueur_voiture = null
	if joueur_fixe != Vector3.INF:
		_joueur = joueur_fixe
		_cam_pos = joueur_fixe
		_cam_dir = Vector3.FORWARD
		return
	if jeu == null:
		return
	if jeu.mode == "volant" and jeu.voiture_conduite:
		_joueur_voiture = jeu.voiture_conduite
		_joueur = _joueur_voiture.global_position
	else:
		_joueur = jeu.pieton.global_position
	if jeu.camera:
		_cam_pos = jeu.camera.global_position
		_cam_dir = -jeu.camera.global_transform.basis.z
		_cam_dir.y = 0.0
		if _cam_dir.length_squared() > 1e-6:
			_cam_dir = _cam_dir.normalized()


func _visible(x: float, z: float, marge: float) -> bool:
	var d := Vector2(x - _cam_pos.x, z - _cam_pos.z)
	var l := maxf(0.001, d.length())
	return (d.x * _cam_dir.x + d.y * _cam_dir.z) / l > marge


## Peut-on y faire apparaître ou disparaître une voiture sans que le joueur le remarque ?
func _hors_de_vue(x: float, z: float) -> bool:
	return Vector2(x - _cam_pos.x, z - _cam_pos.z).length() > A_VUE or not _visible(x, z, 0.3)


static func _interp(tab: Array, h: float) -> float:
	for i in range(1, tab.size()):
		if h <= tab[i][0]:
			var a: Array = tab[i - 1]
			var b: Array = tab[i]
			return a[1] + (b[1] - a[1]) * (h - a[0]) / (b[0] - a[0])
	return tab[tab.size() - 1][1]


func _cibles() -> void:
	var q: Array = DENSITES[qualite]
	var h := fmod(Partie.minute / 60.0, 24.0)
	_voulu_p = int(round(q[0] * _interp(PD, h)))
	_voulu_v = int(round(q[1] * _interp(CD, h)))
	if not _force.is_empty():
		_voulu_p = _force[0]
		_voulu_v = _force[1]


## Bancs, terrasses et abribus autour du joueur : ceux de la ville, ou ceux des régions déjà construites.
func _places_proches() -> Array[Dictionary]:
	if maxf(absf(_joueur.x), absf(_joueur.z)) < 340.0 or Regions.instance == null:
		return jeu.ville.mobilier.places
	return Regions.instance.places()


func _reconcilier() -> void:
	var np := 0
	var nv := 0
	for p in pietons:
		if p.on:
			np += 1
	for c in voitures:
		if c.on:
			nv += 1
	var budget := 6
	if np < _voulu_p:
		for p in pietons:
			if budget <= 0 or np >= _voulu_p:
				break
			if not p.on and _apparition_pieton(p, false):
				np += 1
				budget -= 1
	elif np > _voulu_p:
		for p in pietons:
			if np <= _voulu_p:
				break
			if p.on and (not _visible(p.x, p.z, 0.45) or Vector2(p.x - _joueur.x, p.z - _joueur.z).length() > 40.0):
				_retirer_pieton(p)
				np -= 1
	budget = 3
	if nv < _voulu_v:
		for c in voitures:
			if budget <= 0 or nv >= _voulu_v:
				break
			if not c.on and _apparition_voiture(c, false):
				nv += 1
				budget -= 1
	elif nv > _voulu_v:
		for c in voitures:
			if nv <= _voulu_v:
				break
			if c.on and not c.get("garder", false) and _hors_de_vue(c.x, c.z):
				_retirer_voiture(c)
				nv -= 1


# ═══════════ Obstacles (cercles) ═══════════

func _ajouter_cercle(x: float, z: float, r: float, vx: float, vz: float, genre: int, qui: Variant) -> void:
	var k := _cercles.size()
	_cercles.append([x, z, r, vx, vz, genre, qui])
	var cle := Vector2i(floori(x / 12.0), floori(z / 12.0))
	if not _grille.has(cle):
		_grille[cle] = []
	_grille[cle].append(k)


func _construire_cercles() -> void:
	_cercles.clear()
	_grille.clear()
	if jeu and jeu.mode != "volant" and joueur_fixe == Vector3.INF:
		_ajouter_cercle(_joueur.x, _joueur.z, 0.5, 0.0, 0.0, 2, null)
	# toutes les voitures du jeu (joueur, garées, clients) : trois cercles sur leur rectangle
	if jeu:
		for v in jeu.voitures:
			if not is_instance_valid(v) or Vector2(v.global_position.x - _joueur.x, v.global_position.z - _joueur.z).length() > R_VOITURE + 20.0:
				continue
			var p := v.physique
			var ca := sin(p.ry)
			var cb := cos(p.ry)
			var vx := ca * p.u + cb * p.w
			var vz := cb * p.u - ca * p.w
			var rayon := p.W * 0.5
			var e := maxf(0.0, p.L * 0.5 - rayon)
			for o: float in [-e, 0.0, e]:
				_ajouter_cercle(v.global_position.x + ca * o, v.global_position.z + cb * o, rayon, vx, vz, 3 if v == _joueur_voiture else 0, null)
	for q: Dictionary in supplement + supplement_regions:
		var ca := sin(q.ry)
		var cb := cos(q.ry)
		var e := maxf(0.0, q.L * 0.5 - q.W * 0.5 - 0.1)
		for o: float in [-e, 0.0, e]:
			_ajouter_cercle(q.x + ca * o, q.z + cb * o, q.W * 0.5 + 0.05, ca * q.v, cb * q.v, 0, q)
	for p in pietons:
		if p.on:
			_ajouter_cercle(p.x, p.z, 0.38, sin(p.ry) * p.v, cos(p.ry) * p.v, 1, p)
	for c in voitures:
		if c.on:
			var ca := sin(c.ry)
			var cb := cos(c.ry)
			var e: float = c.L * 0.5 - c.W * 0.5 - 0.1
			for o: float in [-e, 0.0, e]:
				_ajouter_cercle(c.x + ca * o, c.z + cb * o, c.W * 0.5 + 0.05, ca * c.v, cb * c.v, 0, c)


## Cercles proches d'un point (cases voisines).
func _cercles_pres(x: float, z: float, portee: float) -> Array:
	var res := []
	var i0 := floori((x - portee) / 12.0)
	var i1 := floori((x + portee) / 12.0)
	var j0 := floori((z - portee) / 12.0)
	var j1 := floori((z + portee) / 12.0)
	for i in range(i0, i1 + 1):
		for j in range(j0, j1 + 1):
			var cle := Vector2i(i, j)
			if _grille.has(cle):
				res.append_array(_grille[cle])
	return res


## Répartit les voitures par rue et par carrefour (évite de parcourir toutes les voitures pour chacune).
func _repartir_voitures() -> void:
	for l in _par_rue:
		l.clear()
	_occupants.clear()
	var m := CARREFOUR + 1.5
	for c in voitures:
		if not c.on:
			continue
		_par_rue[c.o * 3 + c.ax].append(c)
		for i in 3:
			if absf(c.x - RX[i]) <= m:
				for j in 3:
					if absf(c.z - RZ[j]) <= m:
						var cle := Vector2i(i, j)
						if not _occupants.has(cle):
							_occupants[cle] = []
						_occupants[cle].append(c)


## Cercles des cases que traverse une bande (départ, direction, longueur, demi-largeur) : bien moins de cases qu'un carré.
func _cercles_le_long(x: float, z: float, hx: float, hz: float, longueur: float, demi: float) -> Array:
	var cases := {}
	var t := -1.0
	while t <= longueur + 6.0:
		var px := x + hx * t
		var pz := z + hz * t
		for e: float in [-demi, demi]:
			cases[Vector2i(floori((px - hz * e) / 12.0), floori((pz + hx * e) / 12.0))] = true
		t += 6.0
	var res := []
	for cle: Vector2i in cases:
		if _grille.has(cle):
			res.append_array(_grille[cle])
	return res


## Plus petite vitesse permise par les obstacles devant la voiture (cap hx, hz) : {vs, qui (cercle), f}.
func _obstacle(c: Dictionary, hx: float, hz: float, ignorer_voitures: bool) -> Dictionary:
	var regard: float = 9.0 + c.v * 2.6 + c.L * 0.5
	var B := 4.6
	var vs := 1e9
	var qui: Variant = null
	var decale := 0.0
	for k: int in _cercles_le_long(c.x, c.z, hx, hz, regard + 3.0, 3.5):
		var q: Array = _cercles[k]
		if is_same(q[6], c):
			continue
		var rx: float = q[0] - c.x
		var rz: float = q[1] - c.z
		var f := rx * hx + rz * hz
		if f < -0.5 or f > regard + q[2]:
			continue
		var lat := -rx * hz + rz * hx
		var genre: int = q[5]
		if genre == 0 and (ignorer_voitures or (c.depasse and q[3] * hx + q[4] * hz < -1.0)):
			continue
		var demi: float = c.W * 0.5 + q[2] + (0.35 if genre == 1 or genre == 2 else 0.18)
		# une voiture garée à droite qui dépasse un peu sur la voie : on se décale à gauche dans sa voie, sans s'arrêter
		if (genre == 0 or genre == 3) and q[6] == null and lat > 0.0 and c.get("etat", "") == "route" and not c.depasse and Vector2(q[3], q[4]).length() < 0.3:
			var place: float = demi + 0.05 - (lat + c.lo - VOIE)       # ce qu'il faut céder par rapport au milieu de la voie
			if place > 0.0 and place < DECALAGE_MAX:
				decale = maxf(decale, place)
				if lat <= demi and f - c.L * 0.5 - q[2] > 0.0:
					continue
		if absf(lat) > demi:
			continue
		var ecart: float = f - c.L * 0.5 - q[2]
		var mini_ecart := 2.2 if genre == 0 else (2.6 if genre == 3 else 3.2)
		var vo := maxf(0.0, q[3] * hx + q[4] * hz)
		var vsur := sqrt(vo * vo + 2.0 * B * maxf(0.0, ecart - mini_ecart))
		if vsur < vs:
			vs = vsur
			qui = q
	return {"vs": vs, "qui": qui, "decale": decale}


## Vitesse permise devant le joueur à pied : freinage d'urgence, et arrêt avant de le toucher même s'il surgit (il descend de voiture côté
## route). Sans cela elle le poussait devant elle, jusqu'à plusieurs mètres de sa portière.
func _avant_le_joueur(c: Dictionary, h: Vector2, o: Array) -> float:
	var d: float = (float(o[0]) - float(c.x)) * h.x + (float(o[1]) - float(c.z)) * h.y - float(c.L) * 0.5 - float(o[2])
	return sqrt(2.0 * FREINAGE_URGENCE * maxf(0.0, d))


## Voiture du jeu à l'arrêt, sans conducteur de la circulation : laissée là par le joueur ou un client.
static func _laissee_la(q: Array) -> bool:
	return q[5] == 0 and q[6] == null and Vector2(q[3], q[4]).length() < 0.3


## Obstacle devant une voiture de `supplement` (police) : {vs: vitesse permise, garee: voiture du jeu à l'arrêt, sans
## conducteur de la circulation (laissée là par le joueur, client…)}.
func obstacle_devant(q: Dictionary) -> Dictionary:
	var ob := _obstacle(q, sin(q.ry), cos(q.ry), false)
	var c: Variant = ob.qui
	return {"vs": ob.vs, "garee": c != null and c[6] == null and c[5] != 2 and Vector2(c[3], c[4]).length() < 0.3}


## Premier obstacle dans le couloir devant une voiture de `supplement` : {d (m, pare-chocs à pare-chocs), v (vitesse dans
## notre sens), genre (0 voiture, 1 piéton, 2 joueur à pied, 3 voiture du joueur)} ou {}.
func obstacle_couloir(q: Dictionary, portee: float, demi: float, sans_joueur: bool) -> Dictionary:
	var h := Vector2(sin(q.ry), cos(q.ry))
	var best := {}
	for k: int in _cercles_le_long(q.x, q.z, h.x, h.y, portee, demi + 1.0):
		var o: Array = _cercles[k]
		if is_same(o[6], q) or (sans_joueur and o[5] >= 2):
			continue
		var rel := Vector2(o[0] - q.x, o[1] - q.z)
		var f := rel.dot(h)
		if f < 0.0 or f > portee + o[2] or absf(rel.cross(h)) > demi + o[2]:
			continue
		var d: float = f - q.L * 0.5 - o[2]
		if best.is_empty() or d < best.d:
			best = {"d": d, "v": maxf(0.0, Vector2(o[3], o[4]).dot(h)), "genre": o[5]}
	return best


## Aucun obstacle dans une bande (départ, direction unitaire, longueur, demi-largeur), sauf ceux de `sauf`.
func bande_libre(p: Vector2, t: Vector2, longueur: float, demi: float, sauf: Dictionary) -> bool:
	for k: int in _cercles_le_long(p.x, p.y, t.x, t.y, longueur, demi + 1.0):
		var q: Array = _cercles[k]
		var rel := Vector2(q[0], q[1]) - p
		if not is_same(q[6], sauf) and rel.dot(t) > -q[2] and rel.dot(t) < longueur + q[2] and absf(rel.dot(t.orthogonal())) < demi + q[2]:
			return false
	return true


func materiau_voitures() -> ShaderMaterial:
	return _materiau_voitures


# ═══════════ Voitures ═══════════

func _choisir_flotte() -> Array[Dictionary]:
	var tous: Array[Dictionary] = []
	for f: Dictionary in Catalogues.voitures():
		var poids: float = {"pop": 4.0, "gen": 3.0, "prem": 1.5}.get(f.get("cat", ""), 0.5)
		tous.append({"fiche": f, "poids": poids})
	var choisis: Array[Dictionary] = []
	while choisis.size() < FLOTTE and not tous.is_empty():
		var total := 0.0
		for m in tous:
			total += m.poids
		var r := _rng.randf() * total
		var k := 0
		while k < tous.size() - 1:
			r -= tous[k].poids
			if r <= 0.0:
				break
			k += 1
		var m: Dictionary = tous.pop_at(k)
		var g := CarrosseriesVille.gabarit(m.fiche)
		g.poids = m.poids
		choisis.append(g)
	return choisis


func _tirer_modele() -> Dictionary:
	var t := 0.0
	for m in _flotte:
		t += m.poids
	var r := _rng.randf() * t
	for m in _flotte:
		r -= m.poids
		if r <= 0.0:
			return m
	return _flotte[0]


func _preparer_voiture(c: Dictionary) -> void:
	var m := _tirer_modele()
	c.modele = m
	c.L = m.L
	c.W = m.W
	c.rr = m.rayon_roue
	c.vmax = _rng.randf_range(9.0, 11.5) if m.body == "van" else _rng.randf_range(10.0, 13.5)
	var palette: Array = COULEURS_UTILITAIRES if m.body == "van" else COULEURS_VOITURES
	c.couleur = Color(palette[_rng.randi() % palette.size()]).srgb_to_linear()
	c.v = 0.0
	c.etat = "route"
	c.lo = VOIE
	c.lot = VOIE
	c.plan = ""
	c.plan_k = -1
	c.plan_c = 0.0
	c.bloque = 0.0
	c.fantome = 0.0
	c.attente = 0.0
	c.klaxon_t = 0.0
	c.depasse = false
	c.cede = 0.0
	c.frein = false
	c.pourquoi = ""
	c.roule = 0.0
	c.immobile = 0.0


func _direction(c: Dictionary) -> Vector2:
	if c.o == 0:
		return Vector2(1, 0) if c.dir > 0 else Vector2(-1, 0)
	return Vector2(0, 1) if c.dir > 0 else Vector2(0, -1)


func _sur_route(c: Dictionary) -> void:
	if c.o == 0:
		c.x = c.s
		c.z = RZ[c.ax] + c.dir * c.lo
		c.ry = PI * 0.5 if c.dir > 0 else -PI * 0.5
	else:
		c.z = c.s
		c.x = RX[c.ax] - c.dir * c.lo
		c.ry = 0.0 if c.dir > 0 else PI


## Prochain carrefour devant : {k, c (coordonnée), dd (distance)} ou {}.
func _prochain_carrefour(c: Dictionary) -> Dictionary:
	var co: Array[float] = RX if c.o == 0 else RZ
	var best := {}
	for k in 3:
		var dd: float = c.dir * (co[k] - c.s)
		if dd > 0.0 and (best.is_empty() or dd < best.dd):
			best = {"k": k, "c": co[k], "dd": dd}
	return best


func _apparition_voiture(c: Dictionary, libre: bool) -> bool:
	for n in 40:
		var o := _rng.randi() % 2
		var ax := _rng.randi() % 3
		var dir := 1 if _rng.randf() < 0.5 else -1
		var s := _rng.randf_range(-272.0, 272.0)
		var co: Array[float] = RX if o == 0 else RZ
		var pres := false
		for k in co:
			if absf(s - k) < CARREFOUR + 8.0:
				pres = true
		if pres:
			continue
		var x: float = s if o == 0 else RX[ax] - dir * VOIE
		var z: float = RZ[ax] + dir * VOIE if o == 0 else s
		var d := Vector2(x - _joueur.x, z - _joueur.z).length()
		if d < (14.0 if libre else 45.0) or d > R_VOITURE - 12.0:
			continue
		if not libre and not _hors_de_vue(x, z):
			continue
		# bout de rue sans suite : on n'y roule que vers la ville
		if ax != 1 and dir * s > 150.0:
			continue
		var ok := true
		for q in voitures:
			if q.on and not is_same(q, c) and absf(q.x - x) < 14.0 and absf(q.z - z) < 14.0:
				ok = false
				break
		if ok and jeu:
			for v in jeu.voitures:
				if is_instance_valid(v) and absf(v.global_position.x - x) < 10.0 and absf(v.global_position.z - z) < 10.0:
					ok = false
					break
		if not ok:
			continue
		if supplement.any(func(q: Dictionary) -> bool: return absf(q.x - x) < 14.0 and absf(q.z - z) < 14.0):
			continue
		_preparer_voiture(c)
		c.o = o
		c.ax = ax
		c.dir = dir
		c.s = s
		_sur_route(c)
		c.v = c.vmax * _rng.randf_range(0.5, 0.9)
		_allumer(c)
		return true
	return false


## Pose une voiture sur une rue (o 0 = est-ouest, ax = indice de la rue, dir = ±1, s = position le long de la rue).
func poser_voiture(o: int, ax: int, dir: int, s: float, v: float = 0.0) -> Dictionary:
	for c in voitures:
		if not c.on:
			_preparer_voiture(c)
			c.o = o
			c.ax = ax
			c.dir = dir
			c.s = s
			_sur_route(c)
			c.v = v
			c.garder = true
			_allumer(c)
			return c
	return {}


func _allumer(c: Dictionary) -> void:
	c.on = true
	var corps := _corps[c.i]
	corps.collision_layer = Outils3D.COUCHE_VOITURES
	((corps.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(c.W, 1.2, c.L)
	(corps.get_child(0) as CollisionShape3D).position = Vector3(0, 0.75, 0)
	corps.global_transform = Transform3D(Basis(Vector3.UP, c.ry), Vector3(c.x, 0, c.z))


func _retirer_voiture(c: Dictionary) -> void:
	c.on = false
	c.garder = false
	if c.i < _corps.size():
		_corps[c.i].collision_layer = 0
		_corps[c.i].global_position = Vector3(0, -100, 0)


## Tourner à gauche : céder le passage aux voitures d'en face qui arrivent (ou sont déjà dans le carrefour). Une voiture
## arrêtée à sa ligne d'arrêt ne gêne pas ; deux voitures face à face qui tournent toutes deux à gauche passent l'une
## après l'autre (la plus petite d'indice d'abord) : pas d'interblocage.
func _conflit_gauche(c: Dictionary, nx: Dictionary) -> bool:
	var sens := _direction(c)
	var centre := Vector2(RX[nx.k], RZ[c.ax]) if c.o == 0 else Vector2(RX[c.ax], RZ[nx.k])
	for q: Dictionary in supplement:
		var rel := Vector2(q.x, q.z) - centre
		if Vector2(sin(q.ry), cos(q.ry)).dot(sens) < -0.5 and absf(rel.dot(sens.orthogonal())) < 7.0:
			var d := rel.dot(sens)
			if d > -CARREFOUR and (d < ARRET - 0.5 or (q.v > 1.5 and (d - CARREFOUR) / q.v < 5.0)):
				return true
	for o in _par_rue[c.o * 3 + c.ax]:
		if not o.on or is_same(o, c) or o.o != c.o or o.ax != c.ax or o.dir != -c.dir:
			continue
		if o.etat == "virage":
			# déjà en train de tourner dans ce carrefour (en face) : on attend qu'elle en sorte
			if o.get("vc", Vector2.INF) == Vector2(RX[nx.k], RZ[c.ax]) if c.o == 0 else o.get("vc", Vector2.INF) == Vector2(RX[c.ax], RZ[nx.k]):
				return true
			continue
		if o.etat != "route":
			continue
		var dd: float = o.dir * (nx.c - o.s)
		if dd <= -CARREFOUR or dd > 60.0:
			continue
		if o.plan == "g" and o.plan_k == nx.k and o.i > c.i:
			continue
		var engagee: bool = dd < ARRET - 0.5                   # passé sa ligne d'arrêt
		# elle arrive si elle roule et ne s'arrêtera pas à sa ligne (feu vert, ou trop près pour s'arrêter à l'orange)
		var s_arrete: bool = feux.etat(o.o) != FeuxVille.VERT and o.v * o.v / (2.0 * 5.0) < dd - ARRET - o.L * 0.5 + 0.4
		var arrive: bool = o.v > 1.5 and not s_arrete and (dd - CARREFOUR) / o.v < 5.0
		if engagee or arrive:
			return true
	return false


## La place à la sortie du carrefour (selon le plan : tout droit, à droite, à gauche) est-elle libre ?
func _sortie_libre(c: Dictionary, nx: Dictionary) -> bool:
	var d := _direction(c)
	var droite := Vector2(-d.y, d.x)
	var C := Vector2(RX[nx.k], RZ[c.ax]) if c.o == 0 else Vector2(RX[c.ax], RZ[nx.k])
	var d2: Vector2 = d if c.plan == "t" else (droite if c.plan == "d" else -droite)
	var lat := Vector2(-d2.y, d2.x)          # droite du cap de sortie : la voie est à +VOIE de ce côté
	# zone de sortie (une longueur de voiture et 2 m de marge après le carrefour) : vide, même si la voiture qui s'y trouve
	# roule encore (elle peut s'arrêter juste après le carrefour, derrière une file)
	var p: Vector2 = C + d2 * (CARREFOUR + c.L * 0.5 + 2.0) + lat * VOIE
	var rayon: float = c.L * 0.5 + 2.0
	for k: int in _cercles_pres(p.x, p.y, rayon + 2.0):
		var q: Array = _cercles[k]
		if is_same(q[6], c) or (q[5] != 0 and q[5] != 3):
			continue
		var qv := Vector2(q[3], q[4])
		# une voiture qui s'éloigne vite dans le sens de la sortie libère la place
		if qv.dot(d2) > 6.0:
			continue
		if Vector2(q[0] - p.x, q[1] - p.y).length() < rayon + q[2]:
			return false
	return true


## Le carrefour est-il occupé par une voiture qui le traverse en tournant, ou par une voiture de la rue croisée
## (encore dedans quand le feu change) ? Les voitures de la même rue en face vont tout droit : pas de croisement.
func _carrefour_occupe(c: Dictionary, nx: Dictionary) -> bool:
	var C := Vector2(RX[nx.k], RZ[c.ax]) if c.o == 0 else Vector2(RX[c.ax], RZ[nx.k])
	var cle := Vector2i(nx.k, c.ax) if c.o == 0 else Vector2i(c.ax, nx.k)
	var sens := _direction(c)
	for q: Dictionary in supplement:                # police dans le carrefour, sauf si elle va dans le même axe que nous
		if maxf(absf(q.x - C.x), absf(q.z - C.y)) < CARREFOUR + 1.5 and absf(Vector2(sin(q.ry), cos(q.ry)).dot(sens)) < 0.9:
			return true
	for o in _occupants.get(cle, []):
		if is_same(o, c):
			continue
		if o.etat == "virage" and o.get("vc", Vector2.INF) == C:
			# même voie que nous (on le suit) : géré par l'obstacle devant
			if o.o == c.o and o.dir == c.dir:
				continue
			return true
		if o.etat == "route" and o.o != c.o:
			return true
	return false


## La manœuvre (t, d, g) au carrefour nx garde-t-elle la voiture en ville, ou sur une rue qui se prolonge par une nationale ?
func _mene_quelque_part(c: Dictionary, nx: Dictionary, plan: String) -> bool:
	var d := _direction(c)
	var droite := Vector2(-d.y, d.x)
	var d2 := d if plan == "t" else (droite if plan == "d" else -droite)
	var rue: int = c.ax if plan == "t" else nx.k         # rue suivie après le carrefour
	var long: int = nx.k if plan == "t" else c.ax        # rang du carrefour le long de cette rue
	return rue == 1 or not (long == 2 if d2.x + d2.y > 0.0 else long == 0)


## Une voiture arrive des régions par une porte : o, dir comme poser_voiture ; `d` = {modele, couleur, v, lo (écart à
## l'axe), roule}. Faux s'il n'y a pas de place.
func accueillir(o: int, dir: int, d: Dictionary) -> bool:
	if not _mm_caisses.has(d.modele.id):
		return false
	var c := {}
	for q in voitures:
		if not q.on:
			c = q
			break
	if c.is_empty():
		for q in voitures:
			if not q.get("garder", false) and _hors_de_vue(q.x, q.z):
				_retirer_voiture(q)
				c = q
				break
	if c.is_empty():
		return false
	_preparer_voiture(c)
	c.modele = d.modele
	c.L = d.modele.L
	c.W = d.modele.W
	c.rr = d.modele.rayon_roue
	c.couleur = d.couleur
	c.o = o
	c.ax = 1
	c.dir = dir
	c.s = -dir * PORTE
	c.lo = d.lo
	c.roule = d.roule
	_sur_route(c)
	c.v = d.v
	_allumer(c)
	return true


func _gauche_libre(c: Dictionary) -> bool:
	for o in _par_rue[c.o * 3 + c.ax]:
		if o.on and not is_same(o, c) and o.o == c.o and o.ax == c.ax and o.dir == -c.dir:
			var d: float = c.dir * (o.s - c.s)
			if d > -8.0 and d < 45.0:
				return false
	# une patrouille, un client ou le joueur au volant arrive en face : engagée trop tôt, elle finissait nez à nez avec la patrouille
	var h := _direction(c)
	for k: int in _cercles_le_long(c.x, c.z, h.x, h.y, 60.0, 8.0):
		var q: Array = _cercles[k]
		if q[5] in [1, 2] or q[6] is Dictionary and q[6].has("lot") or Vector2(q[3], q[4]).dot(h) > -0.5:
			continue
		var rel := Vector2(q[0] - c.x, q[1] - c.z)
		if rel.dot(h) > -8.0 and rel.dot(h) < 60.0 and absf(rel.cross(h)) < 9.0:
			return false
	return true


## Une voiture arrêtée prend-elle la voie d'en face, là où il faudrait rouler pour contourner `obstacle` et se rabattre ?
func _garee_a_gauche(c: Dictionary, h: Vector2, obstacle: Array) -> bool:
	var fin: float = (obstacle[0] - c.x) * h.x + (obstacle[1] - c.z) * h.y + 14.0
	var voie: float = -(c.lo + VOIE - 0.2)            # d'elle à l'axe de cette voie, vers la droite
	for k: int in _cercles_le_long(c.x, c.z, h.x, h.y, fin, 8.0):
		var q: Array = _cercles[k]
		if not (q[5] == 0 and q[6] == null or q[5] == 3) or Vector2(q[3], q[4]).length() > 0.3:
			continue
		var rel := Vector2(q[0] - c.x, q[1] - c.z)
		var f := rel.dot(h)
		if f > -2.0 and f < fin and absf(-rel.x * h.y + rel.y * h.x - voie) < c.W * 0.5 + q[2] + 0.18:
			return true
	return false


func _bezier(c: Dictionary, t: float) -> Vector2:
	var u := 1.0 - t
	var b: Array = c.bz
	return u * u * b[0] + 2.0 * u * t * b[1] + t * t * b[2]


func _commencer_virage(c: Dictionary, nx: Dictionary) -> void:
	var d := _direction(c)
	var droite := Vector2(-d.y, d.x)
	var C := Vector2(RX[nx.k], RZ[c.ax]) if c.o == 0 else Vector2(RX[c.ax], RZ[nx.k])
	var d2: Vector2
	var P0: Vector2
	var P1: Vector2
	var P2: Vector2
	# repère : x vers l'est, z vers le sud ; on roule à droite. « droite » du cap (dx, dz) = (−dz, dx)
	if c.plan == "d":
		d2 = droite
		P0 = C - CARREFOUR * d + VOIE * d2
		P1 = C - VOIE * d + VOIE * d2
		P2 = C + CARREFOUR * d2 - VOIE * d
	else:
		d2 = -droite
		P0 = C - CARREFOUR * d - VOIE * d2
		P1 = C + VOIE * d - VOIE * d2
		P2 = C + CARREFOUR * d2 + VOIE * d
	c.bz = [P0, P1, P2]
	c.vc = C
	var longueur := 0.0
	var pr := P0
	for i in range(1, 11):
		var q := _bezier(c, i / 10.0)
		longueur += q.distance_to(pr)
		pr = q
	c.tl = longueur
	c.tt = 0.0
	c.etat = "virage"
	c.no = 1 - c.o
	c.nax = nx.k
	c.ndir = (1 if d2.x > 0 else -1) if c.no == 0 else (1 if d2.y > 0 else -1)
	c.ns = C.x + CARREFOUR * c.ndir if c.no == 0 else C.y + CARREFOUR * c.ndir


func _maj_voiture(c: Dictionary, dt: float) -> void:
	var dist := Vector2(c.x - _joueur.x, c.z - _joueur.z).length()
	if not c.get("garder", false) and dist > R_VOITURE and _hors_de_vue(c.x, c.z):
		_retirer_voiture(c)
		return
	if not c.get("garder", false) and c.etat == "route" and c.dir * c.s > (PORTE if c.ax == 1 else FIN + 3.0):
		if c.ax != 1 or not vers_regions.is_valid():
			_retirer_voiture(c)
			return
		if vers_regions.call(c):
			_retirer_voiture(c)
			return
		c.v = 0.0   # plus de place dehors : elle attend à la porte
		return
	if c.get("garder", false) and c.etat == "route" and absf(c.s) > FIN + 3.0:
		# voiture posée par un test : demi-tour au bout de la rue
		c.dir = -c.dir
		c.s = signf(c.s) * FIN
	if c.attente > 0.0:
		c.attente -= dt
		c.v = maxf(0.0, c.v - 9.0 * dt)
	var lim: float = c.vmax
	var pourquoi := ""
	c.dans_carrefour = c.etat == "virage"
	var h := _direction(c) if c.etat == "route" else Vector2(sin(c.ry), cos(c.ry))
	var ob := _obstacle(c, h.x, h.y, c.fantome > 0.0)
	if ob.vs < lim:
		lim = ob.vs
		var q: Array = ob.qui
		pourquoi = ["voiture", "pieton", "joueur", "joueur-voiture"][q[5]]
		if _laissee_la(q):               # la voiture du joueur descendu, ou d'un client, vide dans la voie : on la contourne aussi
			pourquoi = "garee"
	var nx := {}
	if c.etat == "route":
		nx = _prochain_carrefour(c)
		if not nx.is_empty():
			if c.plan_k != nx.k or c.plan_c != nx.c:
				c.plan_k = nx.k
				c.plan_c = nx.c
				var r := _rng.randf()
				c.plan = "t" if r < 0.58 else ("d" if r < 0.8 else "g")
				c.cede = 0.0
				# pas vers un bout de rue sans suite : seules les rues centrales mènent aux nationales
				if not _mene_quelque_part(c, nx, c.plan):
					var possibles: Array[String] = []
					for p: String in ["t", "d", "g"]:
						if _mene_quelque_part(c, nx, p):
							possibles.append(p)
					c.plan = possibles[_rng.randi() % possibles.size()]
			var ligne: float = nx.dd - ARRET - c.L * 0.5
			var st := feux.etat(c.o)
			c.dans_carrefour = st == FeuxVille.VERT and nx.dd < CARREFOUR + c.L * 0.5 + 5.0
			# ne pas s'engager dans le carrefour si la sortie est bouchée (sinon interblocage)
			# ni s'il est encore occupé par une voiture qui le traverse en tournant ou par la rue croisée ; une fois la
			# ligne d'arrêt franchie, on attend au bord du carrefour (avant d'y entrer)
			var d_bord: float = nx.dd - CARREFOUR - c.L * 0.5
			if d_bord > -0.5 and nx.dd < 40.0 and (not _sortie_libre(c, nx) or _carrefour_occupe(c, nx)):
				var arret := ligne if ligne > -1.2 else d_bord
				var vs := sqrt(2.0 * 4.0 * maxf(0.0, arret - 0.3))
				if vs < lim:
					lim = vs
					pourquoi = "sortie"
			if st != FeuxVille.VERT and ligne > -1.2:
				if st == FeuxVille.ROUGE or c.v * c.v / (2.0 * 5.0) < ligne + 0.4:
					var vs := sqrt(2.0 * 4.0 * maxf(0.0, ligne - 0.3))
					if vs < lim:
						lim = vs
						pourquoi = "feu"
			if c.plan != "t":
				var vt := 5.2 if c.plan == "d" else 6.0
				var d_ent: float = nx.dd - CARREFOUR
				if d_ent < 45.0:
					var vs := sqrt(vt * vt + 2.0 * 2.4 * maxf(0.0, d_ent - c.L * 0.5))
					if vs < lim:
						lim = vs
				if c.plan == "g" and d_ent > -1.0 and _conflit_gauche(c, nx):
					c.cede += dt
					var vs := sqrt(2.0 * 4.0 * maxf(0.0, d_ent - c.L * 0.5 - 0.6))
					if vs < lim:
						lim = vs
						pourquoi = "priorite"
			if pourquoi in ["joueur-voiture", "garee"] and c.v < 0.5 and c.bloque > 6.0 and not c.depasse and nx.dd > 40.0 and _gauche_libre(c) and not _garee_a_gauche(c, h, ob.qui):
				c.depasse = true
				c.a_passer = Vector2(ob.qui[0], ob.qui[1])
		if c.depasse:
			c.lot = -VOIE + 0.2
			var fini := true
			if c.has("a_passer"):
				var f: float = (c.a_passer.x - c.x) * h.x + (c.a_passer.y - c.z) * h.y
				# arrêtée en face, l'obstacle à peine dépassé : elle se rabat tout de suite, sans attendre d'avoir pris du champ
				fini = f < (-6.0 if c.v > 0.3 else -(c.L * 0.5 + 2.6)) or (not nx.is_empty() and nx.dd < 26.0) or (_joueur_voiture != null and absf(_joueur_voiture.physique.u) > 3.0)
			if fini:
				c.depasse = false
				c.lot = VOIE
		elif c.lot > 0.0:
			if ob.decale > 0.0:
				c.lot = VOIE - ob.decale
				c.decale_reste = c.L * 0.5 + 3.5        # m : l'arrière doit être passé avant de reprendre le milieu de la voie
			elif c.get("decale_reste", 0.0) > 0.0:
				c.decale_reste -= c.v * dt
			else:
				c.lot = VOIE
		c.lo += clampf(c.lot - c.lo, -2.4 * dt, 2.4 * dt)
	else:
		lim = minf(lim, 5.2 if c.plan == "d" else 6.0)
	if c.attente > 0.0:
		lim = 0.0
	var v_avant: float = c.v
	if c.v < lim:
		c.v = minf(lim, c.v + 2.6 * dt)
	else:
		c.v = maxf(lim, c.v - 8.5 * dt)
	if pourquoi == "joueur":
		c.v = minf(c.v, _avant_le_joueur(c, h, ob.qui))
	if c.v < 0.05 and lim < 0.05:       # si elle peut repartir, pas d'arrondi à zéro : à 60 pas par seconde, le premier pas vaut 0,043 et elle ne redémarrait jamais
		c.v = 0.0
	c.frein = (v_avant - c.v) / maxf(dt, 0.001) > 0.7 or (c.v < 0.3 and lim < 0.5)
	# blocage (recette : aucune voiture bloquée plus de 30 s) : immobilité continue comptée seulement quand la voiture
	# n'attend pas son feu (feu vert, ou dans un virage) ; une file au feu rouge n'est pas bloquée
	if c.v < 0.3:
		if c.etat == "virage" or feux.etat(c.o) == FeuxVille.VERT:
			c.immobile = c.get("immobile", 0.0) + dt
		bloquees_max = maxf(bloquees_max, c.immobile)
	else:
		c.immobile = 0.0
	# blocage prolongé : klaxon si c'est le joueur ou un piéton ; laisser passer les voitures bloquées entre elles
	if c.v < 0.3 and lim < 0.5 and pourquoi != "feu" and pourquoi != "" and pourquoi != "priorite" and pourquoi != "sortie":
		c.bloque += dt
		if c.bloque > 3.0 and pourquoi in ["joueur-voiture", "garee", "joueur", "pieton"]:
			c.klaxon_t -= dt
			if c.klaxon_t <= 0.0:
				c.klaxon_t = 5.0
				_klaxonner(c.x, c.z, false)
	elif c.v > 1.5 or pourquoi == "feu" or pourquoi == "sortie":
		c.bloque = maxf(0.0, c.bloque - dt * 2.0)
	if c.fantome > 0.0:
		c.fantome -= dt
	c.pourquoi = pourquoi
	if c.bloque > 25.0 and pourquoi == "pieton" and ob.qui and ob.qui[6] is Dictionary:
		_retirer_pieton(ob.qui[6])
	# voiture du joueur laissée dans la rue, impossible à contourner : qui attend derrière finit par s'en aller, dès qu'on ne la regarde plus
	# (`immobile` ne compte pas les feux rouges, qui feraient retomber `bloque` près d'un carrefour)
	if (c.immobile > 20.0 if pourquoi in ["joueur-voiture", "garee"] else c.bloque > 70.0) and _hors_de_vue(c.x, c.z) and pourquoi != "joueur" and not c.get("garder", false):
		_retirer_voiture(c)
		return
	# avance
	if c.etat == "route":
		c.s += c.dir * c.v * dt
		_sur_route(c)
		var nx2 := _prochain_carrefour(c)
		if c.plan != "t" and not nx2.is_empty() and nx2.k == c.plan_k and nx2.dd <= CARREFOUR and absf(c.lo - VOIE) < 0.35:
			_commencer_virage(c, nx2)
	else:
		c.tt += c.v * dt / c.tl
		var t := minf(1.0, c.tt)
		var q := _bezier(c, t)
		var b: Array = c.bz
		var u := 1.0 - t
		var tg: Vector2 = 2.0 * u * (b[1] - b[0]) + 2.0 * t * (b[2] - b[1])
		c.x = q.x
		c.z = q.y
		c.ry = atan2(tg.x, tg.y)
		if c.tt >= 1.0:
			c.etat = "route"
			c.o = c.no
			c.ax = c.nax
			c.dir = c.ndir
			c.s = c.ns
			c.lo = VOIE
			c.lot = VOIE
			c.plan = ""
			c.plan_k = -1
			_sur_route(c)
	c.roule += c.v * dt / c.rr
	if c.v > 0.0 or c.get("corps_a_jour", false) == false:
		_corps[c.i].global_transform = Transform3D(Basis(Vector3.UP, c.ry), Vector3(c.x, 0, c.z))
		c.corps_a_jour = c.v <= 0.0


## Choc de la voiture du joueur contre une voiture de la ville (appelé par CorpsVoitureVille) : impulsion entre les
## deux masses (PhysiqueVoiture.choc_deux_voitures), la voiture de la ville s'arrête 2,5 s et klaxonne.
func choc_joueur(i: int, p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre_joueur: Vector3) -> float:
	var c: Dictionary = voitures[i]
	if not c.on:
		return 0.0
	var autre := PhysiqueVoiture.new()
	autre.m = float(c.modele.masse)
	autre.Iz = autre.m * (c.L * c.L + c.W * c.W) / 12.0 * 1.15
	autre.ry = c.ry
	autre.u = c.v
	autre.w = 0.0
	autre.r = 0.0
	var ra := Vector2(contact.x - centre_joueur.x, contact.z - centre_joueur.z)
	var rb := Vector2(contact.x - c.x, contact.z - c.z)
	# qui a foncé sur l'autre ? (même règle que pour une voiture de police) : si l'essentiel du choc vient d'elle, le joueur n'est pas fautif
	var vers_joueur := maxf(0.0, Vector2(sin(autre.ry), cos(autre.ry)).dot(Vector2(n.x, n.z)) * autre.u)
	var allure := p.u        # vitesse du joueur juste avant le choc (la police en a besoin)
	var vitesse := PhysiqueVoiture.choc_deux_voitures(p, autre, n.x, n.z, ra, rb)
	# la voiture de la ville est repoussée un peu (≈ variation de vitesse × 0,12 s, au plus 1 m) et s'arrête
	var dvx := clampf((sin(autre.ry) * autre.u + cos(autre.ry) * autre.w - sin(c.ry) * c.v) * 0.12, -1.0, 1.0)
	var dvz := clampf((cos(autre.ry) * autre.u - sin(autre.ry) * autre.w - cos(c.ry) * c.v) * 0.12, -1.0, 1.0)
	if c.etat == "route":
		if c.o == 0:
			c.s += dvx
		else:
			c.s += dvz
	c.attente = maxf(c.attente, 2.5)
	c.v = 0.0
	if not jeu.est_conduite(p):              # la voiture d'un client : le joueur n'y est pour rien
		return vitesse
	var faute := vers_joueur < vitesse * 0.5
	if vitesse > 1.2 and temps - _dernier_choc > 8.0:
		_dernier_choc = temps
		_klaxonner(c.x, c.z, true)
		Interface.notifier("Vous avez heurté une voiture : le conducteur klaxonne." if faute else "Une voiture vous a heurté.", "attention")
	elif temps - _dernier_choc > 2.5:
		_klaxonner(c.x, c.z, false)
	Partie.emettre("circulation:choc", {"vitesse": vitesse, "modele": c.modele.id, "allure": allure, "faute": faute})
	return vitesse


func _klaxonner(x: float, z: float, fort: bool) -> void:
	if Vector2(x - _joueur.x, z - _joueur.z).length() > 80.0:
		return
	if _klaxon.jouer(Vector3(x, 1.0, z), fort):
		klaxons += 1


## Deux voitures de la ville qui se chevauchent (hors mode « fantôme » de déblocage) : un accident.
func _controler_accidents() -> void:
	for i in voitures.size():
		var a: Dictionary = voitures[i]
		if not a.on:
			continue
		for j in range(i + 1, voitures.size()):
			var b: Dictionary = voitures[j]
			if not b.on or absf(a.x - b.x) > 6.0 or absf(a.z - b.z) > 6.0:
				continue
			if a.fantome > 0.0 or b.fantome > 0.0:
				continue
			if _chevauchent(a, b):
				accidents += 1
				if accidents <= 6 and OS.get_environment("DIAG_CIRC") != "":
					print("ACCIDENT t=%.1f a[%s o%d ax%d dir%d s%.1f plan%s v%.1f lo%.2f] b[%s o%d ax%d dir%d s%.1f plan%s v%.1f lo%.2f]" % [temps,
						a.etat, a.o, a.ax, a.dir, a.get("s", 0.0), a.plan, a.v, a.lo, b.etat, b.o, b.ax, b.dir, b.get("s", 0.0), b.plan, b.v, b.lo])


static func _chevauchent(a: Dictionary, b: Dictionary) -> bool:
	# rectangles orientés (séparation des axes), un peu réduits
	var axes := [Vector2(sin(a.ry), cos(a.ry)), Vector2(cos(a.ry), -sin(a.ry)), Vector2(sin(b.ry), cos(b.ry)), Vector2(cos(b.ry), -sin(b.ry))]
	var d := Vector2(b.x - a.x, b.z - a.z)
	for ax: Vector2 in axes:
		var ra: float = absf(ax.dot(Vector2(sin(a.ry), cos(a.ry)))) * (a.L * 0.5 - 0.15) + absf(ax.dot(Vector2(cos(a.ry), -sin(a.ry)))) * (a.W * 0.5 - 0.1)
		var rb: float = absf(ax.dot(Vector2(sin(b.ry), cos(b.ry)))) * (b.L * 0.5 - 0.15) + absf(ax.dot(Vector2(cos(b.ry), -sin(b.ry)))) * (b.W * 0.5 - 0.1)
		if absf(d.dot(ax)) > ra + rb:
			return false
	return true


# ═══════════ Piétons ═══════════

## Graphe des trottoirs (axe à 8,5 m des rues) et des passages piétons (dans le prolongement des trottoirs).
func _graphe_pietons() -> void:
	var index := {}
	var noeud := func(x: float, z: float) -> int:
		var cle := Vector2i(roundi(x * 10.0), roundi(z * 10.0))
		if not index.has(cle):
			index[cle] = noeuds.size()
			noeuds.append({"x": x, "z": z, "adj": []})
		return index[cle]
	for o in 2:
		var axes: Array[float] = RZ if o == 0 else RX
		var croises: Array[float] = RX if o == 0 else RZ
		for ax in axes:
			for sd: float in [-1.0, 1.0]:
				var arrets: Array[float] = [-FIN]
				for k in croises:
					arrets.append(k - TROTTOIR)
					arrets.append(k + TROTTOIR)
				arrets.append(FIN)
				for i in arrets.size() - 1:
					var t0 := arrets[i]
					var t1 := arrets[i + 1]
					var p0 := Vector2(t0, ax + sd * TROTTOIR) if o == 0 else Vector2(ax + sd * TROTTOIR, t0)
					var p1 := Vector2(t1, ax + sd * TROTTOIR) if o == 0 else Vector2(ax + sd * TROTTOIR, t1)
					var a: int = noeud.call(p0.x, p0.y)
					var b: int = noeud.call(p1.x, p1.y)
					var traverse := i % 2 == 1          # entre k − 8,5 et k + 8,5 : on traverse la rue croisée
					var u := (p1 - p0).normalized()
					var e := {"a": a, "b": b, "ux": u.x, "uz": u.y, "len": p0.distance_to(p1), "genre": "c" if traverse else "w",
						"o": 1 - o, "bx": 0.0 if o == 0 else sd, "bz": sd if o == 0 else 0.0}
					noeuds[a].adj.append(aretes.size())
					noeuds[b].adj.append(aretes.size())
					aretes.append(e)


func _debut_arete(p: Dictionary, n: int, ei: int) -> void:
	var e: Dictionary = aretes[ei]
	var avant: bool = e.a == n
	var A: Dictionary = noeuds[e.a if avant else e.b]
	p.e = ei
	p.de = e.a if avant else e.b
	p.vers = e.b if avant else e.a
	p.ax = A.x
	p.az = A.z
	p.ux = e.ux if avant else -e.ux
	p.uz = e.uz if avant else -e.uz
	p.len = e.len
	p.t = 0.0
	p.lat = _rng.randf_range(-1.1, 1.1)
	p.etat = "marche"
	p.suite = -1
	p.vitrine = _rng.randf_range(4.0, 16.0)


func _choisir_arete(p: Dictionary, n: int) -> int:
	var opts: Array = noeuds[n].adj.filter(func(k: int) -> bool: return k != p.get("e", -1))
	if opts.is_empty():
		return p.e
	var poids := []
	var tot := 0.0
	for k: int in opts:
		var e: Dictionary = aretes[k]
		var avant: bool = e.a == n
		var ux: float = e.ux if avant else -e.ux
		var uz: float = e.uz if avant else -e.uz
		var s := 1.0 + (0.7 if e.genre == "c" else 0.0) + (1.6 if p.has("ux") and ux * p.ux + uz * p.uz > 0.8 else 0.0)
		poids.append(s)
		tot += s
	var r := _rng.randf() * tot
	for i in opts.size():
		r -= poids[i]
		if r <= 0.0:
			return opts[i]
	return opts[0]


func _habiller(p: Dictionary, tampon: PackedFloat32Array = _tampon_p) -> void:
	p.k = _rng.randf_range(0.93, 1.07)
	p.peau = _rng.randi() % PEAUX.size()
	p.cheveux = _rng.randi() % 8
	p.coiffure = 1 if _rng.randf() < 0.42 else (2 if _rng.randf() < 0.12 else 0)
	p.casquette = _rng.randi() % CASQUETTES.size()
	p.haut = _rng.randi() % HAUTS.size()
	p.bas = _rng.randi() % BAS.size()
	p.chaussures = _rng.randi() % CHAUSSURES.size()
	p.manches = _rng.randf() < 0.6
	p.vit = _rng.randf_range(2.4, 3.2) if _rng.randf() < 0.05 else _rng.randf_range(1.05, 1.6)
	p.foulee = _rng.randf_range(0.9, 1.1)
	p.carrure = _rng.randf_range(0.92, 1.12)
	var age := _rng.randf()
	if age < 0.09:
		p.k = _rng.randf_range(0.6, 0.74)
		p.vit = _rng.randf_range(1.2, 1.9)
		p.carrure = _rng.randf_range(0.95, 1.05)
	elif age < 0.2:
		p.cheveux = 8 + _rng.randi() % 3          # cheveux gris ou blancs
		p.vit = _rng.randf_range(0.7, 1.05)
		p.coiffure = 2 if _rng.randf() < 0.5 else 1
		p.carrure = _rng.randf_range(1.0, 1.15)
	p.jupe = p.coiffure == 1 and _rng.randf() < 0.38
	p.sac = 1 if _rng.randf() < 0.3 else (2 if _rng.randf() < 0.25 else 0)
	p.couleur_sac = _rng.randi() % SACS.size()
	# le reste se déduit de ce qui précède (le tirage des trajets ne change pas)
	var melange := absi(hash([p.i, p.peau, p.haut, p.bas, p.k]))
	var fem: bool = p.coiffure == 1 or (p.coiffure == 2 and melange % 3 == 0)
	var coupe: int = 2 + melange % 4 if fem else [0, 1, 0, 7][melange % 4]      # rangs dans MaillagePieton.COIFFURES, 7 : rasé
	var veste: bool = p.k > 0.8 and not p.jupe and p.sac != 1 and (melange / 16) % 4 == 0
	# indices de palette et options, décodés par pieton.gdshader
	var o: int = p.i * PAS_TAMPON
	tampon[o + 12] = p.peau + 8 * p.cheveux
	tampon[o + 13] = p.haut + 16 * p.bas + (256 if not fem and melange % 6 == 0 and p.k > 0.8 else 0)
	tampon[o + 14] = p.chaussures + 8 * p.couleur_sac + 64 * p.casquette
	tampon[o + 15] = p.carrure
	tampon[o + 19] = coupe + 8 * p.sac + (32 if p.manches or veste else 0) + (64 if p.jupe else 0) + (128 if fem else 0) + (256 if veste else 0) + (512 if p.coiffure == 2 else 0)


func _apparition_pieton(p: Dictionary, libre: bool) -> bool:
	for n in 28:
		var ei := _rng.randi() % aretes.size()
		var e: Dictionary = aretes[ei]
		if e.genre == "c":
			continue
		var t := _rng.randf_range(0.0, e.len)
		var A: Dictionary = noeuds[e.a]
		var fx: float = A.x + e.ux * t
		var fz: float = A.z + e.uz * t
		var d := Vector2(fx - _joueur.x, fz - _joueur.z).length()
		if d < (10.0 if libre else 34.0) or d > R_PIETON - 8.0:
			continue
		if not libre and d < R_PIETON * 0.8 and _visible(fx, fz, 0.42):
			continue
		var ok := true
		for q in pietons:
			if q.on and not is_same(q, p) and absf(q.x - fx) < 1.6 and absf(q.z - fz) < 1.6:
				ok = false
				break
		if not ok:
			continue
		_habiller(p)
		_debut_arete(p, e.a if _rng.randf() < 0.5 else e.b, ei)
		p.t = clampf(p.t + (t if p.de == e.a else e.len - t), 0.0, p.len)
		p.x = p.ax + p.ux * p.t - p.uz * p.lat
		p.z = p.az + p.uz * p.t + p.ux * p.lat
		p.ry = atan2(p.ux, p.uz)
		p.on = true
		p.paire = null
		p.v = p.vit
		p.ph = _rng.randf() * TAU
		p.discute = -1.0
		return true
	return false


## Pose un piéton sur le trottoir le plus proche (tests).
func poser_pieton(x: float, z: float) -> Dictionary:
	var meilleur := -1
	var dmin := 1e9
	for k in aretes.size():
		var e: Dictionary = aretes[k]
		if e.genre != "w":
			continue
		var A: Dictionary = noeuds[e.a]
		var t := clampf((x - A.x) * e.ux + (z - A.z) * e.uz, 0.0, e.len)
		var d := Vector2(A.x + e.ux * t - x, A.z + e.uz * t - z).length()
		if d < dmin:
			dmin = d
			meilleur = k
	for p in pietons:
		if not p.on:
			_habiller(p)
			var e: Dictionary = aretes[meilleur]
			_debut_arete(p, e.a, meilleur)
			var A: Dictionary = noeuds[e.a]
			p.t = clampf((x - A.x) * e.ux + (z - A.z) * e.uz, 0.0, e.len)
			p.lat = 0.0
			p.x = A.x + e.ux * p.t
			p.z = A.z + e.uz * p.t
			p.ry = atan2(p.ux, p.uz)
			p.on = true
			p.v = p.vit
			p.ph = 0.0
			p.discute = -1.0
			p.paire = null
			return p
	return {}


func _retirer_pieton(p: Dictionary) -> void:
	p.on = false
	p.paire = null
	for q in 12:
		_tampon_p[p.i * PAS_TAMPON + q] = 0.0       # échelle nulle : invisible


## La voiture du joueur arrive (devant une porte de garage, une cour, un passage) : 0 rien, 1 il la laisse passer, ±2 il est sur son
## chemin et s'écarte, vers la gauche (+) ou la droite (−) de la voiture. Au-delà de 14 m il ne l'a pas vue venir : à vive allure en ville,
## on peut encore renverser quelqu'un.
func _devant_la_voiture(p: Dictionary) -> int:
	if _joueur_voiture == null:
		return 0
	var ph := _joueur_voiture.physique
	var allure := absf(ph.u)
	if allure < 0.3:
		return 0
	var rel := Vector2(p.x - ph.x, p.z - ph.z)
	var avant := Vector2(sin(ph.ry), cos(ph.ry)) * signf(ph.u)
	var long := rel.dot(avant) - ph.L * 0.5
	if long < -ph.L or long > minf(14.0, 2.0 + allure * 1.6):
		return 0
	var lat := rel.dot(Vector2(cos(ph.ry), -sin(ph.ry)))
	var ecart := absf(lat) - ph.W * 0.5
	if ecart < 0.65 and long > -ph.L * 0.5:
		return 2 if lat >= 0.0 else -2
	if ecart < 1.8:
		var marche := Vector2(sin(p.ry), cos(p.ry)).dot(Vector2(cos(ph.ry), -sin(ph.ry)))
		return 1 if marche * lat < 0.0 else 0         # il allait couper la route
	return 0


func _maj_pieton(p: Dictionary, dt: float) -> void:
	if Vector2(p.x - _joueur.x, p.z - _joueur.z).length() > R_PIETON:
		_retirer_pieton(p)
		return
	var passage := _devant_la_voiture(p)
	if passage != 0:
		p.v = 0.0
		if absi(passage) == 2:            # sur le chemin : il s'écarte d'un pas vif, du côté où il est déjà
			var h := _joueur_voiture.physique.ry
			var pas := Vector2(cos(h), -sin(h)) * signf(passage) * 2.6
			p.x += pas.x * dt
			p.z += pas.y * dt
			p.v = 2.6
			p.ry += clampf(wrapf(atan2(pas.x, pas.y) - p.ry, -PI, PI), -9.0 * dt, 9.0 * dt)
			p.ph += p.v * dt * 4.2 * p.foulee
		return
	if p.etat == "marche":
		p.vitrine -= dt
		var vit: float = p.vit
		var tt := minf(p.len, p.t + 1.3)
		var cible := Vector2(p.ax + p.ux * tt - p.uz * p.lat, p.az + p.uz * tt + p.ux * p.lat)
		var d := (cible - Vector2(p.x, p.z)).normalized()
		var vx := d.x * vit
		var vz := d.y * vit
		# s'écarter du joueur, des voitures et des autres piétons
		var ecart := Vector2.ZERO
		for k: int in _cercles_pres(p.x, p.z, 6.0):
			var q: Array = _cercles[k]
			if is_same(q[6], p):
				continue
			var e := Vector2(p.x - q[0], p.z - q[1])
			var l := e.length()
			var genre: int = q[5]
			var R: float
			var force: float
			if genre == 1:
				R = 0.7
				force = 1.3
			elif genre == 2:
				R = 1.7
				force = 2.6
				if l < 1.0:
					vit *= 0.25
			else:
				var vq := Vector2(q[3], q[4]).length()
				R = q[2] + 1.0 + minf(3.0, vq * 0.3)
				force = 5.0 if vq > 1.5 else 2.4
			if l < R and l > 1e-4:
				ecart += e / l * (R - l) / R * force
		# l'écart ne repousse jamais en arrière (sinon un piéton face à une voiture arrêtée resterait figé) : de côté seulement
		var recul := ecart.dot(d)
		if recul < 0.0:
			ecart -= d * recul
		var vv: Vector2 = Vector2(vx, vz) * (vit / p.vit) + ecart
		var nxp: float = p.x + vv.x * dt
		var nzp: float = p.z + vv.y * dt
		p.x = nxp
		p.z = nzp
		p.t = maxf(p.t, (p.x - p.ax) * p.ux + (p.z - p.az) * p.uz)
		p.v = vv.length()
		if p.v > 0.2:
			var voulu := atan2(vv.x, vv.y)
			p.ry += clampf(wrapf(voulu - p.ry, -PI, PI), -9.0 * dt, 9.0 * dt)
		p.ph += p.v * dt * 4.2 * p.foulee
		var e: Dictionary = aretes[p.e]
		# arrêt devant une vitrine (trottoir, loin des coins)
		if e.genre == "w" and p.vitrine < 0.0 and p.t > 5.0 and p.t < p.len - 5.0 and absf(p.lat) < 1.3:
			if _rng.randf() < 0.5:
				p.etat = "vitrine"
				p.minuteur = _rng.randf_range(4.0, 9.0)
				p.fx = e.bx
				p.fz = e.bz
			else:
				p.vitrine = _rng.randf_range(6.0, 18.0)
		# rencontre : discussion
		if e.genre == "w" and p.t > 4.0 and p.t < p.len - 4.0 and p.discute < 0.0 and p.paire == null:
			p.discute = _rng.randf_range(2.0, 8.0)
		if p.discute > 0.0:
			p.discute -= dt
			if p.discute <= 0.0:
				p.discute = 1e9
				for q in pietons:
					if q.on and not is_same(q, p) and q.etat == "marche" and absf(q.x - p.x) < 2.4 and absf(q.z - p.z) < 2.4 and _rng.randf() < 0.35:
						p.etat = "discute"
						q.etat = "discute"
						p.paire = q
						q.paire = p
						p.minuteur = _rng.randf_range(6.0, 14.0)
						q.minuteur = p.minuteur
						break
		# bout de tronçon : on choisit la suite 2 m avant le coin ; feu pas bon → on attend avant le passage
		if p.t >= p.len - 2.0 and p.suite < 0:
			var ei := _choisir_arete(p, p.vers)
			var en: Dictionary = aretes[ei]
			if en.genre == "c" and not feux.traversee_ok(en.o):
				p.etat = "attend"
				p.attend_e = ei
				p.attend_n = p.vers
				p.minuteur = 0.0
				p.attente = 0.0
				var avant: bool = en.a == p.vers
				p.fx = en.ux if avant else -en.ux
				p.fz = en.uz if avant else -en.uz
			else:
				p.suite = ei
		elif p.t >= p.len - 0.35 and p.suite >= 0:
			var en2: Dictionary = aretes[p.suite]
			if en2.genre == "c" and feux.etat(en2.o) != FeuxVille.ROUGE:
				# le feu a changé entre-temps : on attend au bord du passage
				p.etat = "attend"
				p.attend_e = p.suite
				p.attend_n = p.vers
				p.minuteur = 0.0
				p.attente = 0.0
				var av: bool = en2.a == p.vers
				p.fx = en2.ux if av else -en2.ux
				p.fz = en2.uz if av else -en2.uz
				p.suite = -1
			else:
				_debut_arete(p, p.vers, p.suite)
	elif p.etat == "attend":
		p.v = 0.0
		p.attente += dt
		p.minuteur += dt
		if p.minuteur > 0.25:
			p.minuteur = 0.0
			var e: Dictionary = aretes[p.attend_e]
			if feux.traversee_ok(e.o):
				p.etat = "marche"
				p.suite = p.attend_e
			elif p.attente > 40.0:
				var ei := _choisir_arete(p, p.attend_n)
				if not (aretes[ei].genre == "c" and not feux.traversee_ok(aretes[ei].o)):
					p.etat = "marche"
					p.suite = ei
				p.attente = 0.0
		p.ry += clampf(wrapf(atan2(p.fx, p.fz) - p.ry, -PI, PI), -5.0 * dt, 5.0 * dt)
	elif p.etat == "vitrine":
		p.v = 0.0
		p.minuteur -= dt
		p.ry += clampf(wrapf(atan2(p.fx, p.fz) - p.ry, -PI, PI), -4.0 * dt, 4.0 * dt)
		if p.minuteur <= 0.0 or (Vector2(p.x - _joueur.x, p.z - _joueur.z).length() < 1.2 and _joueur_voiture == null):
			p.etat = "marche"
			p.vitrine = _rng.randf_range(10.0, 25.0)
	elif p.etat == "discute":
		p.v = 0.0
		p.minuteur -= dt
		var q: Variant = p.paire
		if q == null or not q.on or q.etat != "discute":
			p.etat = "marche"
			p.paire = null
			return
		p.ry += clampf(wrapf(atan2(q.x - p.x, q.z - p.z) - p.ry, -PI, PI), -5.0 * dt, 5.0 * dt)
		p.ph += dt * 2.2
		if p.minuteur <= 0.0:
			p.etat = "marche"
			p.paire = null
			p.vitrine = _rng.randf_range(10.0, 25.0)
			p.discute = -1.0


# ═══════════ Rendu (MultiMesh) ═══════════

func _construire_rendu() -> void:
	_materiau_voitures = ShaderMaterial.new()
	_materiau_voitures.shader = load("res://scripts/circulation/voiture_ville.gdshader")
	for m in _flotte:
		if _mm_caisses.has(m.id):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = CarrosseriesVille.maillage(m)
		mm.instance_count = MAX_V
		var mi := _mmi(mm, _materiau_voitures, "Caisses_" + str(m.id))
		_mm_caisses[m.id] = mi
	var mr := MultiMesh.new()
	mr.transform_format = MultiMesh.TRANSFORM_3D
	mr.mesh = CarrosseriesVille.roue()
	mr.instance_count = MAX_V * 4
	var mat_roue := StandardMaterial3D.new()
	mat_roue.vertex_color_use_as_albedo = true
	mat_roue.roughness = 0.7
	mat_roue.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mm_roues = _mmi(mr, mat_roue, "Roues")
	# près du joueur : vrais modèles, dès qu'ils sont prêts (CorpsVille)
	add_child(corps)
	corps.demander(_flotte.map(func(m: Dictionary) -> String: return m.id))
	var rv := MultiMesh.new()
	rv.transform_format = MultiMesh.TRANSFORM_3D
	rv.mesh = CorpsVille.roue()
	rv.instance_count = (int(CorpsVille.NOMBRES[3][0][0]) + int(CorpsVille.NOMBRES[3][1][0])) * 4
	_mm_roues_vraies = _mmi(rv, mat_roue, "RouesVraies")
	var rl := MultiMesh.new()
	rl.transform_format = MultiMesh.TRANSFORM_3D
	rl.mesh = CorpsVille.roue_legere()
	rl.instance_count = MAX_V * 4
	_mm_roues_legeres = _mmi(rl, mat_roue, "RouesLegeres")
	ombres = OmbresVille.new(self, MAX_V)
	# passants : un maillage de près et un au loin, habillés et animé par pieton.gdshader
	var mat_p := ShaderMaterial.new()
	mat_p.shader = load("res://scripts/circulation/pieton.gdshader")
	var palette := PackedVector3Array()
	for liste: Array in [PEAUX, CHEVEUX, CASQUETTES, HAUTS, BAS, CHAUSSURES, SACS]:
		for h: String in liste:
			var c := Color(h).srgb_to_linear()
			palette.append(Vector3(c.r, c.g, c.b))
	palette.resize(64)
	mat_p.set_shader_parameter("palette", palette)
	foule = FouleAffichee.new(self, mat_p, MAX_P + Habitues.NOMBRE)
	_tampon_p.resize(MAX_P * PAS_TAMPON)


func _mmi(mm: MultiMesh, mat: Material, nom: String) -> MultiMeshInstance3D:
	var zero := Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO)
	for i in mm.instance_count:
		mm.set_instance_transform(i, zero)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.name = nom
	mi.custom_aabb = AABB(Vector3(-400, -10, -400), Vector3(800, 40, 800))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Seules les voitures et les personnes que la caméra peut voir sont envoyées au dessin.
func _ecrire_instances() -> void:
	foule.debut(get_viewport().get_camera_3d() if joueur_fixe == Vector3.INF else null, qualite)
	var simples := {}
	for id: String in _mm_caisses:
		_montrees[id] = 0
		simples[id] = 0
	var roues := 0
	var vues := []                    # [distance, voiture] : ombres
	var proches := []                 # [distance, voiture] : candidates au vrai modèle
	var limites: Array = CorpsVille.NOMBRES[qualite]
	var cam := get_viewport().get_camera_3d() if joueur_fixe == Vector3.INF else null
	for c in voitures:
		if not c.on:
			continue
		var q := Vector3(c.x, 0.8, c.z)
		var d := q.distance_to(cam.global_position) if cam else INF
		if not foule.voit_voiture(q):
			c.attend = false      # hors de vue : elle peut changer de corps sans qu'on le voie
			continue
		_montrees[c.modele.id] += 1
		vues.append([d, c])
		# un corps déjà pris se garde un peu plus loin : pas d'aller-retour à la limite
		var dv: float = d * (0.9 if int(c.get("corps", 0)) > 0 else 1.0)
		if dv < float(limites[2][1]) and not CorpsVille.pret(c.modele.id):
			c.attend = true       # vue de près en caisse simple avant que son modèle soit prêt : elle le reste tant qu'on la regarde
		elif dv >= float(limites[2][1]):
			c.attend = false
		if dv < float(limites[2][1]) and not c.get("attend", false):
			proches.append([dv, c])
			continue
		c.corps = 0
		_ecrire_voiture(c, simples[c.modele.id], roues)
		simples[c.modele.id] += 1
		roues += 4
	vues.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	ombres.ecrire(vues, qualite, _nuit)
	for c in _ecrire_proches(proches, limites):
		_ecrire_voiture(c, simples[c.modele.id], roues)
		simples[c.modele.id] += 1
		roues += 4
	for id: String in _mm_caisses:
		var mi: MultiMeshInstance3D = _mm_caisses[id]
		mi.multimesh.visible_instance_count = simples[id]
		mi.visible = simples[id] > 0
	_mm_roues.multimesh.visible_instance_count = roues
	_mm_roues.visible = roues > 0
	_pair_rendu = not _pair_rendu
	for p in pietons:
		if p.on:
			var loin: bool = absf(p.x - _cam_pos.x) > 15.0 or absf(p.z - _cam_pos.z) > 15.0
			if not loin or (p.i % 2 == 0) == _pair_rendu:
				_ecrire_pieton(p)
	for p in pietons:
		if p.on:
			foule.ajouter(_tampon_p, p.i)
	for p in habitues.gens:
		if p.on:
			foule.ajouter(habitues.tampon, p.i)
	foule.fin()


## Vrais modèles pour les plus proches, dans la limite du réglage ; renvoie les voitures en trop, à dessiner en caisse simple.
func _ecrire_proches(proches: Array, limites: Array) -> Array:
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var reste := []
	var rangs := {}
	vraies = [0, 0, 0]
	for q: Array in proches:
		var c: Dictionary = q[1]
		var f := 0
		while f < 3 and (float(q[0]) >= float(limites[f][1]) or vraies[f] >= int(limites[f][0])):
			f += 1
		c.corps = 0 if f == 3 else f + 1
		if f == 3:
			reste.append(c)
			continue
		var cle: String = CorpsVille.FINESSES[f] + "|" + str(c.modele.id)
		_ecrire_vraie(c, _lot_vrai(cle, c.modele.id, CorpsVille.FINESSES[f]), rangs.get(cle, 0), _mm_roues_vraies if f < 2 else _mm_roues_legeres, (int(vraies[0]) + int(vraies[1]) if f < 2 else int(vraies[2])) * 4)
		rangs[cle] = int(rangs.get(cle, 0)) + 1
		vraies[f] += 1
	for cle: String in _mm_vraies:
		var mi: MultiMeshInstance3D = _mm_vraies[cle]
		mi.multimesh.visible_instance_count = rangs.get(cle, 0)
		mi.visible = rangs.has(cle)
	_mm_roues_vraies.multimesh.visible_instance_count = (int(vraies[0]) + int(vraies[1])) * 4
	_mm_roues_vraies.visible = vraies[0] + vraies[1] > 0
	_mm_roues_legeres.multimesh.visible_instance_count = int(vraies[2]) * 4
	_mm_roues_legeres.visible = vraies[2] > 0
	return reste


func _lot_vrai(cle: String, id: String, finesse: String) -> MultiMesh:
	if not _mm_vraies.has(cle):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = CorpsVille.corps(id)[finesse]
		mm.instance_count = int(CorpsVille.NOMBRES[3][CorpsVille.FINESSES.find(finesse)][0])
		_mm_vraies[cle] = _mmi(mm, _materiau_voitures, "Vraies_" + cle.replace("|", "_"))
	return (_mm_vraies[cle] as MultiMeshInstance3D).multimesh


func _ecrire_vraie(c: Dictionary, mm: MultiMesh, rang: int, roues: MultiMeshInstance3D, roue: int) -> void:
	var b := Basis(Vector3.UP, c.ry)
	var o := Vector3(c.x, 0, c.z)
	mm.set_instance_transform(rang, Transform3D(b, o))
	var col: Color = c.couleur
	mm.set_instance_custom_data(rang, Color(col.r, col.g, col.b, 1.0 if c.frein else 0.0))
	var tourne := b * Basis(Vector3.RIGHT, fmod(c.roule, TAU))
	var j := 0
	for e: Array in CorpsVille.corps(c.modele.id).essieux:
		var r: float = e[2]
		for sx: float in [-1.0, 1.0]:
			roues.multimesh.set_instance_transform(roue + j, Transform3D(tourne.scaled_local(Vector3(r, r, r)), o + b * Vector3(sx * float(e[1]), r, e[0])))
			j += 1


## `rang` : place parmi les voitures montrées de ce modèle ; `roue` : place de sa première roue.
func _ecrire_voiture(c: Dictionary, rang: int, roue: int) -> void:
	var b := Basis(Vector3.UP, c.ry)
	var mm: MultiMesh = (_mm_caisses[c.modele.id] as MultiMeshInstance3D).multimesh
	mm.set_instance_transform(rang, Transform3D(b, Vector3(c.x, 0, c.z)))
	var col: Color = c.couleur
	mm.set_instance_custom_data(rang, Color(col.r, col.g, col.b, 1.0 if c.frein else 0.0))
	var hw: float = c.W * 0.5 - 0.13
	var hl: float = c.modele.WB * 0.5
	var r: float = c.rr
	var j := 0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var pos := Vector3(c.x, r, c.z) + b * Vector3(sx * hw, 0, sz * hl)
			var t := Transform3D(b * Basis(Vector3.RIGHT, fmod(c.roule, TAU)) * Basis().scaled(Vector3(r * 0.7, r, r)), pos)
			_mm_roues.multimesh.set_instance_transform(roue + j, t)
			j += 1


func _ecrire_pieton(p: Dictionary) -> void:
	var k: float = p.k
	var y := float(jeu.ville.hauteur_sol(p.x, p.z)) if jeu and jeu.ville else Ville.HAUTEUR_TROTTOIR
	var marche: bool = p.etat == "marche" and p.v > 0.15
	var amp := minf(0.62, 0.16 + p.v * 0.24) if marche else 0.0
	var o: int = p.i * PAS_TAMPON
	var c := cos(p.ry) * k
	var s := sin(p.ry) * k
	# le corps s'abaisse un peu quand les jambes sont écartées
	y -= (1.0 - cos(sin(p.ph) * amp)) * 0.8 * k
	_tampon_p[o] = c
	_tampon_p[o + 2] = s
	_tampon_p[o + 3] = p.x
	_tampon_p[o + 5] = k
	_tampon_p[o + 7] = y
	_tampon_p[o + 8] = -s
	_tampon_p[o + 10] = c
	_tampon_p[o + 11] = p.z
	_tampon_p[o + 16] = fmod(p.ph, TAU)
	_tampon_p[o + 17] = amp
	_tampon_p[o + 18] = 1.0 if p.etat == "discute" else 0.0
