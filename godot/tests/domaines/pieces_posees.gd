extends SuiteTests
## Tout ce qui se pose sur les carrosseries, mesuré sur les 66 modèles contre les triangles réellement dessinés : rien ne
## flotte, rien ne s'enfonce, rien ne cache un feu ni une plaque. DETAIL=1 dans l'environnement : le tableau complet.

const AV := Vector3(0, 0, 1)
const AR := Vector3(0, 0, -1)
const HAUT := Vector3(0, 1, 0)
const PAS := 0.06        ## m : largeur d'une tranche le long d'une pièce
const RIEN := 9.0        ## aucune tôle en face
const PLUS_BAS := 0.06   ## m : combinés filetés au plus bas (ReglesTuning.effets)

## Contrôle → valeur à ne pas dépasser (m, ou part cachée de 0 à 1).
const LIMITES := {
	"becquet : flotte": 0.002, "becquet : enfoui": 0.45, "aileron : dans la tôle": -0.03,
	"lame : flotte": 0.0, "lame : enfouie": -0.01, "prise d'air : flotte": 0.004, "prise d'air : enfouie": 0.02, "canard : flotte": 0.002,
	"jupe : flotte": 0.0, "lame de jupe : flotte": 0.0, "diffuseur : cadre flotte": 0.0, "diffuseur : tôle devant": 0.03,
	"élargisseur : flotte": 0.006, "kit large : flotte": 0.004, "kit : cache un feu": 0.045, "kit : cache la plaque": 0.0,
	"ouïes : hors du capot": 0.0, "ouïes : enfouies": 0.012, "ouïes : flottent": 0.008, "embout : flotte": 0.004, "embout : touche la route": -0.012,
	"diodes avant : sur le phare": 0.03, "diodes avant : loin du phare": 0.05, "diodes : cachées": 0.04, "diodes arrière : sur un feu": 0.03,
	"plaque : cachée": 0.01, "plaque : flotte": 0.003, "plaque : cache un feu": 0.02,
	"rétroviseur : flotte": -0.01, "rétroviseur : dans la vitre": -0.02,
	"balai : flotte": 0.018, "balai : dans la vitre": 0.004, "balai arrière : flotte": 0.022, "balai arrière : dans la vitre": 0.004,
	"barre de toit : flotte": 0.0, "barre de toit : dans le toit": -0.008, "poignée : flotte": 0.004, "poignée : enfouie": -0.003, "trappe : flotte": 0.002, "trappe : enfouie": 0.25,
	"mécanique : sort de la tôle": 0.0, "plancher : perce un bouclier": 0.0,
	"capot ouvert : dans la tôle": 0.002, "ouïes, capot ouvert : dans la tôle": 0.002,
	"roue : sort de l'aile et la perce": 0.0, "roue élargie : sort de l'aile et la perce": 0.0,
}


func tests() -> Array:
	return [
		["Kits, plaques, rétroviseurs, essuie-glaces, capot ouvert : posés sur la tôle des 66 modèles", _test_pieces],
		["Pont et chandelles : appuis sous les longerons, hors des roues ; bac sous le bouchon (66 modèles)", _test_levage],
		["Voitures de police : bandes et rampe contre la carrosserie", _test_police],
		["Police, vraie carrosserie : bandes, lettres, rampe et plaques sur la tôle, sans cacher un feu", _test_livree],
	]


# ═══════════ Mesures ═══════════

static func _maille(l: Array) -> TriangleMesh:
	var f := PackedVector3Array()
	for g: GeoVoiture in l:
		var n := f.size()
		f.resize(n + g.i.size())
		for k in g.i.size():
			f[n + k] = g.p[g.i[k]]
	var tm := TriangleMesh.new()
	return tm if f.size() >= 3 and tm.create_from_faces(f) else null


## Distance de p à la tôle vue de la direction d, perpendiculairement à elle : > 0 dehors, < 0 dedans, RIEN si le vide.
static func _ecart(tm: TriangleMesh, p: Vector3, d: Vector3) -> float:
	var r := tm.intersect_ray(p + d * 1.2, -d)
	for j: Vector3 in [Vector3(0.0004, 0.0003, 0.0005), Vector3(-0.0013, -0.0011, 0.0012)]:
		if r.is_empty() or (p - (r.position as Vector3)).dot(d) > 0.6:      # rayon passé juste entre deux triangles
			r = tm.intersect_ray(p + d * 1.2 + j, -d)
	if r.is_empty():
		return RIEN
	var e := (p - (r.position as Vector3)).dot(d)
	return RIEN if e > 0.6 else e * maxf(0.2, absf((r.normal as Vector3).dot(d)))


## Le long de la pièce, tranche par tranche : `flotte` = la tranche dont le point le plus proche est le plus loin de la tôle ;
## `sort` = la tranche qui dépasse le moins.
static func _tranches(tm: TriangleMesh, l: Array, d: Vector3, axe: int, pas := PAS) -> Dictionary:
	var bas := {}
	var haut := {}
	for g: GeoVoiture in l:
		for p in g.p:
			var e := _ecart(tm, p, d)
			var k := roundi(p[axe] / pas)
			bas[k] = minf(bas.get(k, RIEN), e)
			haut[k] = maxf(haut.get(k, -RIEN), e)
	return {"flotte": bas.values().max() if not bas.is_empty() else -RIEN, "sort": haut.values().min() if not haut.is_empty() else RIEN, "fond": bas.values().min() if not bas.is_empty() else RIEN}


## Part des sommets de ces pièces cachés derrière `tm` quand on les regarde de la direction d.
static func _cachee(tm: TriangleMesh, l: Array, d: Vector3) -> float:
	var n := 0
	var c := 0
	if tm == null:
		return 0.0
	for g: GeoVoiture in l:
		for k in range(0, g.p.size(), maxi(1, g.p.size() / 100)):
			n += 1
			c += 0 if tm.intersect_ray(g.p[k] + d * 0.003, d).is_empty() else 1
	return 0.0 if n == 0 else float(c) / n


static func _cote(g: GeoVoiture) -> Vector3:
	return Vector3(signf(g.boite_englobante().get_center().x), 0, 0)


static func _a(l: Array, avant: bool) -> Array:
	return l.filter(func(g: GeoVoiture) -> bool: return (g.boite_englobante().get_center().z > 0.0) == avant)


## Toutes les mesures d'un modèle : contrôle → pire valeur.
static func mesurer(id: String) -> Dictionary:
	var m: Dictionary = FabriqueVoitures.modele(id)
	var S: FormeCaisse = m.S
	var o0: Dictionary = m.pieces_caisse
	var geo_capot := (CaisseVoiture.capot(S)[0] as GeoVoiture).copie().tf(m.capot_pivot)
	var nue := _maille([m.geo_coque, m.geo_habitacle, geo_capot] + o0.glass)
	var tole := _maille(o0.paint + o0.glass + [geo_capot])
	var phares := _a(o0.head + o0.lens + o0.amber, true)
	var feux := _a(o0.tail + o0.lens + o0.amber, false)
	var v := {}
	var noter := func(cle: String, val: float) -> void: v[cle] = maxf(v.get(cle, -INF), val)
	# le plancher derrière les boucliers : vus de face et de derrière, rien du dessous ne les perce
	var toutes := _maille(o0.paint + o0.dark + o0.trim + o0.glass + [geo_capot])
	var dessous := TriangleMesh.new()
	dessous.create_from_faces((m.dessous as Mesh).get_faces())
	for d: Vector3 in [AV, AR]:
		for i in 21:
			for j in 8:
				var depart := Vector3(lerpf(-S.hw * 0.8, S.hw * 0.8, i / 20.0), S.yfl(S.zf - 0.03 if d == AV else S.zr + 0.03) + 0.03 + j * 0.03, d.z * 3.5)
				var r := dessous.intersect_ray(depart, -d)
				var t := toutes.intersect_ray(depart, -d)
				if not r.is_empty() and not t.is_empty():
					noter.call("plancher : perce un bouclier", ((r.position as Vector3) - (t.position as Vector3)).dot(d) if absf(r.position.z) > S.zf - 0.2 else -0.1)
	# le compartiment moteur, capot fermé : rien ne traverse la face avant ni la poupe
	for p in (m.baie as Mesh).get_faces():
		if p.y > S.gc + 0.25 and absf(p.z) > S.zf - 0.6 and absf(p.x) < S.hw * 0.8:
			var e := _ecart(nue, p + Vector3(0, 0.0007, 0), Vector3(0, 0, signf(p.z)))
			noter.call("mécanique : sort de la tôle", 0.0 if e == RIEN else e)
	var plaque_av := _plaque(S.reperes.plaque_av, true)
	var plaque_ar := _plaque(S.reperes.plaque_ar, false)
	_mesurer_tuning(m, S, nue, tole, geo_capot, phares, feux, plaque_av, plaque_ar, noter)
	_mesurer_origine(m, S, nue, phares, feux, plaque_av, plaque_ar, noter)
	return v


static func _plaque(pl: Array, av: bool) -> GeoVoiture:
	var q := GeoVoiture.nappe(12, 4, func(s: float, t: float) -> Vector3: return Vector3((s - 0.5) * 0.52, (t - 0.5) * 0.11, 0.004), Vector3(0, 0, 1))
	return q.transformer(Transform3D(Basis.from_euler(Vector3(-float(pl[1]) if av else float(pl[1]), 0.0 if av else PI, 0)), pl[0]))


static func _mesurer_tuning(m: Dictionary, S: FormeCaisse, nue: TriangleMesh, tole: TriangleMesh, geo_capot: GeoVoiture, phares: Array, feux: Array, plaque_av: GeoVoiture,
		plaque_ar: GeoVoiture, noter: Callable) -> void:
	for sp: String in ["sp1", "sp4", "sp2", "sp3"]:
		var o := PiecesTuning.sorties()
		PiecesTuning.aileron(S, sp, o)
		if sp in ["sp1", "sp4"]:
			noter.call("becquet : flotte", _tranches(nue, o.carbone + o.corps, HAUT, 0).flotte)
			noter.call("becquet : enfoui", _cachee(tole, o.carbone + o.corps, HAUT))
		else:
			noter.call("aileron : dans la tôle", -float(_tranches(tole, o.carbone, HAUT, 0).fond))
	for fr: String in ["fr1", "fr2"]:
		var o := PiecesTuning.sorties()
		PiecesTuning.bouclier_avant(S, fr, o)
		var t := _tranches(tole, [o.carbone[0]], AV, 0)
		noter.call("lame : flotte", t.flotte)
		noter.call("lame : enfouie", -float(t.sort))
		var kit := _maille(o.carbone + o.noir)
		noter.call("kit : cache un feu", _cachee(kit, phares.filter(func(g: GeoVoiture) -> bool: return g.boite_englobante().get_center().y > S.gc + 0.36), AV))
		noter.call("kit : cache la plaque", _cachee(kit, [plaque_av], AV))
		if fr == "fr1":
			continue
		var prises: Array = []
		for g: GeoVoiture in o.carbone.slice(1) + o.noir.slice(1):
			if g.boite_englobante().size.z > 0.2 and g.boite_englobante().size.y < 0.09:
				noter.call("canard : flotte", _tranches(tole, [g], _cote(g), 2, 0.03).flotte)
			else:
				prises.append(g)
		for sg: float in [-1.0, 1.0]:
			var ici := prises.filter(func(g: GeoVoiture) -> bool: return _cote(g).x == sg)
			noter.call("prise d'air : flotte", _tranches(tole, ici, AV, 1, 0.1).flotte)
			noter.call("prise d'air : enfouie", _cachee(tole, ici.filter(func(g: GeoVoiture) -> bool: return g in o.noir), AV))
	for sk: String in ["sk1", "sk2"]:
		var o := PiecesTuning.sorties()
		PiecesTuning.jupes(S, sk, o)
		for g: GeoVoiture in o.carbone + o.corps:
			noter.call("jupe : flotte", _tranches(nue, [g], _cote(g), 2).flotte)
		for g: GeoVoiture in o.noir:
			if g.boite_englobante().size.z > 0.4:
				noter.call("lame de jupe : flotte", _tranches(nue, [g], _cote(g), 2).flotte)
	for rr: String in ["rr1", "rr2"]:
		var o := PiecesTuning.sorties()
		PiecesTuning.diffuseur(S, rr, o, PiecesTuning.haut_d_insert(m))
		var kit := _maille(o.carbone + o.noir)
		noter.call("diffuseur : cadre flotte", _tranches(tole, [o.carbone[0]], AR, 0).flotte)
		noter.call("kit : cache un feu", _cachee(kit, feux.filter(func(g: GeoVoiture) -> bool: return g.boite_englobante().get_center().y > S.gc + 0.2), AR))
		noter.call("kit : cache la plaque", _cachee(kit, [plaque_ar], AR))
		# vue de derrière, la tôle ne doit pas ressortir entre les ailettes
		var b := (o.carbone[0] as GeoVoiture).boite_englobante()
		var devant := 0
		for i in 25:
			for j in 8:
				var p := Vector3(lerpf(b.position.x + 0.03, b.end.x - 0.03, i / 24.0), lerpf(S.gc + 0.01, b.get_center().y, j / 7.0), S.zr - 1.0)
				var t := tole.intersect_ray(p, AV)
				var k := kit.intersect_ray(p, AV)
				if not t.is_empty() and (t.position as Vector3).z < S.zr + 0.5 and (k.is_empty() or (k.position as Vector3).z > (t.position as Vector3).z):
					devant += 1
		noter.call("diffuseur : tôle devant", devant / 200.0)
	for ar: Array in [["ar1", 0.035], ["ar2", 0.07]]:
		var o := PiecesTuning.sorties()
		PiecesTuning.ailes(S, ar[0], ar[1], o, PiecesTuning.boites_de_feux(m))
		var kit := _maille(o.corps + o.noir)
		noter.call("kit : cache un feu", maxf(_cachee(kit, phares, AV), _cachee(kit, feux, AR)))
		for sg: float in [-1.0, 1.0]:
			var d := Vector3(sg, 0, 0)
			noter.call("kit : cache un feu", _cachee(kit, (phares + feux).filter(func(g: GeoVoiture) -> bool: return _cote(g).x == sg and g.boite_englobante().size.x < S.hw), d))
		for g: GeoVoiture in o.corps:
			var rang := g.p.size() / 41      # nappes de 41 points le long de l'arche ; le premier de chaque rang est au bord extérieur
			if ar[0] == "ar2" and rang != 2:
				continue
			for k in 41:
				noter.call("élargisseur : flotte" if ar[0] == "ar1" else "kit large : flotte", _ecart(tole, g.p[k * rang], _cote(g)))
	var ouies := PiecesTuning.sorties()
	PiecesTuning.ouies(S, ouies)
	var capot := _maille([geo_capot])
	var hors := 0
	for g: GeoVoiture in ouies.noir + ouies.carbone:
		var haut := -RIEN
		for p in g.p:
			var e := _ecart(capot, p, HAUT)
			hors += 1 if e == RIEN else 0
			haut = maxf(haut, e)
			noter.call("ouïes : enfouies", -e)
		noter.call("ouïes : flottent", _tranches(capot, [g], HAUT, 0).flotte)
	noter.call("ouïes : hors du capot", hors)
	for tp: String in ["tp1", "tp2", "tp3", "tp4"]:
		var o := PiecesTuning.sorties()
		PiecesTuning.embouts(S, tp, o)
		for g: GeoVoiture in o.metal:
			var b := g.boite_englobante()
			var e := RIEN
			for z: float in [S.zr + 0.03, S.zr + 0.08, S.zr + 0.12]:
				var r := tole.intersect_ray(Vector3(b.get_center().x, b.get_center().y - 0.3, z), HAUT)
				if not r.is_empty():
					e = minf(e, (r.position as Vector3).y - b.end.y)
			noter.call("embout : flotte", e)
			noter.call("embout : touche la route", PLUS_BAS - b.position.y)
	var o0: Dictionary = m.pieces_caisse
	var dv := PiecesTuning.sorties()
	PiecesTuning.diodes_avant(S, m.phare, dv, PiecesTuning.boite_du_phare(m))
	noter.call("diodes avant : sur le phare", _cachee(_maille(dv.blanc), phares, AV))
	noter.call("diodes : cachées", _cachee(_maille(o0.paint + o0.head + o0.lens + o0.dark + o0.trim + o0.chrome), dv.blanc, AV))
	var bp := PiecesTuning.boite_du_phare(m)
	for g: GeoVoiture in dv.blanc:
		var b := g.boite_englobante()
		if b.get_center().x > 0.0 and bp.size != Vector3.ZERO:
			noter.call("diodes avant : loin du phare", maxf(b.position.x - bp.end.x, maxf(bp.position.x - b.end.x, bp.position.y - b.end.y)))
	var dr := PiecesTuning.sorties()
	PiecesTuning.diodes_arriere(S, dr, PiecesTuning.boites_de_feux(m))
	noter.call("diodes arrière : sur un feu", _cachee(_maille(dr.noir), feux, AR))
	noter.call("diodes : cachées", _cachee(_maille(o0.paint + o0.lens + o0.tail + o0.dark + o0.trim + o0.chrome + [plaque_ar]), dr.rouge, AR))
	noter.call("kit : cache la plaque", _cachee(_maille(dr.noir), [plaque_ar], AR))
	# les ouïes suivent le capot : ouvert, elles ne touchent ni le pare-brise ni les essuie-glaces
	var tourne := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(Carrosserie.OUVERTURE_CAPOT)), m.capot_pivot) * Transform3D(Basis.IDENTITY, -(m.capot_pivot as Vector3))
	var reste := _maille([m.geo_coque, m.geo_habitacle] + o0.glass + o0.wiper + o0.blade_d)
	for l: Array in [["capot ouvert : dans la tôle", [geo_capot]], ["ouïes, capot ouvert : dans la tôle", ouies.noir + ouies.carbone]]:
		var pire := 0.0
		for g: GeoVoiture in l[1]:
			for p0 in g.p:
				var p := tourne * p0
				if p.y < float(m.capot_pivot.y) + 0.03:
					continue      # au ras de la charnière
				var r := reste.intersect_ray(p, HAUT)
				if not r.is_empty() and (r.normal as Vector3).y > 0.0:
					pire = maxf(pire, (r.position as Vector3).y - p.y)
		noter.call(l[0], pire)


static func _mesurer_origine(m: Dictionary, S: FormeCaisse, nue: TriangleMesh, phares: Array, feux: Array, plaque_av: GeoVoiture, plaque_ar: GeoVoiture, noter: Callable) -> void:
	var o0: Dictionary = m.pieces_caisse
	var tout := _maille(o0.paint + o0.dark + o0.trim + o0.chrome + o0.head + o0.tail + o0.lens + o0.glass + o0.amber)
	var f := {"paint": [], "mirror": [], "amber": [], "dark": [], "trim": [], "chrome": [], "wiper": [], "blade_d": []}
	var vider := func() -> void:
		for l: Array in f.values():
			l.clear()
	for av: bool in [true, false]:
		var q := plaque_av if av else plaque_ar
		var d := AV if av else AR
		noter.call("plaque : cachée", _cachee(tout, [q], d))
		noter.call("plaque : cache un feu", _cachee(_maille([q]), phares if av else feux, d))
		# le dos du support touche la tôle à ses quatre coins
		for g: GeoVoiture in _a(o0.dark, av).filter(func(g: GeoVoiture) -> bool: return g.nb_sommets() == 24 and absf(g.boite_englobante().size.x - 0.58) < 0.001):
			var coins := {}
			for p in g.p:
				var cle := Vector2i(signi(roundi(p.x * 100.0)), roundi(p.y * 100.0))
				coins[cle] = minf(coins.get(cle, RIEN), _ecart(nue, p, d))
			noter.call("plaque : flotte", coins.values().max())
	vider.call()
	FlancsVoiture.retroviseurs(S, f)
	for k in 2:
		var pied: GeoVoiture = f.paint[k * 2 + 1]
		noter.call("rétroviseur : flotte", _tranches(nue, [pied], _cote(pied), 0, 1.0).flotte)
		noter.call("rétroviseur : dans la vitre", -float(_tranches(nue, [f.paint[k * 2]], _cote(pied), 2).fond))
	vider.call()
	FlancsVoiture.essuie_glaces(S, f)
	for g: GeoVoiture in f.wiper + f.blade_d:
		var b := g.boite_englobante()
		if b.size.x < 0.3:
			continue
		var av := b.get_center().z > 0.0
		var t := _tranches(nue, [g], HAUT if av else (HAUT + AR).normalized(), 0)
		var nom := "balai" if av else "balai arrière"
		noter.call(nom + " : flotte", t.flotte)
		noter.call(nom + " : dans la vitre", -float(t.fond))
	vider.call()
	FlancsVoiture.barres_de_toit(S, f)
	for g: GeoVoiture in f.trim:
		for bout: Array in [g.p.slice(0, 6), g.p.slice(-6)]:
			noter.call("barre de toit : flotte", bout.map(func(p: Vector3) -> float: return _ecart(nue, p, HAUT)).min())
		var milieu := GeoVoiture.new()      # entre les deux pieds
		milieu.p = g.p.slice(6, -6)
		noter.call("barre de toit : dans le toit", -float(_tranches(nue, [milieu], HAUT, 2).sort))
	vider.call()
	FlancsVoiture.poignees(S, f)
	for g: GeoVoiture in f.trim + f.chrome:
		noter.call("poignée : enfouie", -float(_tranches(nue, [g], _cote(g), 2, 0.2).sort))
	for g: GeoVoiture in f.dark:
		noter.call("poignée : flotte", _tranches(nue, [g], _cote(g), 0, 1.0).flotte)
	vider.call()
	FlancsVoiture.trappe_carburant(S, f)
	noter.call("trappe : flotte", _tranches(nue, f.dark, Vector3(-1, 0, 0), 2, 0.05).flotte)
	noter.call("trappe : enfouie", _cachee(nue, [_face_visible(f.paint[0])], Vector3(-1, 0, 0)))
	# roues, d'origine puis élargies et caisse au plus bas : le haut du pneu peut se cacher derrière l'aile, pas la percer
	for cas: Array in [["roue", 0.0, 0.0], ["roue élargie", 0.035, 0.035], ["roue élargie", 0.07, 0.07]]:
		var ailes := PiecesTuning.sorties()
		if cas[1] > 0.0:
			PiecesTuning.ailes(S, "ar1" if cas[1] < 0.05 else "ar2", cas[1], ailes)
		for i in 4:
			var hub: Vector3 = m.ancres[["hubFL", "hubFR", "hubRL", "hubRR"][i]]
			var ro: Dictionary = m.roues.av if i < 2 else m.roues.ar
			var sg := signf(hub.x)
			var dehors := absf(hub.x) + float(cas[2]) + float(ro.w) * 0.5 - 0.012     # l'épaule du pneu est arrondie
			var R := S.arch_r(ro.rt)
			for k in 9:
				var a := lerpf(0.3, PI - 0.3, k / 8.0)
				if float(ro.rt) + PLUS_BAS * sin(a) < R:
					continue
				var levre := absf(FlancsVoiture.bord_d_arche(S, sg, hub.z, ro.rt, R, a, 0.0, 0.0).x) + (float(cas[1]) + 0.012 if cas[1] > 0.0 else 0.008)
				noter.call(cas[0] + " : sort de l'aile et la perce", dehors - levre)


## Les sommets de la face extérieure d'un disque du flanc gauche.
static func _face_visible(g: GeoVoiture) -> GeoVoiture:
	var x := g.boite_englobante().position.x
	var f := GeoVoiture.new()
	for p in g.p:
		if p.x < x + 0.002:
			f.p.append(p)
	return f


# ═══════════ Essais ═══════════

func _test_pieces() -> Array:
	var tout := {}
	var fautes: Array[String] = []
	for vo: Dictionary in Catalogues.voitures():
		var v := mesurer(vo.id)
		for cle: String in v:
			if not tout.has(cle):
				tout[cle] = []
			(tout[cle] as Array).append([v[cle], vo.id])
	for cle: String in LIMITES:
		var l: Array = tout.get(cle, [])
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var hors := l.filter(func(a: Array) -> bool: return a[0] > LIMITES[cle] + 0.00001)
		if OS.get_environment("DETAIL") != "":
			print("%-40s limite %6.3f  hors %2d  %s" % [cle, LIMITES[cle], hors.size(), "  ".join(l.slice(0, 6).map(func(a: Array) -> String: return "%s %.3f" % [a[1], a[0]]))])
		if l.is_empty():
			fautes.append("%s : pas mesuré" % cle)
		elif not hors.is_empty():
			fautes.append("%s : %d modèle(s), %s %.3f" % [cle, hors.size(), hors[0][1], hors[0][0]])
	return [fautes.is_empty(), "%d contrôles × 66 modèles ; %s" % [LIMITES.size(), "aucune faute" if fautes.is_empty() else " · ".join(fautes)]]


## Chaque modèle sur un pont (décalé, une fois sur deux entré en marche arrière) puis sur chandelles.
func _test_levage() -> Array:
	var fautes: Array[String] = []
	var pire := 0.0
	var pont := PontElevateur.new()
	var pieds := Chandelles.new()
	pieds.equipe = true
	for p: PontElevateur in [pont, pieds]:
		p.position = Vector3(4000, 0, 4000)
		jeu.add_child(p)
		p.set_physics_process(false)
	var n := 0
	for vo: Dictionary in Catalogues.voitures():
		var v := Voiture.new()
		v.modele_id = vo.id
		jeu.add_child(v)
		v.set_physics_process(false)
		n += 1
		v.position = Vector3(4000 + (0.3 if n % 3 else -0.4), 0, 4000 + (0.5 if n % 4 else -0.6))
		v.rotation.y = 0.0 if n % 2 else PI
		var c := v.carrosserie
		var m: Dictionary = c.modele
		var S: FormeCaisse = m.S
		var f := PackedVector3Array()
		for g: GeoVoiture in [m.geo_coque, m.geo_habitacle]:
			for k in g.i:
				f.append(g.p[k])
		f.append_array((m.dessous as Mesh).get_faces())
		var tm := TriangleMesh.new()
		var decale := -float(m.centre_essieux)      # le modèle est posé au milieu de ses essieux
		for k in f.size():
			f[k].z += decale
		tm.create_from_faces(f)
		for p: PontElevateur in [pont, pieds]:
			p.regler_hauteur(1.0, v)
			var vers := v.global_transform.affine_inverse() * p.global_transform
			var appuis: Array[Vector3] = []
			if p == pont:
				for b: Node3D in p._bras:
					var t := b.get_node("Tampon") as Node3D
					appuis.append(vers * (p.global_transform.affine_inverse() * (b.global_transform * (t.position + Vector3(0, t.scale.y * 0.5, 0)))) - Vector3(0, 1.0, 0))
			else:
				for s: Node3D in p._pieds:
					appuis.append(vers * (s.position + (s.get_node("Tete") as Node3D).position + Vector3(0, 0.025, 0)) - Vector3(0, 1.0, 0))
			for a in appuis:
				var r := tm.intersect_ray(a - Vector3(0, 0.4, 0), HAUT)
				var e := RIEN if r.is_empty() else absf((r.position as Vector3).y - a.y)
				pire = maxf(pire, e)
				if e > 0.008:
					fautes.append("%s : appui à %.3f du longeron %s" % [vo.id, e, a])
				for i in 4:
					var hub: Vector3 = c.ancres[["hubFL", "hubFR", "hubRL", "hubRR"][i]]
					var ro: Dictionary = m.roues.av if i < 2 else m.roues.ar
					if absf(a.z - hub.z) < float(ro.rt) + 0.07 and absf(a.x - hub.x) < float(ro.w) * 0.5 + 0.07:
						fautes.append("%s : appui dans une roue %s %s rt %.2f" % [vo.id, a, hub, ro.rt])
			p.regler_hauteur(0.0, null)
		# bouchon de vidange : rien entre lui et le bac, posé dessous (GestesVidange : 60 × 45 cm, décalé de 10 cm)
		var b: Vector3 = c.points.vidange
		if not bool(m.car.get("ev", false)) and not tm.intersect_ray(b - Vector3(0, 0.02, 0), -HAUT).is_empty():
			fautes.append("%s : bouchon de vidange caché %s" % [vo.id, b])
		# une roue déposée, debout à 95 cm de son moyeu, ne touche ni la voiture ni la colonne du pont
		for i in 4:
			var hub: Vector3 = c.ancres[["hubFL", "hubFR", "hubRL", "hubRR"][i]]
			var ro: Dictionary = m.roues.av if i < 2 else m.roues.ar
			var q := pont.global_transform.affine_inverse() * (v.global_transform * (hub + Vector3(signf(hub.x) * 0.95, 0, 0)))
			if absf(hub.x) + 0.95 - float(ro.w) < S.hw or (absf(absf(q.x) - PontElevateur.ECART_COLONNES * 0.5) < 0.2 + float(ro.w) * 0.5 and absf(q.z) < 0.22 + float(ro.rt)):
				fautes.append("%s : roue déposée dans la voiture ou la colonne" % vo.id)
		v.free()
	pont.free()
	pieds.free()
	return [fautes.is_empty() and n == 66, "%d modèles, 8 appuis chacun, le plus loin du longeron à %.1f mm ; %s" % [n, pire * 1000.0, "aucune faute" if fautes.is_empty() else "%d : %s" % [fautes.size(), " · ".join(fautes.slice(0, 40))]]]


func _test_police() -> Array:
	var fautes: Array[String] = []
	var pire := 0.0
	for id: String in UnitePolice.MODELES:
		var g := CarrosseriesVille.gabarit(Catalogues.voiture(id))
		var tm := TriangleMesh.new()
		tm.create_from_faces(CarrosseriesVille.maillage(g).get_faces())
		var a := UnitePolice._maillage_details(g).surface_get_arrays(0)
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var teintes: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var bleu := Color("1d4fa8").srgb_to_linear()
		var bandes := 0
		var bas := INF
		for k in pts.size():
			var p := pts[k]
			if absf(teintes[k].b - bleu.b) < 0.01 and absf(teintes[k].r - bleu.r) < 0.01:
				bandes += 1
				var e := _ecart(tm, p, Vector3(signf(p.x), 0, 0))
				pire = maxf(pire, absf(e - 0.008))
				if e < 0.003 or e > 0.014:
					fautes.append("%s : bande à %.3f de la tôle %s" % [id, e, p])
			elif p.y > g.H - 0.1:
				bas = minf(bas, _ecart(tm, p, HAUT))
		if bandes == 0 or bas > 0.003 or bas < -0.02:
			fautes.append("%s : rampe à %.3f du toit, %d points de bande" % [id, bas, bandes])
	return [fautes.is_empty(), "%d modèles ; bandes à moins de %.1f mm de leur place, rampe sur le toit ; %s" % [UnitePolice.MODELES.size(), pire * 1000.0, "aucune faute" if fautes.is_empty() else " · ".join(fautes.slice(0, 6))]]


## Livrée de près : chaque sommet des bandes et des lettres est à quelques millimètres de la tôle ; la rampe touche le toit ;
## rien ne cache un feu, un phare ni la plaque.
func _test_livree() -> Array:
	var fautes: Array[String] = []
	var loin := 0.0
	for id: String in UnitePolice.MODELES:
		var m := FabriqueVoitures.modele(id)
		var S: FormeCaisse = m.S
		var o0: Dictionary = m.pieces_caisse
		var geo_capot := (CaisseVoiture.capot(S)[0] as GeoVoiture).copie().tf(m.capot_pivot)
		var nue := _maille([m.geo_coque, m.geo_habitacle, geo_capot] + o0.glass)
		var l := LivreePolice.construire({"car": m.car, "S": S, "centre_essieux": m.centre_essieux, "pieces": o0, "coque": m.geo_coque})
		var pts: PackedVector3Array = l.pres[Mesh.ARRAY_VERTEX]
		var teintes: PackedColorArray = l.pres[Mesh.ARRAY_COLOR]
		var n := 0
		var enfouis := 0
		var pied := RIEN
		for k in pts.size():
			var p := pts[k]
			if teintes[k].is_equal_approx(LivreePolice.BLEU) or teintes[k].is_equal_approx(LivreePolice.FILET):
				var d := Vector3(signf(p.x), 0, 0)
				if p.z < S.zr + 0.25 and absf(p.x) < S.hw * 0.7:
					d = AR
				elif p.y > S.top(p.z) - 0.02 and absf(p.x) < S.hw * 0.62:
					d = HAUT
				var e := _ecart(nue, p, d)
				n += 1
				enfouis += 1 if e < 0.0005 else 0
				loin = maxf(loin, 0.0 if e == RIEN else e)
				if e > (0.036 if d == HAUT else 0.02):      # au-dessus des creux entre deux nervures du capot
					fautes.append("%s : marquage à %.3f de la tôle en %s" % [id, e, p])
			elif p.y > S.H - 0.1 and p.z > S.zRr + 0.2:
				pied = minf(pied, _ecart(nue, p, HAUT))
		# entre les sommets aussi : cinq points par triangle de marquage, aucun sous la tôle
		var idx: PackedInt32Array = l.pres[Mesh.ARRAY_INDEX]
		var perces := 0
		var pire := Vector3.ZERO
		for k in range(0, idx.size(), 3):
			var c := teintes[idx[k]]
			if not (c.is_equal_approx(LivreePolice.BLEU) or c.is_equal_approx(LivreePolice.FILET)):
				continue
			var a := pts[idx[k]]
			var b := pts[idx[k + 1]]
			var q := pts[idx[k + 2]]
			for p: Vector3 in [(a + b + q) / 3.0, (a + b) * 0.5, (b + q) * 0.5, (q + a) * 0.5]:
				var d := Vector3(signf(p.x), 0, 0)
				if p.z < S.zr + 0.25 and absf(p.x) < S.hw * 0.7:
					d = AR
				elif p.y > S.top(p.z) - 0.02 and absf(p.x) < S.hw * 0.62:
					d = HAUT
				if _ecart(nue, p, d) < 0.0005:
					perces += 1
					pire = p
		if perces > 0:
			fautes.append("%s : %d points de marquage sous la tôle, dont %s" % [id, perces, pire])
		if n < 500 or enfouis > 0:
			fautes.append("%s : %d sommets de marquage sur %d dans la tôle" % [id, enfouis, n])
		if pied > 0.0 or pied < -0.045:
			fautes.append("%s : rampe à %.3f du toit" % [id, pied])
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l.pres)
		var livree := TriangleMesh.new()
		livree.create_from_faces(mesh.get_faces())
		var cache := maxf(_cachee(livree, _a(o0.head + o0.lens, true), AV), _cachee(livree, _a(o0.tail + o0.lens, false), AR))
		for sg: float in [-1.0, 1.0]:
			cache = maxf(cache, _cachee(livree, (o0.head + o0.tail).filter(func(g: GeoVoiture) -> bool: return _cote(g).x == sg and g.boite_englobante().size.x < S.hw), Vector3(sg, 0, 0)))
		if cache > 0.02:
			fautes.append("%s : %.0f %% d'un feu caché" % [id, cache * 100.0])
	return [fautes.is_empty(), "%d modèles ; marquage à %.1f mm de la tôle au plus ; %s" % [UnitePolice.MODELES.size(), loin * 1000.0, "aucune faute" if fautes.is_empty() else "%d : %s" % [fautes.size(), " · ".join(fautes.slice(0, 8))]]]
