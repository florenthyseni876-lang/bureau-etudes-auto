class_name Mobilier
extends Node3D
## Mobilier urbain de toute la ville (js/45b) : lampadaires, feux tricolores, panneaux de direction, arbres d'alignement et
## des îlots, bancs, poubelles, abribus, bouches d'incendie. Objets répétés en MultiMesh, détails fixes fusionnés.
##
## Éclairage de nuit : une réserve de lumières (8 à 28 selon la qualité) est posée sur les lampadaires les plus proches de
## la caméra (mise à jour 4 fois par seconde) ; les têtes de lampadaire restent lumineuses partout (émission).

const PAS_FEU := 0.28             ## m entre deux verres d'un feu
const PAS_LAMPADAIRES := 32.0
const CLES_DIRECTION: Array[String] = ["garage1", "pieces", "concess", "garage2", "garage3", "garage4", "ecole", "banque", "bureau"]
const LUMIERES_PAR_QUALITE: Array[int] = [8, 14, 20, 28]

var _lentilles: Array[MultiMeshInstance3D] = [null, null]   ## de même : la lentille allumée monte ou descend dans son boîtier
var _materiaux_feux: Array = [null, null]   ## matériaux des lentilles [est-ouest, nord-sud] (regler_feux)
var _etats_feux: Array[int] = [-1, -1]
var ville: Ville
var lampes_basses: Array[Vector3] = []     ## lampes des allées (cœurs d'îlot) : servies par la même réserve de lumières
var lampadaires: Array[Vector3] = []      ## position de la lumière sous chaque tête
var projecteurs: Array[Vector3] = []      ## têtes de mâts hauts (port) : lumières à longue portée, à part
var _lumieres_hautes: Array[OmniLight3D] = []
var materiau_ampoule: StandardMaterial3D
var _lumieres: Array[OmniLight3D] = []
var _nb_lumieres := 20
var _nuit := 0.0
var _minuterie := 0.0
var places: Array[Dictionary] = []         ## où s'asseoir ou attendre : {pos (sol), ry, genre (Habitues.HEURES), assise (hauteur ; 0 : debout)}
const PORTEE_BASSE := 190.0                ## arbres et mâts en réglage bas (m)

var terrasses := Terrasses.new()
var arbres: Array = []                     ## arbres de la ville : [essence, pied]
var trottoir: Trottoir
var _rng := RandomNumberGenerator.new()
var _murs: Node3D
var _semis: Array[SemisVisible] = []
var _petits: Array = []          ## [SemisVisible, portée] : petites pièces de toute la ville, montrées objet par objet selon leur distance
var _qualite := 2
var _fixe: Node3D                          ## détails fixes (fusionnés à la fin)


func _ready() -> void:
	_rng.seed = 515
	_murs = Node3D.new()
	_murs.name = "CollisionsMobilier"
	add_child(_murs)
	_fixe = Node3D.new()
	_fixe.name = "Fixe"
	add_child(_fixe)
	_lampadaires()
	_lampes_d_allee()
	_feux()
	_arbres()
	trottoir = Trottoir.new(_fixe, places, func(p: Vector3, taille: Vector3, ry: float) -> void:
		var mur := Outils3D.mur(_murs, taille, p)
		mur.rotation.y = ry, _libre, Ville.HAUTEUR_TROTTOIR)
	_bancs_et_abribus()
	places.append_array(ville.coeurs.places)
	_terrasses()
	_bouches_incendie()
	_panneaux_direction()
	_fusionner_par_quartier()
	for i in LUMIERES_PAR_QUALITE[3]:
		var l := OmniLight3D.new()
		l.omni_range = 21.0
		l.omni_attenuation = 1.1
		l.light_color = Color(1.0, 0.82, 0.58)
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lumieres.append(l)
	for i in 5:
		var l := OmniLight3D.new()
		l.omni_range = 62.0
		l.omni_attenuation = 0.9
		l.light_color = Color(1.0, 0.9, 0.74)
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lumieres_hautes.append(l)


func regler_nuit(n: float) -> void:
	_nuit = n
	materiau_ampoule.emission_energy_multiplier = lerpf(0.15, 6.0, n)


## Un maillage par matière et par quartier : toute la ville d'un bloc coûtait 45 000 triangles, même pour un seul banc à l'image.
func _fusionner_par_quartier() -> void:
	var quartiers: Array[Node3D] = []
	for i in 4:
		var q := Node3D.new()
		q.name = "Quartier%d" % i
		_fixe.add_child(q)
		quartiers.append(q)
	for n in _fixe.get_children():
		if not n in quartiers:
			var p := (n as Node3D).position
			_fixe.remove_child(n)
			quartiers[(1 if p.x > 0.0 else 0) + (2 if p.z > 0.0 else 0)].add_child(n)
	for q in quartiers:
		Outils3D.fusionner(q)


## Petite pièce répétée dans toute la ville (bras, lanternes, feux). Une portée réglée sur le semis entier se mesurerait depuis le centre
## de la ville : au bout des avenues, les lanternes flottaient sans leur bras et les feux n'avaient plus de boîtier.
func petite_piece(m: MultiMeshInstance3D, places: Array, portee: float) -> MultiMeshInstance3D:
	m.visibility_range_end = 0.0
	m.visibility_range_end_margin = 0.0
	m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	_petits.append([SemisVisible.new(m, places), portee])
	return m


## Réglage bas : arbres et mâts hors de l'image non dessinés (appelé par Ville à chaque image). Petites pièces : toujours.
func trier(cam: Camera3D) -> void:
	for p: Array in _petits:
		if RetroPolice.actif:
			(p[0] as SemisVisible).montrer_tout()
		else:
			(p[0] as SemisVisible).trier(cam, p[1])
	if _qualite > 0:
		return
	for s in _semis:
		if RetroPolice.actif:
			s.montrer_tout()                 # le rétroviseur regarde derrière
		else:
			s.trier(cam, PORTEE_BASSE)


func regler_qualite(q: int) -> void:
	_qualite = q
	if q > 0:
		for s in _semis:
			s.montrer_tout()
	_nb_lumieres = LUMIERES_PAR_QUALITE[clampi(q, 0, 3)]


const PORTEE_LUMIERES := 92.0    ## m : au-delà, aucune vraie lumière
const PORTEE_ALLEES := 42.0
const PORTEE_HAUTES := 240.0
var _environs: Array = []
var _releve := Vector3.INF
var _limite := PORTEE_LUMIERES   ## m : où s'arrête la réserve, lissé ; la lumière s'y éteint en fondu et le rond au sol prend le relais

## Sert les lampadaires les plus proches de la caméra (appelé par Ville à chaque image). Une lumière ne change de lampadaire
## qu'éteinte : en roulant, on ne voit ni s'allumer ni s'éteindre celui du bout de la rue.
func suivre_camera(cam: Vector3, dt: float = -1.0) -> void:
	if dt < 0.0:
		dt = get_process_delta_time()
	if _nuit <= 0.15:
		for l in _lumieres:
			l.visible = false
		for l in _lumieres_hautes:
			l.visible = false
		return
	_allumer_projecteurs(cam)
	# celles des environs, relevées quatre fois par seconde ; leur distance, à chaque image
	_minuterie -= dt
	if _minuterie <= 0.0 or cam.distance_squared_to(_releve) > 64.0:
		_minuterie = 0.25
		_releve = cam
		_environs.clear()
		for p in lampadaires:
			if Vector2(p.x - cam.x, p.z - cam.z).length_squared() < (PORTEE_LUMIERES + 12.0) * (PORTEE_LUMIERES + 12.0):
				_environs.append([p, true])
		for p in lampes_basses:
			if Vector2(p.x - cam.x, p.z - cam.z).length_squared() < (PORTEE_ALLEES + 12.0) * (PORTEE_ALLEES + 12.0):
				_environs.append([p, false])
	var proches: Array = []
	for e in _environs:
		var p: Vector3 = e[0]
		# les petites ne prennent une lumière à la rue que de près
		var d := Vector2(p.x - cam.x, p.z - cam.z).length() * (1.0 if e[1] else PORTEE_LUMIERES / PORTEE_ALLEES)
		if d < PORTEE_LUMIERES:
			proches.append([d, p, e[1]])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# la première lampe sans lumière fixe la limite : elle se resserre tout de suite, et se relâche doucement
	var bord: float = proches[_nb_lumieres][0] if proches.size() > _nb_lumieres else PORTEE_LUMIERES
	if absf(bord - _limite) > 40.0:
		_limite = bord                # joueur déplacé d'un coup
	_limite = minf(bord, move_toward(_limite, bord, dt * 12.0))
	for i in _lumieres.size():
		var l := _lumieres[i]
		var part := 0.0
		if i < mini(_nb_lumieres, proches.size()):
			part = 1.0 - smoothstep(_limite * 0.62, _limite * 0.97, float(proches[i][0]))
		l.visible = part > 0.01
		if l.visible:
			l.position = proches[i][1]
			l.omni_range = 21.0 if proches[i][2] else 12.0
			l.light_energy = (6.0 if proches[i][2] else 2.2) * _nuit * part
	DecorRegion.regler_relais(_limite * 0.62, _limite * 0.35)


func _allumer_projecteurs(cam: Vector3) -> void:
	var proches: Array = []
	for p in projecteurs:
		var d := Vector2(p.x - cam.x, p.z - cam.z).length()
		if d < PORTEE_HAUTES:
			proches.append([d, p])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n := _lumieres_hautes.size()
	var limite: float = proches[n][0] if proches.size() > n else PORTEE_HAUTES
	for i in n:
		var l := _lumieres_hautes[i]
		var part := 1.0 - smoothstep(limite * 0.75, limite * 0.98, float(proches[i][0])) if i < proches.size() else 0.0
		l.visible = part > 0.01
		if l.visible:
			l.position = proches[i][1]
			l.light_energy = 14.0 * _nuit * part


func _pres(v: float, axes: Array[float], marge: float) -> bool:
	for a in axes:
		if absf(v - a) < marge:
			return true
	return false


func _libre(x: float, z: float, r: float) -> bool:
	var c := Rect2(x - r, z - r, 2 * r, 2 * r)
	for e in ville.emprises:
		if c.intersects(e):
			return false
	for a in ville.amenages:
		if c.intersects(a):
			return false
	for b in ville.bateaux:
		if c.intersects(b.grow(0.5)):
			return false
	for b in ArretsBus.emprises():
		if c.intersects(b):
			return false
	for b in ville.seuils:
		if c.intersects(b):
			return false
	return true


# ═══════════ Lampadaires (js/45b : lamp) ═══════════

func _lampadaires() -> void:
	var mats: Array = []
	var socles: Array = []
	var bras: Array = []
	var tetes: Array = []
	var points: Array = []   # [pied, direction vers la chaussée]
	for r in Monde.RX:
		for s: float in [-1.0, 1.0]:
			var t := -270.0 + (0.0 if s > 0 else 16.0)
			while t <= 275.0:
				if not _pres(t, Monde.RZ, 15.0):
					points.append([Vector3(r + s * 8.7, Ville.HAUTEUR_TROTTOIR, t), Vector3(-s, 0, 0)])
				t += PAS_LAMPADAIRES
	for r in Monde.RZ:
		for s: float in [-1.0, 1.0]:
			var t := -270.0 + (0.0 if s > 0 else 16.0)
			while t <= 275.0:
				if not _pres(t, Monde.RX, 15.0):
					points.append([Vector3(t, Ville.HAUTEUR_TROTTOIR, r + s * 8.7), Vector3(0, 0, -s)])
				t += PAS_LAMPADAIRES
	# quatre aux coins de chaque carrefour, le bras vers le milieu : à quinze mètres du dernier lampadaire, il y faisait nuit noire
	for rx in Monde.RX:
		for rz in Monde.RZ:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var coin := Vector3(sx * 11.7, 0, sz * 8.9) if sx * sz > 0.0 else Vector3(sx * 8.9, 0, sz * 11.7)      # derrière le passage piéton
					if _libre(rx + coin.x, rz + coin.z, 0.2):
						points.append([Vector3(rx, Ville.HAUTEUR_TROTTOIR, rz) + coin, -coin.normalized()])
	for pt: Array in points:
		var p: Vector3 = pt[0]
		var d: Vector3 = pt[1]
		# pas de lampadaire devant une entrée (bien à vendre, porte de garage)
		var gene := false
		for q in Monde.zones():
			var porte: Vector2 = q.porte
			if (q.immo or q.type == "garage") and Vector2(porte.x - p.x, porte.y - p.z).length() < 6.5:
				gene = true
		for b in ville.bateaux:
			if b.grow(1.0).has_point(Vector2(p.x, p.z)):
				gene = true
		for b in ville.seuils + ArretsBus.emprises():          # l'abri d'un arrêt de bus a son propre plafonnier
			if b.has_point(Vector2(p.x, p.z)):
				gene = true
		if gene:
			continue
		var b := Basis.looking_at(-d, Vector3.UP)
		mats.append(Transform3D(Basis(), p + Vector3(0, 3.1, 0)))
		socles.append(Transform3D(Basis(), p + Vector3(0, 0.25, 0)))
		bras.append(Transform3D(b, p + Vector3(0, 6.15, 0) + d * 0.85))
		tetes.append(Transform3D(b, p + Vector3(0, 6.15, 0) + d * 1.75))
		Outils3D.poteau(_murs, 0.13, 6.2, p + Vector3(0, 3.1, 0))
		lampadaires.append(p + Vector3(0, 5.8, 0) + d * 1.75)
	var mat_poteau := Outils3D.materiau(Color(0.21, 0.24, 0.26), 0.55, 0.6)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 6.2
	cyl.radial_segments = 8
	cyl.rings = 1
	var semis := Outils3D.multimesh(self, cyl, mats, mat_poteau)
	semis.name = "Mats"
	_semis.append(SemisVisible.new(semis, mats))
	var socle := BoxMesh.new()
	socle.size = Vector3(0.36, 0.5, 0.36)
	_sans_ombre(petite_piece(Outils3D.multimesh(self, socle, socles, mat_poteau), socles, 90.0), "Socles")
	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.08, 1.8)
	_sans_ombre(petite_piece(Outils3D.multimesh(self, bm, bras, mat_poteau), bras, 170.0), "Bras")
	var tete := BoxMesh.new()
	tete.size = Vector3(0.32, 0.12, 0.95)
	# sans ombre, comme le bras qui la porte : son ombre seule faisait une tache carrée au milieu de la chaussée
	_sans_ombre(petite_piece(Outils3D.multimesh(self, tete, tetes, Outils3D.materiau(Color(0.3, 0.33, 0.36), 0.5, 0.5)), tetes, 170.0), "Lanternes")
	# au-delà de la réserve de vraies lumières, un rond de lumière au sol, comme dans les régions
	var disque := PlaneMesh.new()
	disque.size = Vector2.ONE
	var ronds: Array = []
	for p in lampadaires:
		ronds.append(Transform3D(Basis().scaled(Vector3(24.0, 1, 24.0)), Vector3(p.x, 0.16, p.z)))
	var halos := Outils3D.multimesh(self, disque, ronds, DecorRegion._mat_halo())
	_sans_ombre(halos, "Halos")
	DecorRegion.halo_de_nuit(halos)
	# vasques lumineuses sous les têtes
	var vasque := BoxMesh.new()
	vasque.size = Vector3(0.26, 0.04, 0.78)
	var vasques: Array = []
	for t: Transform3D in tetes:
		vasques.append(Transform3D(t.basis, t.origin + Vector3(0, -0.07, 0)))
	materiau_ampoule = StandardMaterial3D.new()
	materiau_ampoule.albedo_color = Color(1.0, 0.94, 0.8)
	materiau_ampoule.emission_enabled = true
	materiau_ampoule.emission = Color(1.0, 0.84, 0.6)
	materiau_ampoule.emission_energy_multiplier = 0.15
	var mmv := petite_piece(Outils3D.multimesh(self, vasque, vasques, materiau_ampoule), vasques, 300.0)
	mmv.name = "Vasques"
	mmv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ═══════════ Feux tricolores (décor : le lot circulation les animera) ═══════════

## Lampes basses le long des allées des cœurs d'îlot (CoeursIlot.ILOTS) : mât de 3 m, globe ; de près une lumière de la
## réserve, au loin un rond de lumière au sol.
func _lampes_d_allee() -> void:
	var mats: Array = []
	var globes: Array = []
	var ronds: Array = []
	var segments: Array = []
	var interdits: Array[Rect2] = []
	for o: Dictionary in CoeursIlot.ILOTS:
		for a: Array in o.get("allees", []) + o.get("sentiers", []):
			for i in a.size() - 1:
				segments.append([a[i], a[i + 1]])
		for p: Array in o.get("parkings", []):
			interdits.append(CoeursIlot._rect(p[0]))
		for cle: String in ["enrobe", "jardinets", "basket", "boules"]:
			for r: Array in o.get(cle, []):
				interdits.append(CoeursIlot._rect(r))
		for p: Array in o.get("pieces", []):
			interdits.append(CoeursIlot._rect(p[1]))
	for s: Array in segments:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var l := a.distance_to(b)
		var n := roundi(l / 13.0) if l > 18.0 else 0          # les courtes liaisons sont éclairées par leurs voisines, et l'on y coupe en voiture
		for i in n:
			var milieu := a.lerp(b, (i + 0.5) / n)
			# d'un côté de l'allée, sinon de l'autre
			# hors du passage d'une voiture (on fuit aussi par là), et d'abord du côté où aucune autre allée ne tourne
			var travers := (b - a).orthogonal().normalized()
			var ecart := func(p: Vector2) -> float:
				var d := INF
				for q: Array in segments:
					if q != s:
						d = minf(d, Geometry2D.get_closest_point_to_segment(p, q[0], q[1]).distance_to(p))
				return d
			var droite: bool = ecart.call(milieu + travers * 2.4) >= ecart.call(milieu - travers * 2.4)
			for cote: float in ([2.4, -2.4] if droite else [-2.4, 2.4]):
				var p := milieu + (b - a).orthogonal().normalized() * cote
				if globes.any(func(t: Transform3D) -> bool: return Vector2(t.origin.x - p.x, t.origin.z - p.y).length() < 9.0) \
						or segments.any(func(q: Array) -> bool: return Geometry2D.get_closest_point_to_segment(p, q[0], q[1]).distance_to(p) < 2.2) \
						or (interdits + ville.emprises).any(func(r: Rect2) -> bool: return r.grow(0.4).has_point(p)) or _pres(p.x, Monde.RX, 11.0) or _pres(p.y, Monde.RZ, 11.0) \
						or CoeursIlot.arbres().any(func(t: Vector2) -> bool: return t.distance_to(p) < 1.2) or CoeursIlot.mail().any(func(t: Array) -> bool: return Vector2(t[0], t[1]).distance_to(p) < 1.2):
					continue
				mats.append(Transform3D(Basis(), Vector3(p.x, 1.5, p.y)))
				globes.append(Transform3D(Basis(), Vector3(p.x, 3.05, p.y)))
				lampes_basses.append(Vector3(p.x, 3.0, p.y))
				ronds.append(Transform3D(Basis().scaled(Vector3(15.0, 1, 15.0)), Vector3(p.x, 0.07, p.y)))
				Outils3D.poteau(_murs, 0.07, 3.0, Vector3(p.x, 1.5, p.y))
				break
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.06
	cyl.height = 3.0
	cyl.radial_segments = 6
	cyl.rings = 1
	_sans_ombre(petite_piece(Outils3D.multimesh(self, cyl, mats, Outils3D.materiau(Color(0.21, 0.24, 0.26), 0.55, 0.6)), mats, 110.0), "MatsAllees")
	var boule := SphereMesh.new()
	boule.radius = 0.16
	boule.height = 0.3
	boule.radial_segments = 10
	boule.rings = 5
	_sans_ombre(petite_piece(Outils3D.multimesh(self, boule, globes, materiau_ampoule), globes, 190.0), "GlobesAllees")
	var disque := PlaneMesh.new()
	disque.size = Vector2.ONE
	var lueurs := petite_piece(Outils3D.multimesh(self, disque, ronds, DecorRegion.mat_allee()), ronds, 190.0)
	_sans_ombre(lueurs, "LueursAllees")
	DecorRegion.halo_de_nuit(lueurs)


func _feux() -> void:
	var poteaux: Array = []
	var boitiers: Array = []
	var rouges: Array = []
	var verts: Array = []
	for rx in Monde.RX:
		for rz in Monde.RZ:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var p := Vector3(rx + sx * 9.35, Ville.HAUTEUR_TROTTOIR, rz + sz * 9.35)
					poteaux.append(Transform3D(Basis(), p + Vector3(0, 1.75, 0)))
					Outils3D.poteau(_murs, 0.12, 3.5, p + Vector3(0, 1.75, 0))
					# un boîtier tourné vers la rue nord-sud (vert), un vers la rue est-ouest (rouge)
					for k in 2:
						var vers := Vector3(0, 0, -sz) if k == 0 else Vector3(-sx, 0, 0)
						var b := Basis.looking_at(-vers, Vector3.UP)
						# chacun de son côté du poteau : côte à côte, ils se traversaient et se cachaient la moitié des verres
						var c := p + Vector3(0, 3.15, 0) + vers * 0.24 + (Vector3(sx * 0.12, 0, 0) if k == 0 else Vector3(0, 0, sz * 0.12))
						boitiers.append(Transform3D(b, c))
						var lentille := Transform3D(b, c + vers * 0.16)          # au milieu ; regler_feux la met à la hauteur de sa couleur
						if k == 0:
							verts.append(lentille)
						else:
							rouges.append(lentille)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.09
	cyl.height = 3.5
	cyl.radial_segments = 8
	Outils3D.multimesh(self, cyl, poteaux, Outils3D.materiau(Color(0.18, 0.2, 0.22), 0.5, 0.5)).name = "PoteauxFeux"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.98, 0.3)
	_sans_ombre(petite_piece(Outils3D.multimesh(self, bm, boitiers, Outils3D.materiau(Color(0.09, 0.1, 0.11), 0.6)), boitiers, 170.0), "BoitiersFeux")
	var lm := CylinderMesh.new()
	lm.top_radius = 0.1
	lm.bottom_radius = 0.1
	lm.height = 0.03
	lm.radial_segments = 12
	var rot := Basis().rotated(Vector3.RIGHT, PI * 0.5)
	# les trois verres éteints de chaque boîtier, un peu en retrait de celui qui est allumé
	var verres: Array = []
	for t: Transform3D in verts + rouges:
		for y: float in [-PAS_FEU, 0.0, PAS_FEU]:
			verres.append(Transform3D(t.basis * rot, t.origin - t.basis.z * 0.008 + Vector3(0, y, 0)))
	_sans_ombre(petite_piece(Outils3D.multimesh(self, lm, verres, Outils3D.materiau(Color(0.045, 0.05, 0.055), 0.25, 0.2)), verres, 60.0), "VerresFeux")
	# deux groupes de lentilles, chacun avec son matériau : face aux rues nord-sud, face aux rues est-ouest ;
	# la circulation (lot 6) les anime avec regler_feux (vert, orange, rouge)
	var k := 0
	for groupe: Array in [[verts, Color(0.25, 1.0, 0.45)], [rouges, Color(1.0, 0.18, 0.1)]]:
		var l: Array = []
		for t: Transform3D in groupe[0]:
			l.append(Transform3D(t.basis * rot, t.origin))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = groupe[1]
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = groupe[1]
		mat.emission_energy_multiplier = 3.0
		var mm := petite_piece(Outils3D.multimesh(self, lm, l, mat), l, 200.0)
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lentilles[1 - k] = mm
		mm.position.y = -PAS_FEU if k == 0 else PAS_FEU
		_materiaux_feux[1 - k] = mat     # k = 0 : face aux rues nord-sud (o = 1) ; k = 1 : est-ouest (o = 0)
		k += 1


## Couleur des feux d'après l'état des rues [est-ouest, nord-sud] (FeuxVille : 0 vert, 1 orange, 2 rouge).
func regler_feux(etats: Array[int]) -> void:
	for o in 2:
		var mat: StandardMaterial3D = _materiaux_feux[o]
		if mat == null or _etats_feux[o] == etats[o]:
			continue
		_etats_feux[o] = etats[o]
		var c: Color = [Color(0.25, 1.0, 0.45), Color(1.0, 0.62, 0.08), Color(1.0, 0.18, 0.1)][etats[o]]
		mat.albedo_color = c
		mat.emission = c
		_lentilles[o].position.y = [-PAS_FEU, 0.0, PAS_FEU][etats[o]]          # vert en bas, rouge en haut


# ═══════════ Arbres (js/45b : tree) : feuillus en trois masses, conifères ═══════════

func _arbres() -> void:
	var places: Array[Vector3] = []
	# arbres d'alignement au bord des trottoirs (à 7,7 m de l'axe)
	for horizontal: bool in [true, false]:
		var axes: Array[float] = Monde.RZ if horizontal else Monde.RX
		for r in axes:
			for sd: float in [-1.0, 1.0]:
				var t := -266.0
				while t <= 270.0:
					var x := t if horizontal else r + sd * 7.7
					var z := r + sd * 7.7 if horizontal else t
					t += _rng.randf() * 10.0 + 21.0
					if _pres(x if horizontal else z, Monde.RX if horizontal else Monde.RZ, 18.0) or _rng.randf() < 0.18:
						continue
					var proche_porte := false
					for q in Monde.zones():
						var porte: Vector2 = q.porte
						if Vector2(porte.x - x, porte.y - z).length() < 8.0:
							proche_porte = true
					if proche_porte or not _libre(x, z, 0.6):
						continue
					places.append(Vector3(x, Ville.HAUTEUR_TROTTOIR, z))
	# arbres des cours et des îlots
	var essais := 0
	var n := 0
	for a in CoeursIlot.arbres():          # ceux des îlots aménagés comptent dans les soixante : tous sont dessinés, où qu'on regarde
		places.append(Vector3(a.x, 0.0, a.y))
		n += 1
	while n < 60 and essais < 1500:
		essais += 1
		var x := _rng.randf() * 520.0 - 260.0
		var z := _rng.randf() * 520.0 - 260.0
		if _pres(x, Monde.RX, 19.0) or _pres(z, Monde.RZ, 19.0) or not _libre(x, z, 4.0):
			continue
		places.append(Vector3(x, 0.0, z))
		n += 1
	# rues plantées d'une même essence, îlots mêlés
	var par_essence := {}
	for p in places:
		var essence: int = [Arbres.Essence.CHENE, Arbres.Essence.BOULEAU, Arbres.Essence.TILLEUL, Arbres.Essence.SAPIN][_rng.randi() % 4]
		if p.y > 0.01:
			var rue := roundi(p.x / 141.0) * 3 + roundi(p.z / 150.0) * 5 + (1 if _pres(p.z, Monde.RZ, 9.0) else 0)
			essence = [Arbres.Essence.PLATANE, Arbres.Essence.TILLEUL, Arbres.Essence.BOULEAU][posmod(rue, 3)]
		var voulu: Array = CoeursIlot.choix_arbre(Vector2(p.x, p.z)) if p.y < 0.01 else []
		if not voulu.is_empty():
			essence = voulu[0]
		arbres.append([essence, p])
		var e := _rng.randf_range(0.85, 1.15) * (1.0 if voulu.is_empty() else float(voulu[1]))
		if not par_essence.has(essence):
			par_essence[essence] = [[], []]
		par_essence[essence][0].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(e, e * _rng.randf_range(0.92, 1.1), e)), p))
		par_essence[essence][1].append(Arbres.teinte(essence, _rng))
		Outils3D.poteau(_murs, 0.25, 2.6, p + Vector3(0, 1.3, 0))
	# arbres d'alignement des allées, tirés à part : ceux des rues et des pelouses ne bougent pas
	var tirage := RandomNumberGenerator.new()
	tirage.seed = 41
	for m in CoeursIlot.mail() + _bosquets():
		var p := Vector3(m[0], 0.0, m[1])
		var e: float = float(m[3]) * tirage.randf_range(0.92, 1.08)
		arbres.append([m[2], p])
		if not par_essence.has(m[2]):
			par_essence[m[2]] = [[], []]
		par_essence[m[2]][0].append(Transform3D(Basis(Vector3.UP, tirage.randf() * TAU).scaled(Vector3(e, e * tirage.randf_range(0.95, 1.1), e)), p))
		par_essence[m[2]][1].append(Arbres.teinte(m[2], tirage))
		Outils3D.poteau(_murs, 0.18, 2.4, p + Vector3(0, 1.2, 0))
	for essence: int in par_essence:
		var semis := Arbres.semer(self, essence, par_essence[essence][0], par_essence[essence][1], 0.0)[0]          # sans portée : elle se mesurerait depuis le centre de la ville
		semis.name = "Arbres%d" % essence
		_semis.append(SemisVisible.new(semis, par_essence[essence][0], par_essence[essence][1]))


## Bosquets des grandes pelouses au bord de la ville : [x, z, essence, taille], de trois à cinq arbres, loin des rues.
func _bosquets() -> Array[Array]:
	var l: Array[Array] = []
	var tirage := RandomNumberGenerator.new()
	tirage.seed = 58
	var faits := 0
	for essai in 400:
		if faits >= 13:
			break
		var c := Vector2(tirage.randf_range(-272.0, 272.0), tirage.randf_range(-272.0, 272.0))
		if maxf(absf(c.x), absf(c.y)) < 176.0 or _pres(c.x, Monde.RX, 24.0) or _pres(c.y, Monde.RZ, 24.0) or not _libre(c.x, c.y, 9.0) \
				or l.any(func(a: Array) -> bool: return c.distance_to(Vector2(a[0], a[1])) < 42.0):
			continue
		faits += 1
		var essence: int = [Arbres.Essence.CHENE, Arbres.Essence.BOULEAU, Arbres.Essence.SAPIN, Arbres.Essence.TILLEUL][faits % 4]
		for i in tirage.randi_range(3, 5):
			var p := c + Vector2.from_angle(i * 2.4 + tirage.randf()) * (2.0 + i * 1.3)
			l.append([p.x, p.y, essence if tirage.randf() < 0.75 else Arbres.Essence.CHENE, tirage.randf_range(0.7, 1.05)])
	return l


## Masse de feuillage découpée : icosphère subdivisée, sommets déplacés au hasard, facettes à plat, plus sombre dessous
## (ombre propre). Le rayon moyen vaut 1 (mis à l'échelle par instance).
static func maillage_feuillage(graine: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine
	var t := (1.0 + sqrt(5.0)) * 0.5
	var pts: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	# une subdivision (80 facettes)
	var milieux := {}
	var milieu := func(a: int, b: int) -> int:
		var cle := Vector2i(mini(a, b), maxi(a, b))
		if not milieux.has(cle):
			pts.append(((pts[a] + pts[b]) * 0.5))
			milieux[cle] = pts.size() - 1
		return milieux[cle]
	var fines: Array = []
	for f: Array in faces:
		var ab: int = milieu.call(f[0], f[1])
		var bc: int = milieu.call(f[1], f[2])
		var ca: int = milieu.call(f[2], f[0])
		fines.append_array([[f[0], ab, ca], [f[1], bc, ab], [f[2], ca, bc], [ab, bc, ca]])
	for i in pts.size():
		pts[i] = pts[i].normalized() * rng.randf_range(0.78, 1.12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in fines:
		var a: Vector3 = pts[f[0]]
		var b: Vector3 = pts[f[1]]
		var c: Vector3 = pts[f[2]]
		var n := (c - a).cross(b - a).normalized()
		if n.dot(a + b + c) < 0.0:
			n = -n
			var tmp := b
			b = c
			c = tmp
		var y := (a.y + b.y + c.y) / 3.0
		var teinte := lerpf(0.55, 1.08, clampf(y * 0.5 + 0.5, 0.0, 1.0)) * rng.randf_range(0.9, 1.05)
		for p: Vector3 in [a, b, c]:   # face avant : produit vectoriel opposé à la normale (sens horaire)
			st.set_color(Color(teinte, teinte, teinte))
			st.set_normal(n)
			st.add_vertex(p)
	return st.commit()


# ═══════════ Bancs, poubelles, abribus (js/45b) ═══════════

func _bancs_et_abribus() -> void:
	var bancs := [[-52, -8.3, 0.0], [-52, 8.4, PI], [40, -8.3, 0.0], [40, 8.4, PI], [100, 8.4, PI], [-14.5, -8.3, 0.0], [-120, -8.3, 0.0], [14.5, 8.4, PI],
		[-100, 141.7, 0.0], [60, 158.3, PI], [-60, -141.7, 0.0], [100, -158.3, PI], [-141.7, -60, PI * 0.5], [141.7, 70, -PI * 0.5], [8.3, -80, -PI * 0.5], [-8.3, 90, PI * 0.5],
		[-104, 8.4, PI], [-30, -8.3, 0.0], [62, 8.4, PI], [76, -8.3, 0.0], [130, -8.3, 0.0], [-60, 141.7, 0.0], [20, 141.7, 0.0], [110, 158.3, PI], [-110, -158.3, PI], [30, -141.7, 0.0],
		[8.3, 45, -PI * 0.5], [-8.3, -45, PI * 0.5], [8.3, 105, -PI * 0.5], [-8.3, -110, PI * 0.5], [141.7, -50, -PI * 0.5], [-141.7, 60, PI * 0.5]]
	for b: Array in bancs:
		if _libre(b[0], b[1], 0.9):
			trottoir.banc(Vector2(b[0], b[1]), b[2])
	ArretsBus.poser(self, _fixe, trottoir)


## Terrasses des cafés dont la façade donne sur un trottoir (et non sur le cœur d'un îlot).
func _terrasses() -> void:
	terrasses.poser(trottoir, ville.batiments.devantures.poses.filter(func(c: Dictionary) -> bool:
		var en_z := absf(c.n.z) > 0.5
		return _pres(c.pos.z if en_z else c.pos.x, Monde.RZ if en_z else Monde.RX, 14.0)))


# ═══════════ Bouches d'incendie ═══════════

func _bouches_incendie() -> void:
	var rouge := Outils3D.materiau(Color(0.76, 0.16, 0.11), 0.5, 0.2)
	for i in 14:
		var rx: float = Monde.RX[i % 3]
		var rz: float = Monde.RZ[(i * 2 + 1) % 3]
		var sx := -1.0 if _rng.randf() < 0.5 else 1.0
		var sz := -1.0 if _rng.randf() < 0.5 else 1.0
		var p := Vector3(rx + sx * 9.6, Ville.HAUTEUR_TROTTOIR, rz + sz * (12.0 + _rng.randf() * 6.0))
		if not _libre(p.x, p.z, 0.3):
			continue
		Outils3D.cylindre(_fixe, 0.12, 0.7, p + Vector3(0, 0.35, 0), rouge, 8)
		Outils3D.cylindre(_fixe, 0.14, 0.1, p + Vector3(0, 0.72, 0), rouge, 8)
		Outils3D.boite(_fixe, Vector3(0.3, 0.08, 0.08), p + Vector3(0, 0.5, 0), rouge)


# ═══════════ Panneaux de direction (js/45b : un par approche de carrefour, vers les lieux clés) ═══════════

func _panneaux_direction() -> void:
	var bleu := Outils3D.materiau(Color(0.09, 0.33, 0.61), 0.5)
	var blanc := Outils3D.materiau(Color(0.95, 0.95, 0.95), 0.5)
	var gris := Outils3D.materiau(Color(0.42, 0.44, 0.46), 0.5, 0.5)
	for ix in Monde.RX.size():
		for iz in Monde.RZ.size():
			var rx: float = Monde.RX[ix]
			var rz: float = Monde.RZ[iz]
			for dir: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
				var droite := Vector2(-dir.y, dir.x)
				var elements: Array = []
				for id in CLES_DIRECTION:
					var q := Monde.zone(id)
					var porte: Vector2 = q.porte
					var rel := porte - Vector2(rx, rz)
					var f := rel.dot(dir)
					var sd := rel.dot(droite)
					var dist := rel.length()
					if dist < 28.0 or (f < -15.0 and -f > absf(sd)):
						continue
					var genre := ("d" if sd > 0 else "g") if absf(sd) > absf(f) else "t"
					elements.append([dist, q.court, genre])
				if elements.is_empty():
					continue
				elements.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
				var pos := Vector2(rx, rz) - dir * 21.0 + droite * 9.9
				if not _libre(pos.x, pos.y, 1.2):
					continue
				var n := Node3D.new()
				n.position = Vector3(pos.x, Ville.HAUTEUR_TROTTOIR, pos.y)
				n.rotation.y = atan2(-dir.x, -dir.y)
				_fixe.add_child(n)
				Outils3D.cylindre(n, 0.05, 3.1, Vector3(0, 1.55, -0.085), gris, 6)      # derrière le panneau : il barrait les noms
				Outils3D.boite(n, Vector3(2.18, 0.86, 0.03), Vector3(0, 2.55, -0.02), gris)
				Outils3D.boite(n, Vector3(2.1, 0.79, 0.02), Vector3(0, 2.55, 0.005), bleu)
				Outils3D.boite(n, Vector3(1.96, 0.012, 0.01), Vector3(0, 2.83, 0.018), blanc)
				Outils3D.poteau(_murs, 0.15, 3.1, n.position + Vector3(0, 1.55, 0))
				var rue: String = Monde.RUES.ew[iz] if dir.x != 0.0 else Monde.RUES.ns[ix]
				var t_rue := Enseigne.texte(n, rue.to_upper(), Color(0.74, 0.85, 0.96), 0.055, 1.9, 60.0)
				t_rue.position = Vector3(-0.98, 2.9, 0.02)
				t_rue.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
				for k in mini(3, elements.size()):
					var el: Array = elements[k]
					var y := 2.71 - k * 0.2
					_fleche(n, Vector3(-0.88, y, 0.018), el[2], blanc)
					var nom := Enseigne.texte(n, el[1], Color.WHITE, 0.085, 1.15, 60.0)
					nom.position = Vector3(-0.72, y, 0.02)
					nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
					var d := Enseigne.texte(n, "%d m" % int(roundf(float(el[0]) / 10.0) * 10.0), Color(0.81, 0.89, 0.98), 0.065, 0.5, 60.0)
					d.position = Vector3(0.98, y, 0.02)
					d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## Petite flèche blanche (tige et pointe) : « t » tout droit, « g » à gauche, « d » à droite.
func _fleche(parent: Node3D, pos: Vector3, genre: String, mat: Material) -> void:
	var f := Node3D.new()
	f.position = pos
	f.rotation.z = 0.0 if genre == "t" else (PI * 0.5 if genre == "g" else -PI * 0.5)
	parent.add_child(f)
	Outils3D.boite(f, Vector3(0.025, 0.09, 0.006), Vector3(0, -0.02, 0), mat)
	for s: float in [-1.0, 1.0]:
		var p := Outils3D.boite(f, Vector3(0.022, 0.07, 0.006), Vector3(s * 0.018, 0.035, 0), mat)
		p.rotation.z = s * 0.75


## Détail trop fin pour que son ombre se voie : une passe d'ombre de moins par découpe.
static func _sans_ombre(m: MultiMeshInstance3D, nom: String) -> void:
	m.name = nom
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
