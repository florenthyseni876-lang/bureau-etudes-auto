class_name HabitacleVoiture
extends RefCounted
## Habitacle et compartiment moteur d'un modèle (js/44 buildGeo « intérieur » et repères d'ancrage, js/44h pour la place
## des sièges et du pédalier). Tout est coloré par sommet (un seul appel de rendu) ; les pièces animées (volant, aiguilles,
## bouchons, filtres, jauge) sont créées à part par la carrosserie, aux positions rendues ici.

const TISSU := Color(0.2, 0.21, 0.24)
const TISSU_CLAIR := Color(0.32, 0.33, 0.37)
const PLANCHE := Color(0.13, 0.13, 0.14)
const NOIR := Color(0.06, 0.06, 0.065)
const GARNITURE := Color(0.24, 0.24, 0.25)
const CIEL := Color(0.62, 0.6, 0.56)
const MOQUETTE := Color(0.08, 0.08, 0.09)
const ALU := Color(0.6, 0.62, 0.65)


static func _boite(g: GeoVoiture, col: Color, w: float, h: float, d: float, pos: Vector3, rot := Vector3.ZERO) -> void:
	g.ajouter(GeoVoiture.bxg(w, h, d, pos, rot).colorer(col))


## Barre de section w × h entre deux points.
static func _barre(g: GeoVoiture, col: Color, a: Vector3, b: Vector3, w: float, h: float) -> void:
	g.ajouter(GeoVoiture.boite(w, maxf(a.distance_to(b), 0.01), h).aligner((a + b) * 0.5, b - a).colorer(col))


## Intérieur : renvoie {geo, z_siege, sx, sy, tableau_y, volant (position), oeil (yeux du conducteur), compteurs (centre)}.
static func interieur(S: FormeCaisse) -> Dictionary:
	var g := GeoVoiture.new()
	var car := S.car
	var hw := S.hw
	var W := S.W
	var zc := S.zc
	var hb := S.hb
	var body := str(car.get("body", ""))
	var z_seat := zc - (0.86 if str(car.get("loc", "front")) == "front" else 0.55) - (0.35 if body == "mid" else 0.0)
	var sx := 0.36
	# sièges plus bas dans une voiture basse : l'appui-tête reste sous le toit (Natsu, Sechs…)
	# et plus hauts quand la ceinture de caisse est haute (SUV, utilitaires) : sinon on ne les voit pas du dehors
	var sy := clampf(minf(maxf(0.4, hb - 0.5), S.roof_y(z_seat - 0.31) - 0.07 - 0.76), 0.22, 0.7)
	for x: float in [sx, -sx]:
		_boite(g, TISSU, 0.5, 0.13, 0.5, Vector3(x, sy, z_seat))
		_boite(g, TISSU, 0.5, 0.55, 0.12, Vector3(x, sy + 0.33, z_seat - 0.27), Vector3(-0.18, 0, 0))
		for jx: float in [0.22, -0.22]:
			_boite(g, TISSU_CLAIR, 0.07, 0.45, 0.15, Vector3(x + jx, sy + 0.32, z_seat - 0.25), Vector3(-0.18, 0, 0))
		_boite(g, TISSU, 0.22, 0.14, 0.09, Vector3(x, sy + 0.68, z_seat - 0.31), Vector3(-0.18, 0, 0))
	if int(car.get("doors", 5)) > 2 and body != "mid" and body != "rear":
		var banquette := minf(1.2, hw * 1.02)   # entre les passages de roue
		_boite(g, TISSU, banquette, 0.13, 0.5, Vector3(0, sy, z_seat - 0.86))
		_boite(g, TISSU, banquette, 0.5, 0.12, Vector3(0, sy + 0.3, z_seat - 1.12), Vector3(-0.18, 0, 0))
	# la planche de bord reste sous le bas du pare-brise, même très couché (sinon elle perçait devant)
	var dash_y := minf(hb - 0.12, S.dessus_y(S.gz(zc - 0.015), W / 2.0 - 0.2) - 0.17)
	var z_dash := zc - 0.36
	# cabine avancée : la planche tient entre les passages de roue avant
	var l_dash := W - 0.34 if zc - 0.05 < S.afz - S.arch_r(S.tF.rt) or dash_y - 0.1 > float(S.tF.rt) + S.arch_r(S.tF.rt) else hw * 1.04
	_boite(g, PLANCHE, l_dash, 0.2, 0.3, Vector3(0, dash_y, zc - 0.2))
	_boite(g, NOIR, l_dash - 0.02, 0.04, 0.34, Vector3(0, dash_y + 0.11, zc - 0.18), Vector3(-0.1, 0, 0))
	_boite(g, PLANCHE, 0.26, 0.22, 0.5, Vector3(0, sy + 0.1, z_seat + 0.2))   # console
	_boite(g, MOQUETTE, W * 0.51, 0.02, maxf(1.0, zc - S.zrb - 0.6), Vector3(0, 0.27, (zc + S.zrb) / 2.0 - 0.1))
	# combiné (visière), aérateurs, autoradio, commodo, levier de vitesses, frein à main
	_boite(g, NOIR, 0.4, 0.12, 0.14, Vector3(sx, dash_y + 0.13, zc - 0.4))
	for k: float in [-0.5, -0.2, 0.2, 0.5]:
		_boite(g, NOIR, 0.1, 0.04, 0.02, Vector3(k * hw, dash_y + 0.07, z_dash))
	_boite(g, NOIR, 0.24, 0.13, 0.03, Vector3(0, dash_y - 0.03, z_dash - 0.005))
	_boite(g, Color(0.2, 0.32, 0.45), 0.22, 0.11, 0.004, Vector3(0, dash_y - 0.03, z_dash - 0.022))
	_boite(g, NOIR, 0.18, 0.06, 0.03, Vector3(0, dash_y - 0.13, z_dash - 0.005))
	_boite(g, NOIR, 0.06, 0.03, 0.1, Vector3(sx + 0.14, dash_y + 0.12, zc - 0.58))
	_barre(g, NOIR, Vector3(sx, dash_y + 0.08, zc - 0.62), Vector3(sx, dash_y - 0.02, zc - 0.45), 0.05, 0.05)
	_barre(g, ALU, Vector3(0, sy + 0.2, z_seat + 0.3), Vector3(0, sy + 0.4, z_seat + 0.28), 0.025, 0.025)
	_boite(g, NOIR, 0.05, 0.05, 0.05, Vector3(0, sy + 0.43, z_seat + 0.28))
	_barre(g, NOIR, Vector3(0, sy + 0.2, z_seat + 0.02), Vector3(0, sy + 0.28, z_seat - 0.2), 0.02, 0.03)
	# ciel de toit, pédales (accélérateur, embrayage, frein)
	_boite(g, CIEL, W - 0.4, 0.012, maxf(0.4, S.zRr - S.zRf - 0.2), Vector3(0, S.H - 0.1, (S.zRf + S.zRr) / 2.0))
	var pz := z_seat + 0.42
	_boite(g, NOIR, 0.06, 0.14, 0.02, Vector3(sx - 0.14, 0.3, pz), Vector3(-0.5, 0, 0))
	_boite(g, NOIR, 0.08, 0.14, 0.02, Vector3(sx + 0.14, 0.3, pz + 0.02), Vector3(-0.5, 0, 0))
	_boite(g, NOIR, 0.085, 0.05, 0.02, Vector3(sx, 0.32, pz + 0.04), Vector3(-0.5, 0, 0))
	# contre-portes, accoudoirs, ceintures
	var r := S.reperes
	var dz0 := minf(float(r.dz0), S.afz - S.arch_r(S.tF.rt) - 0.03)   # cabine avancée : la porte empiète sur le passage de roue
	var d_rear: float = r.d_rear
	var sur_aile := func(z: float) -> float:   # dessus du passage de roue, un pas de nappe avant et après compris
		var y := 0.0
		for a: Array in S.roues:
			var R := S.arch_r(a[1]) + 0.03
			var d := maxf(0.0, absf(z - float(a[0])) - absf(dz0 - d_rear) / 8.0)
			if d < R:
				y = maxf(y, float(a[1]) + sqrt(R * R - d * d))
		return minf(y, hb - 0.12)
	for sg: float in [-1.0, 1.0]:
		var zm := (dz0 + d_rear) / 2.0
		# contre-porte : nappe qui suit le creux du flanc, 4 cm en deçà de la tôle
		var y_bas := (float(r.sill) + hb) / 2.0 - 0.23
		var garniture := GeoVoiture.nappe(8, 4, func(u: float, v: float) -> Vector3:
			var z := lerpf(dz0 - 0.05 * signf(dz0 - d_rear), d_rear + 0.05 * signf(dz0 - d_rear), u)
			return S.dans_l_habitacle(Vector3(sg * hw, lerpf(maxf(y_bas, sur_aile.call(z)), y_bas + 0.34, v), z), 0.04), Vector3(0, 0.6, zm))
		g.ajouter(garniture.colorer(GARNITURE))
		_boite(g, TISSU_CLAIR, 0.07, 0.04, 0.36, Vector3(sg * (hw - 0.09), hb - 0.12, zm - 0.05))
		var bx0 := sg * sx
		_barre(g, NOIR, Vector3(bx0 + sg * 0.3, sy + 0.7, z_seat - 0.34), Vector3(bx0 - sg * 0.16, sy + 0.1, z_seat + 0.1), 0.05, 0.006)
	# rétroviseur intérieur
	var zr := S.zRf - 0.12
	_boite(g, NOIR, 0.24, 0.065, 0.03, Vector3(0, S.roof_y(zr) - 0.1, zr))
	# rien ne traverse la tôle ni les vitres, même quand la caisse est creusée ou le toit étroit
	for k in g.p.size():
		g.p[k] = S.dans_l_habitacle(g.p[k], 0.025)
	return {
		"geo": g, "z_siege": z_seat, "sx": sx, "sy": sy, "tableau_y": dash_y,
		"volant": Vector3(sx, dash_y + 0.12, zc - 0.66),
		"compteurs": Vector3(sx, dash_y + 0.12, zc - 0.475),
		"oeil": Vector3(sx, sy + 0.72, z_seat - 0.12),
	}


## Compartiment moteur simplifié (le moteur détaillé viendra du lot « bureau d'études » / gestes) : bac, bloc, cache,
## carter d'huile, boîte, batterie, bocaux, radiateur. Renvoie {geo, ancres} ; les ancres d'huile suivent ce dessin.
static func baie(S: FormeCaisse, ancres: Dictionary) -> Dictionary:
	var g := GeoVoiture.new()
	var p_bat := GeoVoiture.new()     ## pièces démontables (gestes du lot 4b)
	var p_boite := GeoVoiture.new()
	var car := S.car
	var ev := bool(car.get("ev", false))
	var front := not S.rear_lid
	var e: Dictionary = car.get("eng", {})
	var n := int(e.get("n", 4))
	var trans := str(car.get("ori", "T")) == "T"
	var lo := S.lid_lo
	var hi := S.lid_hi
	var zb := (lo + hi) / 2.0
	var top_min := INF
	for k in 9:
		top_min = minf(top_min, S.top(lerpf(lo, hi, k / 8.0)))
	var plafond := top_min - 0.07     # sous le capot fermé
	var largeur := S.hw * 1.6
	var fond := S.gc + 0.26
	_boite(g, Color(0.09, 0.09, 0.1), largeur, 0.03, hi - lo - 0.08, Vector3(0, fond, zb))
	var bloc := AABB()                # bloc moteur (rien de démontable ne doit être dedans)
	# batterie : dans l'ouverture du capot (62 % de la largeur), sinon l'aile la cache au joueur
	var x_bat := -(0.62 * S.hw * S.end_f(zb).x - 0.15)
	var y_bat := fond + 0.11
	if ev:
		_boite(g, Color(0.55, 0.57, 0.6), 0.6, 0.3, 0.42, Vector3(0, fond + 0.18, zb))
		_boite(g, Color(0.85, 0.45, 0.1), 0.06, 0.06, 0.3, Vector3(0.3, fond + 0.36, zb))   # câbles haute tension
	else:
		var lg_bloc := clampf(0.12 * n + 0.1, 0.4, 0.95) if n > 0 else 0.5
		var vee := str(e.get("lay", "I")) == "V"
		var bw := (lg_bloc if trans else 0.5) * (0.75 if vee else 1.0)
		var bd := (0.42 if trans else lg_bloc)
		if vee:
			bw = maxf(bw, 0.62)
		var h_bloc := clampf(plafond - (S.gc + 0.2) - 0.08, 0.28, 0.5)
		var yb := S.gc + 0.2 + h_bloc / 2.0
		var zm := zb + (0.02 if front else 0.0)
		_boite(g, Color(0.42, 0.43, 0.45), bw, h_bloc, bd, Vector3(0.05, yb, zm))
		bloc = AABB(Vector3(0.05 - bw / 2.0, yb - h_bloc / 2.0, zm - bd / 2.0), Vector3(bw, h_bloc, bd))
		if trans:
			y_bat = maxf(y_bat, minf(yb + 0.21, plafond - 0.11))   # sur son bac, au-dessus de la boîte de vitesses
		_boite(g, Color(0.1, 0.1, 0.11), bw * 0.92, 0.06, bd * 0.9, Vector3(0.05, yb + h_bloc / 2.0 + 0.03, zm))
		# carter d'huile (dessous), boîte de vitesses accolée
		_boite(g, Color(0.32, 0.33, 0.35), bw * 0.8, 0.1, bd * 0.75, Vector3(0.05, S.gc + 0.13, zm))
		# (la boîte est une pièce démontable : maillage à part, voir plus bas)
		if trans:
			_boite(p_boite, Color(0.48, 0.5, 0.52), 0.32, 0.3, 0.34, Vector3(0.05 - bw / 2.0 - 0.16, yb - 0.04, zm))
		else:
			_boite(p_boite, Color(0.48, 0.5, 0.52), 0.3, 0.28, 0.5, Vector3(0.05, yb - 0.04, zm - 0.5 * (1.0 if front else -1.0)))
		var oil := Vector3(0.05, yb + h_bloc / 2.0 + 0.075, zm + bd * 0.2)
		ancres.oilCap = oil
		ancres.dipstick = Vector3(-0.2, yb + h_bloc / 2.0 + 0.05, zm - bd * 0.3)
		var z_bouchon := zm - bd * 0.25
		for traverse: float in [S.afz + 0.4, S.afz - 0.42]:      # à côté de la traverse du berceau : l'huile tombe droit dans le bac
			if absf(z_bouchon - traverse) < 0.075:
				z_bouchon = traverse + (0.085 if zm > traverse else -0.085)
		# traction ou quatre roues motrices, moteur en long : le pont avant est au milieu, le bouchon sur le côté du carter
		var pont_avant := front and not trans and str(S.car.get("drive", "")) != "rwd" and absf(z_bouchon - (S.afz - 0.02)) < 0.15
		ancres.oilPlug = Vector3(0.05 + (minf(0.14, bw * 0.4 - 0.035) if pont_avant else 0.0), S.gc + 0.075, z_bouchon)
		ancres.oilFilter = Vector3(-bw / 2.0 + 0.02, S.gc + 0.2, zm + bd * 0.2)
		ancres.alternator = Vector3(0.05 + bw / 2.0 + 0.07, yb, zm + 0.1)
		# repères des gestes (lot 4b) : bobines / bougies au-dessus de chaque cylindre, boîte, démarreur, distribution,
		# rampe d'injection, courroie d'accessoires et son tendeur, sonde lambda (collecteur d'échappement)
		var y_haut := yb + h_bloc / 2.0 + 0.06
		var bougies := []
		var nc := clampi(n, 1, 8)
		for i in nc:
			var t := (i - (nc - 1) / 2.0) * minf(0.09, (lg_bloc - 0.08) / maxf(1.0, nc))
			bougies.append(Vector3(0.05 + t, y_haut, zm - bd * 0.05) if trans else Vector3(0.05, y_haut, zm + t))
		ancres.coils = bougies
		if trans:
			ancres.gearbox = Vector3(0.05 - bw / 2.0 - 0.16, yb - 0.04, zm)
			ancres.starter = Vector3(-0.12, S.gc + 0.34, zm + (bd / 2.0 + 0.05) * (1.0 if front else -1.0))
			ancres.timing = Vector3(0.05 + bw / 2.0 + 0.03, yb + 0.06, zm - 0.05)
		else:
			ancres.gearbox = Vector3(0.05, yb - 0.04, zm - 0.5 * (1.0 if front else -1.0))
			ancres.starter = Vector3(0.05 - bw / 2.0 - 0.03, S.gc + 0.3, zm - lg_bloc * 0.45 * (1.0 if front else -1.0))
			ancres.timing = Vector3(0.05, yb + 0.06, zm + (lg_bloc / 2.0 + 0.03) * (1.0 if front else -1.0))
		# cloche d'embrayage, vue du dessous : sous le plancher de la baie (fond), entre le bloc et la boîte
		var gb: Vector3 = ancres.gearbox
		ancres.bellhousing = Vector3(gb.x + (0.12 if trans else 0.0), S.gc + 0.12, gb.z if trans else gb.z + 0.2 * (1.0 if front else -1.0))
		# boîte à air : devant le bloc (moteur en travers) ou à côté (en long) ; la cartouche se voit par-dessus
		var pa := Vector3(0.22, yb + h_bloc / 2.0 - 0.06, zm + (bd / 2.0 + 0.1) * (1.0 if front else -1.0)) if trans else Vector3(0.05 + bw / 2.0 + 0.13, yb + h_bloc / 2.0 - 0.06, zm)
		if not front:      # moteur arrière ou central : en deçà de la tôle de la poupe
			pa.z = maxf(pa.z, S.z_bout(false, absf(pa.x) + 0.12, pa.y + 0.05) + 0.11)
		_boite(g, Color(0.13, 0.13, 0.14), 0.24, 0.1, 0.18, pa)
		ancres.airbox = pa
		ancres.inj = Vector3(0.05, y_haut - 0.02, zm + bd * 0.32 if trans else zm)
		# circuits et périphériques du moteur (T : dessus du bloc, L / R : côté distribution / côté boîte)
		var T := yb + h_bloc / 2.0
		var L := 0.05 + bw / 2.0
		var R := 0.05 - bw / 2.0
		var sz := 1.0 if front else -1.0
		ancres.thermo = Vector3(R + 0.08, T + 0.08, zm - bd * 0.3)
		ancres.ect = Vector3(R + 0.17, T + 0.08, zm - bd * 0.3)
		ancres.wpump = Vector3(L + 0.04, yb + 0.12, zm - 0.12)
		ancres.egr = Vector3(0.0, T + 0.08, zm - bd * 0.42)
		ancres.turbo = Vector3(0.12, T - 0.08, zm - (bd / 2.0 + 0.08) * sz)
		ancres.valveCover = Vector3(0.05, T + 0.07, zm)
		ancres.fuelFilter = Vector3(R - 0.03, T + 0.02, zm + (bd / 2.0 + 0.04) * sz)
		ancres.maf = pa + (Vector3(-0.17, 0.03, 0) if trans else Vector3(0, 0.03, 0.14))
		ancres.ckp = Vector3(R + 0.06, yb + 0.02, zm + (bd / 2.0 + 0.02) * sz)
		ancres.cmp = Vector3(L - 0.06, T + 0.07, zm + 0.08)
		ancres.pulley = Vector3(L + 0.03, yb - 0.08, zm + 0.03)
		# boîte de vitesses vue du dessous (sous le plancher de la baie)
		var gbb := Vector3((ancres.gearbox as Vector3).x, S.gc + 0.1, (ancres.gearbox as Vector3).z)
		ancres.gbVidange = gbb
		ancres.gbSupport = gbb + Vector3(-0.1, 0.04, 0.1)
		ancres.gbCables = gbb + Vector3(0.05, 0.05, -0.14)
		ancres.gbJoint = gbb + Vector3(0.06, 0.02, 0.12)
		ancres.gbSortie = gbb + Vector3(0.12, 0.0, 0.14)
		ancres.belt = Vector3(0.05 + bw / 2.0 + 0.02, yb - 0.02, zm + 0.02) if trans else Vector3(0.05, yb - 0.02, zm + (lg_bloc / 2.0 + 0.05) * (1.0 if front else -1.0))
		ancres.tens = (ancres.belt as Vector3) + (Vector3(0, 0.1, -0.06) if trans else Vector3(-0.06, 0.1, 0))
		ancres.lambda = Vector3(0.05 + bw * 0.25, S.gc + 0.12, zm - bd * 0.62 if front else zm + bd * 0.62)
	# batterie, vase d'expansion, lave-glace, liquide de frein, radiateur
	var yh := minf(plafond, fond + 0.35)
	_boite(p_bat, Color(0.12, 0.13, 0.15), 0.24, 0.2, 0.17, Vector3(x_bat, y_bat, zb - 0.05))
	ancres.battery = Vector3(x_bat, y_bat + 0.11, zb - 0.05)
	g.ajouter(GeoVoiture.cyg(0.07, 0.07, 0.14, 12, Vector3(S.hw * 0.6, yh - 0.08, zb + 0.12)).colorer(Color(0.88, 0.88, 0.83)))
	ancres.coolant = Vector3(S.hw * 0.6, yh, zb + 0.12)
	g.ajouter(GeoVoiture.cyg(0.06, 0.06, 0.16, 12, Vector3(-S.hw * 0.66, yh - 0.1, zb + 0.3)).colorer(Color(0.3, 0.55, 0.86)))
	ancres.washer = Vector3(-S.hw * 0.66, yh - 0.02, zb + 0.3)
	g.ajouter(GeoVoiture.cyg(0.035, 0.035, 0.08, 10, Vector3(S.hw * 0.4, yh - 0.05, lo + 0.08)).colorer(Color(0.86, 0.62, 0.2)))
	ancres.brakeFluid = Vector3(S.hw * 0.4, yh, lo + 0.08)
	if front:
		var hr := clampf(S.top(hi) - S.gc - 0.31, 0.14, 0.55)
		_boite(g, Color(0.14, 0.16, 0.18), largeur * 0.7, hr, 0.04, Vector3(0, S.gc + 0.25 + hr / 2.0, hi - 0.06))
		ancres.radiator = Vector3(0, S.gc + 0.25 + hr / 2.0, hi - 0.06)
	if not ev:
		# refroidissement : radiateur à l'avant (moteur arrière : près du vase d'expansion)
		var rad: Vector3 = ancres.radiator if front else (ancres.coolant as Vector3) + Vector3(-0.2, 0.1, 0.0)
		var h_rad := clampf(S.top(hi) - S.gc - 0.31, 0.14, 0.55) / 2.0 if front else 0.0
		ancres.radTop = Vector3(rad.x - 0.15, rad.y + h_rad, rad.z - 0.02)
		ancres.coolHose = Vector3(0.3, rad.y + h_rad - 0.03, rad.z - 0.06)
		ancres.fan = Vector3(rad.x + 0.05, rad.y + h_rad - 0.12, rad.z - 0.06)
	# petites baies (moteur arrière) : les repères restent dans l'ouverture du capot, au-dessus du bloc au besoin
	for k: String in ["airbox", "alternator", "starter", "timing", "inj", "belt", "tens", "thermo", "ect", "wpump", "egr",
			"turbo", "valveCover", "fuelFilter", "maf", "ckp", "cmp", "pulley", "radTop", "coolHose", "fan"]:
		if not ev:
			var q: Vector3 = ancres[k]
			q.z = clampf(q.z, lo + 0.05, hi - 0.05)
			q.y = minf(q.y, S.top(q.z) - 0.02)
			if bloc.has_point(q):
				q.y = bloc.end.y + 0.05
			ancres[k] = q
	if front:
		for k: String in ancres:
			if ancres[k] is Vector3 and k in ["battery", "washer", "coolant", "airbox", "maf", "fuelFilter"]:
				var q: Vector3 = ancres[k]
				q.z = minf(q.z, S.z_sous_le_nez(absf(q.x) + 0.08) - 0.08)
				ancres[k] = q
		for piece: GeoVoiture in [g, p_bat, p_boite]:
			S.rentrer_sous_le_nez(piece)
	# baie légère (voiture fermée) ; le détail se construit au besoin, à partir de ces mesures (CompartimentMoteur)
	g.ajouter(p_bat)
	g.ajouter(p_boite)
	var params := {"S": S, "ancres": ancres, "eng": e, "ev": ev, "front": front, "trans": trans, "lo": lo, "hi": hi, "plafond": plafond, "fond": fond,
		"largeur": largeur, "h_rad": clampf(S.top(hi) - S.gc - 0.31, 0.14, 0.55), "gb": str(car.get("gb", "man")), "cat": str(car.get("cat", "")), "rouge": hash(str(car.id)) % 2 == 0}
	if not ev:
		params.merge({"bw": bloc.size.x, "bd": bloc.size.z, "h": bloc.size.y, "yb": bloc.get_center().y, "zm": bloc.get_center().z})
	return {"geo": g, "params": params, "bloc": bloc}
