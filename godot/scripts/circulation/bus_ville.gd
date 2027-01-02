class_name BusVille
extends Node3D
## Autobus de la ville : deux ou trois à la fois sur une boucle fixe, parcourue en tournant toujours à gauche (à droite, 12 m de bus monteraient sur
## le trottoir). Nœud de Circulation, avancé par Circulation.etape. Chaque bus suit sa voie par l'essieu avant, l'essieu arrière suit ; il obéit aux
## feux, cède en tournant à gauche, freine devant tout obstacle, se range à l'arrêt (les voitures passent à sa gauche) et ne s'immobilise ni dans un
## carrefour ni devant l'entrée d'un garage. Les voitures et la police le voient comme un obstacle (`obstacles()`).
## Un bus : {s (essieu avant, m sur la boucle), v, x, z, ry, L, W, modele, couleur, frein, roule, arret (rang du prochain), t (s restantes à l'arrêt), ouverture (portes, 0 à 1)…}.

const VOIE := Circulation.VOIE
const GARE := Ville.STATIONNEMENT          ## axe du bus à l'arrêt
const RAYON := 10.2                        ## virage de l'essieu avant
const PORTE_A_FAUX := CorpsBus.L * 0.5 - CorpsBus.AV
const EMPATTEMENT := CorpsBus.AV - CorpsBus.AR
const CorpsBus_E := (CorpsBus.L - CorpsBus.W - 0.1) / 4.0      ## écart entre les cinq cercles d'un bus
const VMAX := 11.0
const V_VIRAGE := 5.0
const ACCEL := 1.1
const FREIN := 1.7                         ## freinage ordinaire (m/s²) ; l'urgence reste possible
const DUREE := Vector2(8.0, 12.0)          ## à l'arrêt (s)
const PORTES_S := 1.0                      ## s : ouvrir ou fermer les portes ; il ne part que portes fermées
const PORTEE_SOUFFLE := 20.0               ## m : au-delà, on n'entend pas les portes
const FERMER := 0.4                        ## s restantes où elles se ferment (Habitues retient `t` à 0,6 tant que quelqu'un passe)
## Bus voulus selon la qualité ; aucun la nuit, de 23 h 30 à 5 h 30, ni quand la circulation est coupée.
const PAR_QUALITE := [1, 2, 2, 3]
const SERVICE := Vector2(5.5, 23.5)
const NOMBRES := [[[0, 0.0], [0, 0.0], [3, 500.0]], [[0, 0.0], [1, 40.0], [3, 500.0]], [[1, 28.0], [2, 80.0], [3, 500.0]], [[2, 45.0], [3, 130.0], [3, 500.0]]]
const RECUL := 12.0                        ## m gardés derrière une voiture laissée dans la voie, pour pouvoir la contourner
const LIBRE := 3.2                         ## m, de part et d'autre du milieu d'une porte de garage

## Coins de chaque boucle (milieu des carrefours), dans l'ordre : vers l'est, puis le nord, l'ouest, le sud. Arrêts : ArretsBus (Monde).
const COINS := [[Vector2(-150, 150), Vector2(150, 150), Vector2(150, 0), Vector2(-150, 0)], [Vector2(-150, 0), Vector2(150, 0), Vector2(150, -150), Vector2(-150, -150)]]

## Une boucle : quatre droites et quatre virages à gauche, ses carrefours, ses arrêts.
class Ligne:
	var numero := ""
	var longueur := 0.0
	var morceaux: Array[Dictionary] = []      ## {s, l, p, t} droite, ou {s, l, c, r, t} virage
	var virages: Array[Dictionary] = []       ## ceux des carrefours où l'on tourne
	var carrefours: Array[Dictionary] = []    ## {s (milieu du carrefour), ligne (s du pare-chocs à la ligne d'arrêt), plan, o, k, ax, dir, c}
	var arrets: Array[Dictionary] = []        ## {nom, s (pare-chocs avant à l'arrêt)}
	var entrees: Array[Vector2] = []          ## tronçons à laisser libres (portes de garage)

	func _init(coins: Array, n: String) -> void:
		numero = n
		var s := 0.0
		var ecart := RAYON - VOIE              # le virage finit à 7 m du milieu du carrefour
		for i in 4:
			var a: Vector2 = coins[i]
			var b: Vector2 = coins[(i + 1) % 4]
			var t := (b - a).normalized()
			var d := Vector2(-t.y, t.x)        # droite du cap
			var p := a + t * ecart + d * VOIE
			var l := a.distance_to(b) - 2.0 * ecart
			morceaux.append({"s": s, "l": l, "p": p, "t": t})
			var o := 0 if absf(t.x) > 0.5 else 1
			var axes: Array[float] = Circulation.RX if o == 0 else Circulation.RZ
			var dir := 1 if t.x + t.y > 0.0 else -1
			var ax := (Circulation.RZ if o == 0 else Circulation.RX).find(a.y if o == 0 else a.x)
			for k in 3:                        # carrefours traversés tout droit, puis celui du bout, où l'on tourne
				var le_long: float = (axes[k] - (a.x if o == 0 else a.y)) * dir
				if le_long > 1.0 and le_long < a.distance_to(b) + 1.0:
					carrefours.append({"s": s + le_long - ecart, "ligne": s + le_long - ecart - Circulation.ARRET, "plan": "g" if le_long > a.distance_to(b) - 1.0 else "t",
						"o": o, "k": k, "ax": ax, "dir": dir, "c": axes[k], "coin": a + t * le_long, "t1": t, "t2": Vector2(t.y, -t.x), "passage": -1})
			s += l
			var t2 := Vector2(t.y, -t.x)       # à gauche
			morceaux.append({"s": s, "l": RAYON * PI * 0.5, "c": p + t * l + t2 * RAYON, "r": d, "t": t})
			s += RAYON * PI * 0.5
		longueur = s
		carrefours.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.ligne < y.ligne)
		virages.assign(carrefours.filter(func(k: Dictionary) -> bool: return k.plan == "g"))


	## Point et cap de la voie à l'abscisse s.
	func au(s: float) -> Array:
		s = fposmod(s, longueur)
		for m in morceaux:
			if s < m.s + m.l:
				var e: float = s - m.s
				if m.has("p"):
					return [m.p + m.t * e, m.t]
				var a := e / RAYON
				return [m.c + (m.r * cos(a) + m.t * sin(a)) * RAYON, m.t * cos(a) - m.r * sin(a)]
		return [morceaux[0].p, morceaux[0].t]


	func en_virage(s: float) -> bool:
		s = fposmod(s, longueur)
		for k in range(1, 8, 2):                # une droite, un virage…
			if s < morceaux[k].s:
				return false
			if s < morceaux[k].s + morceaux[k].l:
				return true
		return false


	## Abscisse, sur les lignes droites, du point de la voie en face de p ; −1 s'il est à plus de `portee` ou à gauche de la voie.
	func projeter(p: Vector2, portee: float) -> float:
		for m in morceaux:
			if m.has("p"):
				var rel: Vector2 = p - m.p
				var d: float = rel.dot(Vector2(-m.t.y, m.t.x))
				var e: float = rel.dot(m.t)
				if e > -2.0 and e < m.l + 2.0 and d > -0.5 and d < portee:
					return m.s + e
		return -1.0


	## Écart vers la droite de l'essieu avant, pour se ranger aux arrêts.
	func rangement(s: float) -> float:
		var r := 0.0
		for a in arrets:
			var d := jusqua(s + PORTE_A_FAUX, a.s, true)
			if d > -14.0 and d < 27.0:
				r = maxf(r, smoothstep(27.0, 10.0, d) * smoothstep(-13.0, -1.0, d))
		return r * (GARE - VOIE)


	## De s à `but` en suivant la boucle ; `signe` : −longueur/2…longueur/2, sinon 0…longueur.
	func jusqua(s: float, but: float, signe := false) -> float:
		var d := fposmod(but - s, longueur)
		return d - longueur if signe and d > longueur * 0.5 else d


var circ: Circulation
var bus: Array[Dictionary] = []
var lignes: Array[Ligne] = []
var impose := -1                           ## essais : nombre de bus voulus
var lots: LotsVrais
var _corps: Array[CorpsBusVille] = []
var _panneaux: Array[Node3D] = []
var _clignotants: MultiMeshInstance3D
var _souffle: AudioStreamPlayer3D           ## un seul pour tous les bus : celui dont les portes bougent près de l'oreille
var _rng := RandomNumberGenerator.new()
var _pret := false
var _premier := true


class CorpsBusVille extends CorpsVoitureVille:
	var bus: Dictionary

	func choc_voiture(p: PhysiqueVoiture, n: Vector3, contact: Vector3, centre: Vector3) -> float:
		return circulation.choc_avec(bus, p, n, contact, centre)


func _init(c: Circulation) -> void:
	circ = c
	name = "Bus"
	_rng.seed = 12
	for i in COINS.size():
		lignes.append(Ligne.new(COINS[i], ArretsBus.LIGNES[i].numero))


# ═══════════ Vie des bus ═══════════

func _preparer() -> void:
	_pret = true
	for a in ArretsBus.ARRETS:
		var g := lignes[a.ligne]
		var s := g.projeter(Vector2(a.x, a.z), 8.0)
		if s >= 0.0:
			g.arrets.append({"nom": a.nom, "s": s})
	for g in lignes:
		for k in g.carrefours:                 # passage piétons à la sortie de chaque virage
			if k.plan == "g":
				for i in circ.aretes.size():
					var e := circ.aretes[i]
					var n: Dictionary = circ.noeuds[e.a]
					if e.genre == "c" and (Vector2(n.x + e.ux * e.len * 0.5, n.z + e.uz * e.len * 0.5) - (k.coin + k.t2 * Circulation.TROTTOIR)).length() < 1.0:
						k.passage = i
		g.arrets.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.s < y.s)
		if circ.jeu == null or circ.jeu.ville == null:
			continue
		for q: Garage in circ.jeu.ville.garages.values() + [circ.jeu.garage]:
			for u in q.portes_u:
				var p := q.W(u, 0.0)
				var s := g.projeter(Vector2(p.x, p.z), 40.0)
				if s >= 0.0:
					g.entrees.append(Vector2(s - LIBRE, s + LIBRE))


func voulus() -> int:
	if impose >= 0:
		return impose
	var h := fmod(Partie.minute / 60.0, 24.0)
	if circ._voulu_v <= 0 or h < SERVICE.x or h > SERVICE.y:
		return 0
	return PAR_QUALITE[circ.qualite]


func obstacles() -> Array[Dictionary]:
	return bus


func vider() -> void:
	while not bus.is_empty():
		_retirer(bus[0])
	_premier = true


func _retirer(b: Dictionary) -> void:
	bus.erase(b)
	(b.corps_solide as CorpsBusVille).bus = {}
	(b.corps_solide as CorpsBusVille).collision_layer = 0
	b.clear()
	circ.regrouper()


## Pose un bus, l'essieu avant à l'abscisse s.
func poser(rang: int, s: float) -> Dictionary:
	if not _pret:
		_preparer()
	var libre: CorpsBusVille = null
	for c in _corps:
		if c.bus.is_empty():
			libre = c
	if libre == null:
		libre = CorpsBusVille.new()
		libre.name = "CorpsBus%d" % _corps.size()
		libre.circulation = circ
		((libre.get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(CorpsBus.W, 2.7, CorpsBus.L)
		(libre.get_child(0) as CollisionShape3D).position = Vector3(0, 1.6, 0)
		add_child(libre)
		_corps.append(libre)
	var g := lignes[rang]
	var b := {"ligne": g, "s": fposmod(s, g.longueur), "v": 0.0, "L": CorpsBus.L, "W": CorpsBus.W, "roule": 0.0, "frein": false, "depasse": false, "etat": "bus", "lo": VOIE,
		"modele": {"id": "bus", "masse": 14000.0, "H": CorpsBus.H}, "couleur": (ArretsBus.LIGNES[rang].couleur as Color).srgb_to_linear(), "lourd": true, "a_l_arret": false, "ouverture": 0.0, "ouvre": false, "decale": 0.0, "decale_reste": 0.0, "decale_voulu": 0.0,
		"t": 0.0, "attente": 0.0, "servi": -1, "i": 1000 + bus.size(), "corps": 0, "attend": false, "immobile": 0.0, "pourquoi": "", "cligne": 0, "patience": 0.0, "tourne": {}, "tourne_d": 1.0, "contourne": false, "pente": 0.14, "klaxon_t": 0.0, "engage": false}
	var q := g.au(b.s - EMPATTEMENT)
	b.ar = q[0] + Vector2(-q[1].y, q[1].x) * g.rangement(b.s - EMPATTEMENT)
	b.corps_solide = libre
	libre.bus = b
	_placer(b)
	bus.append(b)
	circ.regrouper()
	return b


func _placer(b: Dictionary) -> void:
	var g: Ligne = b.ligne
	# le carrefour où il tourne, et où il en est de sa ligne d'arrêt : lu par chaque voiture et chaque piéton qui s'en approche
	b.tourne_d = 1.0
	for k in g.virages:
		var d := g.jusqua(b.s + PORTE_A_FAUX, k.ligne, true)
		if d < 0.0 and d > -36.0:
			b.tourne = k
			b.tourne_d = d
	var q := g.au(b.s)
	b.lo = VOIE + g.rangement(b.s) - b.decale
	var av: Vector2 = q[0] + Vector2(-q[1].y, q[1].x) * (b.lo - VOIE)
	var t := (av - (b.ar as Vector2)).normalized()
	b.ar = av - t * EMPATTEMENT
	b.x = av.x - t.x * CorpsBus.AV
	b.z = av.y - t.y * CorpsBus.AV
	b.ry = atan2(t.x, t.y)
	var c: CorpsBusVille = b.corps_solide
	var pres := Vector2(b.x - circ._joueur.x, b.z - circ._joueur.z).length() < 120.0
	c.collision_layer = Outils3D.COUCHE_VOITURES if pres else 0
	c.global_transform = Transform3D(Basis(Vector3.UP, b.ry), Vector3(b.x, 0, b.z))


func _reconcilier() -> void:
	var n := voulus()
	for b: Dictionary in bus.duplicate():
		if bus.size() > n and (impose >= 0 or _premier or circ._hors_de_vue(b.x, b.z)):
			_retirer(b)
	if bus.size() < n:
		# sur la ligne la moins servie, à mi-chemin du plus grand intervalle entre deux bus
		var rang := 0
		var parts := lignes.map(func(g: Ligne) -> int: return bus.filter(func(b: Dictionary) -> bool: return b.ligne == g).size())
		for i in parts.size():
			if parts[i] < parts[rang]:
				rang = i
		var g := lignes[rang]
		var s := 60.0
		var autre: Array = bus.filter(func(b: Dictionary) -> bool: return b.ligne == g)
		if not autre.is_empty():
			s = autre[0].s + g.longueur * 0.5
		for essai in 30:
			var q := g.au(s - 3.0)
			var p: Vector2 = q[0]
			if not g.en_virage(s) and not g.en_virage(s - 14.0) and not g.carrefours.any(func(k: Dictionary) -> bool: return absf(g.jusqua(s, k.s, true)) < 26.0) \
					and (_premier or circ._hors_de_vue(p.x, p.y)) and circ.bande_libre(p - q[1] * 9.0, q[1], 18.0, 1.6, {}):
				poser(rang, s)
				break
			s += 23.0
	if bus.size() >= n:
		_premier = false


func etape(dt: float) -> void:
	if not _pret:
		_preparer()
	_reconcilier()
	for b: Dictionary in bus.duplicate():
		_avancer(b, dt)
		if b.immobile > 45.0 and circ._hors_de_vue(b.x, b.z):      # rue barrée : un autre le remplace ailleurs, hors de vue
			_retirer(b)


# ═══════════ Conduite ═══════════

## Vitesse d'où l'on s'arrête en douceur en d mètres.
static func _pour(d: float) -> float:
	return sqrt(2.0 * FREIN * maxf(0.0, d))


## Recule un point d'immobilisation (pare-chocs) tant que le bus y boucherait une entrée de garage encore devant lui.
func _sans_boucher(g: Ligne, nez: float, d: float) -> float:
	for essai in g.entrees.size():
		var change := false
		for e in g.entrees:
			var debut := g.jusqua(nez, e.x, true)
			if debut > 0.0 and debut < d and debut + (e.y - e.x) > d - CorpsBus.L:
				d = debut - 0.5
				change = true
		if not change:
			break
	return d


## Le pare-chocs à cette abscisse, le bus couvrirait-il une entrée de garage ?
func _bouche(g: Ligne, nez: float) -> bool:
	return g.entrees.any(func(e: Vector2) -> bool: return g.jusqua(nez, e.x, true) < 0.0 and g.jusqua(nez, e.y, true) > -CorpsBus.L)


func _avancer(b: Dictionary, dt: float) -> void:
	var g: Ligne = b.ligne
	var nez: float = b.s + PORTE_A_FAUX
	var virage := g.en_virage(b.s) or g.en_virage(b.s - EMPATTEMENT)
	var lim := V_VIRAGE if virage else VMAX
	var pourquoi := ""
	b.cligne = 0
	# arrêt
	var suivant := {}
	for i in g.arrets.size():
		var d := g.jusqua(nez, g.arrets[i].s, true)
		if i != b.servi and d > -1.0 and (suivant.is_empty() or d < suivant.d):
			suivant = {"d": d, "i": i}
	if not suivant.is_empty() and suivant.d < 60.0:
		lim = minf(lim, maxf(_pour(suivant.d - 0.05), 0.25 if suivant.d > 0.1 else 0.0))
		if suivant.d < 40.0:
			b.cligne = -1
		if suivant.d < 0.12 and b.v < 0.3:
			b.servi = suivant.i
			b.t = _rng.randf_range(DUREE.x, DUREE.y)
			b.patience = 0.0
			b.a_l_arret = true
			b.v = 0.0
	if b.a_l_arret:
		lim = 0.0
		b.t -= dt
		b.cligne = -1 if b.t > 1.5 else 1
		var ouvre: bool = b.t > FERMER
		if ouvre != b.ouvre:
			b.ouvre = ouvre
			_souffler(b, "porte_bus_ouvre" if ouvre else "porte_bus_ferme")
		b.ouverture = move_toward(b.ouverture, 1.0 if ouvre else 0.0, dt / PORTES_S)
		if b.t <= 0.0 and b.ouverture <= 0.0:
			b.patience += dt
			if _voie_libre_derriere(b, 30.0) or b.patience > 6.0 and _voie_libre_derriere(b, 11.0):      # on finit toujours par le laisser sortir
				b.a_l_arret = false
				b.sortie = 14.0
	elif float(b.get("sortie", 0.0)) > 0.0:
		b.sortie -= b.v * dt
		b.cligne = 1
		if b.lo > VOIE + 1.7 and not _voie_libre_derriere(b, 7.5):      # une voiture à sa hauteur finit de passer
			lim = 0.0
			pourquoi = "voiture"
	# virage : ralentir avant
	for m in g.morceaux:
		if m.has("c"):
			var d := g.jusqua(b.s, m.s)
			if d < 50.0:
				lim = minf(lim, sqrt(V_VIRAGE * V_VIRAGE + 2.0 * 1.3 * d))
				if d < 32.0:
					b.cligne = 1
	if virage:
		b.cligne = 1
	# feux et carrefours
	for k in g.carrefours:
		var d := g.jusqua(nez, k.ligne, true)
		if d < -1.2 or d > 70.0:
			continue
		var st := circ.feux.etat(k.o)
		var passe: bool = st == FeuxVille.VERT or st == FeuxVille.ORANGE and (b.v * b.v / (2.0 * 4.0) > d or d < 1.5 and k.plan == "g")
		if passe and d < 26.0:
			b.merge({"o": k.o, "ax": k.ax, "dir": k.dir, "plan": k.plan}, true)
			var nx := {"k": k.k, "c": k.c, "dd": Circulation.ARRET + d + CorpsBus.L * 0.5}
			if not _sortie_libre(b, k) or circ._carrefour_occupe(b, nx) or k.plan == "g" and (circ._conflit_gauche(b, nx) or _passage_pris(k)):
				passe = false
				pourquoi = "priorite"
		if not passe:
			lim = minf(lim, _pour(_sans_boucher(g, nez, d) - 0.3))
			if pourquoi == "":
				pourquoi = "feu"
		break
	# obstacles : tout droit, ceux que voient les voitures ; en virage, ceux qui sont sur la trajectoire
	var h: Vector2 = g.au(b.s)[1] if b.contourne and not virage else Vector2(sin(b.ry), cos(b.ry))
	var ob := _sur_le_virage(b) if virage else circ._obstacle(b, h.x, h.y, false)
	if ob.vs < 1e8:
		var q: Array = ob.qui
		var vs: float = ob.vs
		if vs < lim:
			lim = vs
			pourquoi = ["voiture", "pieton", "joueur", "joueur-voiture"][q[5]]
	# la file est arrêtée, ou s'arrêterait là : pas devant une porte
	var porte := false
	if not virage:
		for e in g.entrees:
			if g.jusqua(nez, e.x) < 45.0:
				porte = true
				break
	if porte:
		var bout := maxf(3.0, _bout_de_file(b, h))      # dans une file qui avance au pas, il suit de plus près : on regarde quand même trois mètres devant
		var avant_porte := _sans_boucher(g, nez, bout)
		# engagé trop vite pour s'arrêter avant, ou déjà sur une porte qu'il boucherait encore : il passe
		if avant_porte < bout and b.v * b.v / 7.0 <= avant_porte + 0.5 and _pour(avant_porte) < lim and not _bouche(g, nez + avant_porte):
			lim = _pour(avant_porte)
			pourquoi = "voiture"
	# une voiture garée déborde un peu sur sa voie : il se décale à gauche, sans s'arrêter, jusqu'à ce que l'arrière l'ait passée
	var voulu: float = ob.get("decale", 0.0)
	if voulu > 0.0:
		b.decale_reste = CorpsBus.L + 3.0
		b.decale_voulu = maxf(voulu, b.decale)
	else:
		b.decale_reste = maxf(0.0, b.decale_reste - b.v * dt)
		if b.decale_reste <= 0.0:
			b.contourne = false
	if b.contourne:
		lim = minf(lim, 5.0 if b.pente < 0.2 or b.decale > b.decale_voulu - 0.02 else 2.0)
	b.decale = move_toward(b.decale, b.decale_voulu if b.decale_reste > 0.0 else 0.0, (b.pente if b.contourne else 0.14) * b.v * dt)
	b.attente = maxf(0.0, b.attente - dt)
	if b.attente > 0.0:
		lim = 0.0
	var avant: float = b.v
	b.v = minf(lim, b.v + ACCEL * dt) if b.v < lim else maxf(lim, b.v - 7.0 * dt)
	if pourquoi == "joueur":
		b.v = minf(b.v, circ._avant_le_joueur(b, h, ob.qui))
	if b.v < 0.03 and lim < 0.03:
		b.v = 0.0
	b.frein = (avant - b.v) / maxf(dt, 0.001) > 0.5 or b.v < 0.3 and lim < 0.5
	b.pourquoi = pourquoi
	b.immobile = b.immobile + dt if b.v < 0.2 and not b.a_l_arret and pourquoi != "feu" else 0.0
	if b.immobile > 6.0 and pourquoi in ["joueur", "joueur-voiture", "pieton"]:
		b.klaxon_t -= dt
		if b.klaxon_t <= 0.0:
			b.klaxon_t = 7.0
			circ._klaxonner(b.x, b.z, false)
	b.s = fposmod(b.s + b.v * dt, g.longueur)
	b.roule += b.v * dt / 0.48
	if b.v > 0.0 or avant > 0.0:
		_placer(b)
	if b.servi >= 0 and g.jusqua(nez, g.arrets[b.servi].s, true) < -20.0:
		b.servi = -1


## Air comprimé des portes, au milieu du flanc droit.
func _souffler(b: Dictionary, nom: String) -> void:
	var p := Vector3(b.x - 1.3 * cos(b.ry), 1.6, b.z + 1.3 * sin(b.ry))
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var wav := Ambiance.son(nom)
	if cam == null or wav == null or cam.global_position.distance_to(p) > PORTEE_SOUFFLE:
		return
	if _souffle == null:
		_souffle = AudioStreamPlayer3D.new()
		_souffle.name = "Souffle"
		_souffle.unit_size = 4.0
		_souffle.max_distance = PORTEE_SOUFFLE
		_souffle.volume_db = -6.0
		_souffle.max_db = -4.0
		_souffle.bus = &"AmbianceExterieur" if AudioServer.get_bus_index("AmbianceExterieur") >= 0 else &"Master"
		add_child(_souffle)
	_souffle.global_position = p
	_souffle.stream = wav
	_souffle.play()


## Seize mètres libres dans sa voie à la sortie du carrefour (Circulation._sortie_libre regarde un cercle : pour douze mètres, il déborderait sur la voie d'en face).
func _sortie_libre(b: Dictionary, k: Dictionary) -> bool:
	var d: Vector2 = k.t1 if k.plan == "t" else k.t2
	var droite := Vector2(-d.y, d.x)
	var p: Vector2 = k.coin + d * 14.0 + droite * VOIE
	for i: int in circ._cercles_pres(p.x, p.y, 12.0):
		var q: Array = circ._cercles[i]
		if q[5] in [1, 2] or is_same(q[6], b) or Vector2(q[3], q[4]).dot(d) > 6.0:
			continue
		var rel := Vector2(q[0], q[1]) - p
		if absf(rel.dot(d)) < 9.0 + q[2] and absf(rel.dot(droite)) < CorpsBus.W * 0.5 + q[2]:
			return false
	return true


## Des piétons sont-ils encore sur le passage à la sortie du virage, ou vont-ils s'y trouver ? Il les attend à la ligne, jamais dans le carrefour.
func _passage_pris(k: Dictionary) -> bool:
	var droite := Vector2(-k.t2.y, k.t2.x)
	for p in circ.pietons:
		if p.on and (p.e == k.passage and p.etat == "marche" or p.suite == k.passage):
			var sens := signf(Vector2(p.ux, p.uz).dot(droite)) if p.e == k.passage else 0.0
			var x := Vector2(p.x - k.coin.x, p.z - k.coin.y).dot(droite) - VOIE
			if sens == 0.0 or (x + sens * p.vit * 3.0) * sens < 2.2:
				return true
	return false


## Un bus (autre que `sauf`) a-t-il passé sa ligne pour tourner au carrefour de centre C, sans en être sorti ?
func tourne_au(C: Vector2, sauf: Dictionary) -> bool:
	for b in bus:
		if b.tourne_d < -0.2 and b.tourne_d > -32.0 and b.tourne.coin == C and not is_same(b, sauf):
			return true
	return false


## Un bus a-t-il commencé à tourner vers ce passage piétons ? Les piétons au bord le laissent passer.
func tourne_vers(arete: int) -> bool:
	for b in bus:
		if b.tourne_d < 0.0 and b.tourne_d > -36.0 and b.tourne.passage == arete:
			return true
	return false


## Où le pare-chocs s'arrêterait (m devant lui) si toute la file freinait maintenant : du véhicule le plus loin au plus proche, chacun derrière le
## suivant, et derrière la ligne si le feu n'est pas vert.
func _bout_de_file(b: Dictionary, h: Vector2) -> float:
	var file := []
	var c := h.orthogonal()
	for liste: Array in [circ.voitures, circ._gros]:
		for q: Dictionary in liste:
			var dx: float = q.x - b.x
			var dz: float = q.z - b.z
			var f := dx * h.x + dz * h.y
			if f > 0.0 and f < 150.0 and absf(dx * c.x + dz * c.y) < 2.0 and q.get("on", true) and not is_same(q, b):
				file.append([f, q])
	file.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var g: Ligne = b.ligne
	var limite := INF
	for k in g.carrefours:
		var d := g.jusqua(b.s + PORTE_A_FAUX, k.ligne, true)
		if d > 0.0 and d < 150.0 and circ.feux.etat(k.o) != FeuxVille.VERT:
			limite = minf(limite, d + CorpsBus.L * 0.5)
	for e: Array in file:
		var q: Dictionary = e[1]
		var v: float = q.v
		limite = minf(e[0] + q.L * 0.5 + v * v / 10.0, limite if limite > e[0] else INF) - q.L - 2.4
	return limite - CorpsBus.L * 0.5


## Écart vers la gauche (m) pour passer une voiture laissée dans la voie, à `ecart` mètres du pare-chocs ; 0 s'il ne peut pas. Décidé une fois, avant de
## commencer, puis tenu. Au-delà de 2,8 m il mord sur la voie d'en face : il faut qu'elle soit libre.
func contourner(b: Dictionary, q: Array, ecart: float) -> float:
	var g: Ligne = b.ligne
	if b.a_l_arret or b.lo > VOIE + 0.5 or g.en_virage(b.s):
		return 0.0
	var voie := g.au(b.s)
	var place: float = CorpsBus.W * 0.5 + q[2] + 0.3 - Vector2(q[0] - voie[0].x, q[1] - voie[0].y).dot(Vector2(-voie[1].y, voie[1].x))
	if place < 0.7 or place > 4.2:                 # moins : simple voiture garée qui déborde (Circulation._obstacle)
		return 0.0
	if not b.contourne or place > b.decale_voulu + 0.1:
		b.pente = 0.14 if b.v > 3.0 else 0.5
		if place > (ecart - 0.5) * b.pente or place > 2.8 and not circ.bande_libre(voie[0] + voie[1] * 8.0 + Vector2(voie[1].y, -voie[1].x) * 2.0 * VOIE, voie[1], 55.0, 1.2, b):
			return 0.0
		b.contourne = true
	return place


## La voiture c peut-elle longer ce bus, rangé sur le côté ? Oui s'il est à l'arrêt ; s'il repart, seulement si elle est déjà à sa hauteur.
static func se_longe(b: Dictionary, c: Dictionary) -> bool:
	return b.a_l_arret or b.lo > VOIE + 1.7 and (c.x - b.x) * sin(b.ry) + (c.z - b.z) * cos(b.ry) > -(CorpsBus.L + c.L) * 0.5


## Une voiture arrive-t-elle dans la file, derrière le bus rangé qui veut repartir ?
func _voie_libre_derriere(b: Dictionary, portee: float) -> bool:
	var h := Vector2(sin(b.ry), cos(b.ry))
	for k: int in circ._cercles_pres(b.x - h.x * 12.0, b.z - h.y * 12.0, 26.0):
		var q: Array = circ._cercles[k]
		if q[5] in [1, 2] or is_same(q[6], b):
			continue
		var rel := Vector2(q[0] - b.x, q[1] - b.z)
		var f := rel.dot(h)
		var gauche := rel.dot(Vector2(h.y, -h.x))
		if gauche > 0.6 and gauche < 4.2 and f > -portee - (maxf(0.0, Vector2(q[3], q[4]).dot(h)) if portee > 8.0 else 0.0) and f < 9.0 and (Vector2(q[3], q[4]).dot(h) > 0.5 or f > -7.5):
			return false
	return true


## Obstacle sur les 16 m de trajectoire devant le pare-chocs, même forme que Circulation._obstacle.
func _sur_le_virage(b: Dictionary) -> Dictionary:
	var r := {"vs": 1e9, "qui": null}
	var q0: Array = b.ligne.au(b.s + 9.0)
	var pres := circ._cercles_pres(q0[0].x, q0[0].y, 14.0)
	for pas in 11:
		var d := 0.6 + 1.5 * pas
		var p: Vector2 = b.ligne.au(b.s + PORTE_A_FAUX + d)[0]
		for k: int in pres:
			var q: Array = circ._cercles[k]
			if not is_same(q[6], b) and p.distance_to(Vector2(q[0], q[1])) < CorpsBus.W * 0.5 + q[2] + 0.2:
				return {"vs": _pour(d - 2.0), "qui": q}
	return r


# ═══════════ Dessin ═══════════

func construire_rendu(materiau: Material, mat_roue: Material) -> void:
	lots = LotsVrais.new(self, materiau, mat_roue, true, true)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = LotsVrais.SHADER_HALO
	mat.set_shader_parameter("nuit", 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var carre := QuadMesh.new()
	carre.size = Vector2(2, 2)
	mm.mesh = carre
	mm.instance_count = 6
	mm.visible_instance_count = 0
	_clignotants = MultiMeshInstance3D.new()
	_clignotants.name = "Clignotants"
	_clignotants.multimesh = mm
	_clignotants.material_override = mat
	_clignotants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clignotants.custom_aabb = AABB(Vector3(-400, -10, -400), Vector3(800, 40, 800))
	add_child(_clignotants)
	for i in 3:
		var n := Node3D.new()
		n.name = "Girouette%d" % i
		for q: Array in [[Vector3(0, 2.63, 5.935), 0.0, 0.0029], [Vector3(0, 2.6, -5.99), PI, 0.0032]]:
			var l := Label3D.new()
			l.font_size = 64
			l.pixel_size = q[2]
			l.outline_size = 0
			l.modulate = Color(1.0, 0.62, 0.12)
			l.shaded = false
			l.position = q[0]
			l.rotation = Vector3(-0.07 if q[1] == 0.0 else 0.0, q[1], 0)
			l.visibility_range_end = 70.0
			n.add_child(l)
		add_child(n)
		_panneaux.append(n)


## Appelé par Circulation à chaque image ; complète `vues` ([distance, bus]) pour les ombres.
func ecrire(cam: Camera3D, qualite: int, vues: Array) -> void:
	var proches := []
	var oeil := cam.global_position if cam else circ._joueur
	for b in bus:
		var p := Vector3(b.x, 1.4, b.z)
		if CorpsVille.pret("bus") and (cam == null or GareesRegions.dans(cam.get_frustum(), p, 6.6)):
			var d := p.distance_to(oeil)
			proches.append([d, b])
			vues.append([d, b])
	lots.ecrire(proches, NOMBRES[qualite])
	var n := 0
	var allume := fmod(circ.temps, 0.8) < 0.45
	for i in _panneaux.size():
		var vu := i < bus.size() and proches.any(func(q: Array) -> bool: return is_same(q[1], bus[i]))
		_panneaux[i].visible = vu
		if not vu:
			continue
		var b := bus[i]
		var pose := Transform3D(Basis(Vector3.UP, b.ry), Vector3(b.x, 0, b.z))
		_panneaux[i].global_transform = pose
		var texte := destination(b)
		for l: Label3D in _panneaux[i].get_children():
			var t := texte if l.position.z > 0.0 else (b.ligne as Ligne).numero
			if l.text != t:
				l.text = t
				l.pixel_size = minf(0.0029, 1.75 / maxf(1.0, 36.0 * t.length())) if l.position.z > 0.0 else 0.0032
		if b.cligne != 0 and allume:
			for z: float in [1.0, -1.0]:
				_clignotants.multimesh.set_instance_transform(n, pose * Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3(b.cligne * (1.13 if z > 0.0 else 1.08), 0.75 if z > 0.0 else 1.19, z * 6.0)))
				_clignotants.multimesh.set_instance_custom_data(n, Color(1.6, 0.6, 0.05, 0.22))
				n += 1
	_clignotants.multimesh.visible_instance_count = n
	_clignotants.visible = n > 0


## « 1 · Esplanade » : la ligne et l'arrêt où il va.
func destination(b: Dictionary) -> String:
	var g: Ligne = b.ligne
	var mieux := ""
	var loin := INF
	for i in g.arrets.size():
		var d := g.jusqua(b.s + PORTE_A_FAUX, g.arrets[i].s)
		if i != b.servi and d < loin:
			loin = d
			mieux = g.arrets[i].nom
	return "%s · %s" % [g.numero, mieux]
