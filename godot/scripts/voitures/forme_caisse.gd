class_name FormeCaisse
extends RefCounted
## Forme d'une caisse (l'objet « S » de js/44b-meca-carrosserie.js, §2 à §4, §7 et §9) : silhouette du modèle (gabarit de
## famille + retouches + table de silhouette relevée sur la vraie voiture), profil central, plan, dessous, sections
## transversales, ligne de toit, flanc de l'habitacle, projection de points sur les faces avant et arrière.
## Toutes les cotes en mètres, repère de la voiture (+X à gauche, +Z vers l'avant, sol à y = 0, milieu de la longueur à z = 0).

# ── Fiche et cotes ──
var car: Dictionary
var sh: Dictionary          ## paramètres de forme fusionnés (DEFAUT ← famille ← modèle ← silhouette ← car.sh)
var L: float
var W: float
var H: float
var WB: float
var hw: float
var zf: float
var zr: float
var gc: float
var tF: Dictionary          ## pneus {w, a, rim, rimR, rt}
var tR: Dictionary
var afz: float              ## axe des roues avant, arrière
var arz: float

# ── Positions clés ──
var hn: float
var hb: float
var hd: float
var zc: float               ## pied du pare-brise
var zRf: float              ## avant du toit
var zRr: float              ## arrière du toit
var zrb: float              ## pied de la lunette
var rear_lid: bool          ## capot à l'arrière (moteur arrière ou central)
var lid_lo: float
var lid_hi: float
var roues: Array = []       ## [[z, rt], …]
var zs := PackedFloat32Array()
var n_tranches := 0

# ── Toit et vitres ──
var toit: CourbeLisse
var ybw: float              ## bas des vitres
var zS: float               ## début (avant) et fin (arrière) de la vitre latérale
var zE: float
var z_lun_haut: float       ## haut et bas de la baie de lunette (marges comptées le long du verre)
var z_lun_bas: float
var pilier_z := PackedFloat32Array()

## Repères posés pendant la construction (portes, poignées, feux, plaques, trappe, essuie-glaces…) : nom → valeur.
var reperes := {}

# ── Paramètres de forme lus souvent ──
var _uc: float
var _ub: float
var _capot: float
var _rampe: float
var _deck: float
var _hq := NAN
var _eF: float
var _eR: float
var _nF: float
var _nR: float
var _ailes: float
var _taille: float
var _tuck: float
var _cintre: float
var _epaule: float
var _roofW: float
var _arete: float
var _bombe_toit: float

## Catalogue des carrosseries, lu une fois sur le fil principal (les calculs en tâche de fond ne touchent pas l'arbre).
static var donnees_carrosseries := {}

var _memo_demi := {}
var _tables := {}


## Pneu « 205/55 R16 » → {w, a, rim, rimR, rt} (parseTyre de js/44).
static func pneu(s: String) -> Dictionary:
	var re := RegEx.new()
	re.compile("(\\d+)/(\\d+)\\s*R(\\d+)")
	var m := re.search(s)
	if m == null:
		m = re.search("205/55 R16")
	var w := float(m.get_string(1)) / 1000.0
	var a := float(m.get_string(2))
	var rim := float(m.get_string(3))
	var rim_r := rim * 0.0254 / 2.0
	return {"w": w, "a": a, "rim": rim, "rimR": rim_r, "rt": rim_r + w * a / 100.0}


static func sstep(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Paramètres de forme d'un modèle (forme() de js/44b) : DEFAUT, gabarit de la famille, retouches, table de silhouette.
static func parametres(voiture: Dictionary) -> Dictionary:
	var donnees := donnees_carrosseries if not donnees_carrosseries.is_empty() else Catalogues.donnees("carrosseries")
	var f: Dictionary = (donnees.get("defaut", {}) as Dictionary).duplicate(true)
	var familles: Dictionary = donnees.get("familles", {})
	f.merge(familles.get(voiture.get("body", "hatch"), familles.get("hatch", {})), true)
	f.merge(donnees.get("modeles", {}).get(voiture.get("id", ""), {}), true)
	var t: Dictionary = donnees.get("silhouettes", {}).get(voiture.get("id", ""), {})
	if not t.is_empty():
		f.merge({"hn": t.nez, "uc": t.pied[0], "hb": t.pied[1], "uf": t.pb[0], "vf": t.pb[1], "crete": t.crete[0],
			"ur": t.toitAr[0], "vr": t.toitAr[1], "ub": t.lunette[0], "hd": t.lunette[1], "hq": t.queue, "rb": t.galbe}, true)
	f.merge(voiture.get("sh", {}), true)
	CaractereVoitures.appliquer(f, str(voiture.get("id", "")))
	return f


## Mise en place (mise_en_place de js/44b) : cotes, positions clés, profils ; puis zone vitrée et zone du capot.
static func creer(voiture: Dictionary) -> FormeCaisse:
	var S := FormeCaisse.new()
	S.car = voiture
	S.sh = parametres(voiture)
	S.L = float(voiture.L)
	S.W = float(voiture.W)
	S.H = float(voiture.H)
	S.WB = float(voiture.WB)
	S.hw = S.W * 0.5
	S.zf = S.L * 0.5
	S.zr = -S.L * 0.5
	S.gc = float(voiture.get("gc", 0.14))
	S.tF = pneu(str(voiture.get("tyre", "205/55 R16")))
	S.tR = pneu(str(voiture.get("tyreR", voiture.get("tyre", "205/55 R16"))))
	var of := float(voiture.get("of", 0.0))
	if of <= 0.0:
		of = (S.L - S.WB) * 0.52
	S.afz = S.zf - of
	S.arz = S.afz - S.WB
	var sh := S.sh
	S._uc = float(sh.uc)
	# le pied de lunette reste en avant de l'arrondi du bout et de la tablette du pare-chocs (sinon un jour s'ouvre sous le verre)
	S._ub = minf(float(sh.ub), 1.0 - ((float(sh.pare_chocs[2]) + 0.1) if sh.has("pare_chocs") else 0.09) / S.L)
	S._capot = float(sh.capot)
	S._rampe = float(sh.rampe)
	S._deck = float(sh.deckDrop)
	if sh.has("hq") and sh.hq != null:
		S._hq = float(sh.hq)
	S._eF = float(sh.eF)
	S._eR = float(sh.eR)
	S._nF = float(sh.nF)
	S._nR = float(sh.nR)
	S._ailes = float(sh.ailes)
	S._taille = float(sh.taille)
	S._tuck = float(sh.tuck)
	S._cintre = float(sh.cintre)
	S._epaule = float(sh.epaule)
	S._roofW = float(sh.roofW)
	S._arete = float(sh.arete)
	S._bombe_toit = float(sh.bombeToit)
	S.hn = (float(sh.hn) - float(sh.nezBas)) * S.H
	S.hb = float(sh.hb) * S.H
	S.hd = float(sh.hd) * S.H
	S.zc = S.uz(S._uc)
	S.zRf = S.uz(float(sh.uf))
	S.zRr = S.uz(float(sh.ur))
	S.zrb = S.uz(S._ub)
	S.roues = [[S.afz, float(S.tF.rt)], [S.arz, float(S.tR.rt)]]
	S.rear_lid = str(voiture.get("loc", "front")) != "front"
	S._zone_vitree()
	S._zone_capot()
	return S


func uz(u: float) -> float:
	return zf - u * L


## Nombre de segments d'un passage de roue (tôle, pare-boue, ourlet).
const ARCHE := 20


func arch_r(rt: float) -> float:
	return rt + 0.045   # jour du passage de roue


func guard(rt: float) -> float:
	return 2.0 * rt + 0.085


# ═══════════ Profil central, plan, dessous (§3) ═══════════

## Ligne médiane : capot, ceinture, coffre.
func top(z: float) -> float:
	var u := (zf - z) / L
	if u < _uc:
		var t := clampf((_uc - u) / (_uc - 0.03), 0.0, 1.0)
		return hb - (hb - hn) * pow(t, _capot)
	var t2 := clampf((u - _ub) / (1.0 - _ub), 0.0, 1.0)
	if not is_nan(_hq):
		if u < _ub:
			return lerpf(hb, hd, sstep(_ub - 0.1, _ub, u))
		# sh.dos : dos fuyant, la poupe descend d'un trait depuis la lunette (1 : droite ; 2 : bombée) ; sinon, plat de malle
		return lerpf(hd, _hq * H, pow(t2, float(sh.dos)) if sh.has("dos") else sstep(0.0, 1.0, t2))
	if u < _ub:
		return hb
	return lerpf(hb, hd, sstep(0.0, _rampe, t2)) - _deck * sstep(0.7, 1.0, t2)


## Hauteur minimale de l'aile au droit d'une roue : elle doit recouvrir le pneu.
func gdz(z: float) -> float:
	var g := 0.0
	for r: Array in roues:
		var dz := absf(z - float(r[0]))
		var R := arch_r(r[1])
		g = maxf(g, (guard(r[1]) + float(sh.get("ailes_hautes", 0.0))) * (1.0 - sstep(R * 0.85, R + 0.26, dz)))
	return g


func bosse_roue(z: float) -> float:
	var b := 0.0
	for r: Array in roues:
		b = maxf(b, 1.0 - sstep(0.0, arch_r(r[1]) + 0.55, absf(z - float(r[0]))))
	return b


## Dessous : remonte aux deux bouts (angles d'attaque et de fuite).
func yfl(z: float) -> float:
	var d := minf(zf - z, z - zr)
	if zf - z < z - zr:
		var r := 0.2 if not sh.has("pare_chocs") else float(sh.get("attaque", 0.05))      # pare-chocs : son bas reste presque droit
		return gc + (r * pow(1.0 - d / 0.85, 2) if d < 0.85 else 0.0)
	return gc + ((0.12 if not sh.has("pare_chocs") else float(sh.get("fuite", 0.06))) * pow(1.0 - d / 0.7, 2) if d < 0.7 else 0.0)


## Bas de la caisse, avec les passages de roue.
func yb(z: float) -> float:
	var y := yfl(z)
	for r: Array in roues:
		var dz := absf(z - float(r[0]))
		var R := arch_r(r[1])
		if dz < R:
			y = maxf(y, float(r[1]) + sqrt(R * R - dz * dz) * 0.97)
	return y


## Arrondi des extrémités : Vector3(largeur relative wf, hauteur relative vf, distance au bout d).
func end_f(z: float) -> Vector3:
	var dF := zf - z
	var dR := z - zr
	var front := dF < dR
	var d := dF if front else dR
	var E := _eF if front else _eR
	var nn := _nF if front else _nR
	var EV := 0.09 if front else 0.07
	var wf := 1.0
	var vf := 1.0
	if d < E:
		wf = pow(maxf(0.0, 1.0 - pow(clampf(1.0 - d / E, 0.0, 1.0), nn)), 1.0 / nn)
	if d < EV:
		vf = pow(maxf(0.0, 1.0 - pow(clampf(1.0 - d / EV, 0.0, 1.0), 3.0)), 1.0 / 3.0)
	return Vector3(wf, vf, d)


func half_w(z: float) -> float:
	return hw * end_f(z).x * (1.0 - _taille * (1.0 - bosse_roue(z)))


# ═══════════ Section transversale (§4) ═══════════

## Demi-section (x ≥ 0) de la caisse à l'abscisse z, du centre du fond au centre du dessus (points lissés, mis en mémoire).
func demi_section(z: float) -> PackedVector2Array:
	var cle := roundi(z * 100000.0)
	if _memo_demi.has(cle):
		return _memo_demi[cle]
	var e := end_f(z)
	var wf := e.x
	var vf := e.y
	var wfc := maxf(wf, 0.07)
	var vfc := maxf(vf, 0.07)
	var w := (hw - 0.012) * wfc
	var bo := bosse_roue(z)
	var we := w * (1.0 - _ailes * (1.0 - bo))
	var yB := yb(z)
	var ytc := top(z)
	var ytf := maxf(ytc, minf(ytc + 0.3, gdz(z)))
	var yS := ytf - 0.006
	# l'arête du flanc peut monter vers l'arrière (sh.pli_monte, en m d'un bout à l'autre)
	var ep := minf(hb - _epaule + float(sh.get("pli_monte", 0.0)) * ((zf - z) / L - 0.6), yS - 0.045)
	var creux := float(sh.get("creux", 0.0)) * (1.0 - bo) * wfc      # portes creusées sous l'arête, entre les ailes
	var bas := minf(gc + 0.2, ep - 0.12)
	var ys := PackedFloat32Array([yB, yB + 0.002, yB + 0.03, bas, lerpf(bas, ep, 0.55), ep - 0.022, ep, ep + 0.012,
		lerpf(ep, yS, 0.55), yS - 0.014, yS])
	if sh.has("pare_chocs"):
		# deux points de la section encadrent l'arête du pare-chocs : elle reste nette
		var pres := 1.0 - sstep(0.24, 0.44, e.z)
		var yp := haut_pare_chocs(zf - z < z - zr)
		ys[3] = lerpf(ys[3], yp - 0.018, pres)
		ys[4] = lerpf(ys[4], yp + 0.024, pres)
	for k in range(1, ys.size()):
		ys[k] = maxf(ys[k], ys[k - 1] + 0.004)
	# dans l'arche, la tôle descend droit jusqu'au bord : rentrée vers le bas, elle ferait des éclats dans le passage de roue
	var tuck := _tuck if yB < yfl(z) + 0.02 else 0.0
	var cin := _cintre
	var cles := PackedVector2Array([
		Vector2(0.5 * w, ys[0]),
		Vector2(w * (1.0 - tuck) - 0.01, ys[1]),
		Vector2(w * (1.0 - tuck * 0.55), ys[2]),
		Vector2(we * (1.0 - tuck * 0.2), ys[3]),
		Vector2(we * (1.0 - 0.006) - creux, ys[4]),
		Vector2(we - 0.002, ys[5]),
		Vector2(we + 0.002 + float(sh.get("pli", 0.0)), ys[6]),
		Vector2(we - 0.004, ys[7]),
		Vector2(w * (1.0 - cin * 0.72), ys[8]),
		Vector2(w * (1.0 - cin) + 0.002, ys[9]),
		Vector2(w * (1.0 - cin) - 0.006, ys[10]),
		Vector2(w * (1.0 - cin) - 0.03, yS + 0.2 * (ytc - yS)),
		Vector2(w * (0.9 - cin), yS + 0.55 * (ytc - yS) + 0.002),
		Vector2(0.62 * w, ytc),
	])
	var pts := CourbeLisse.lisser(cles, 2)
	var ym := (yB + ytc) * 0.5
	var sx := wf / wfc
	var sy := vf / vfc
	for k in pts.size():
		pts[k] = Vector2(pts[k].x * sx, ym + (pts[k].y - ym) * sy)
	if sh.has("pare_chocs"):
		_pare_chocs(pts, z, e, yB, ytc, ym, sy, wf)
	_memo_demi[cle] = pts
	return pts


## Haut du pare-chocs (avant ou arrière) au-dessus du sol.
func haut_pare_chocs(front: bool) -> float:
	var p: Array = sh.pare_chocs
	if not front:
		return gc + float(p[3])
	# toujours sous les optiques (VisageVoiture.visage) : sur un nez bas, le pare-chocs s'abaisse
	var l: Dictionary = sh.get("lampe", {})
	var h := float(l.get("h", 0.155 if sh.get("visage", "") == "rond" else 0.115))
	if l.get("etage", false):
		h += 0.15          # les projecteurs sont sous le filet de lumière
	elif float(l.get("rond", 0.0)) > 0.0 or sh.get("visage", "") == "rond":
		h = maxf(h, maxf(0.155, h * 0.5 + float(l.get("rond", 0.0)) * 1.25))
	var bas := clampf(gc + 0.46, hn - 0.07, hn - 0.04) - h + minf(0.0, float(l.get("mont", 0.0)) * 0.5)
	return clampf(bas - 0.035, gc + 0.3, gc + float(p[1]))


## Pare-chocs en saillie (sh.pare_chocs : [avancée avant, hauteur, avancée arrière, hauteur]) : au-dessus de lui, la face commence
## `avancée` m plus loin ; sa section se ferme sur une tablette.
func _pare_chocs(pts: PackedVector2Array, z: float, e: Vector3, yB: float, ytc: float, ym: float, sy: float, wf: float) -> void:
	var front := zf - z < z - zr
	var p: Array = sh.pare_chocs
	var av := float(p[0] if front else p[2])
	var d := e.z
	var yp := haut_pare_chocs(front)
	var E := _eF if front else _eR
	if d > maxf(E, 0.1) + av or yp > ytc - 0.08 or yB > yp - 0.08:
		return
	var nn := _nF if front else _nR
	var mb := (gc + 0.12 + yp) * 0.5
	var vb := pow(maxf(0.0, 1.0 - pow(clampf(1.0 - d / 0.05, 0.0, 1.0), 2.6)), 1.0 / 2.6)
	var dh := d - av
	var lh := pow(maxf(0.0, 1.0 - pow(clampf(1.0 - dh / E, 0.0, 1.0), nn)), 1.0 / nn) if dh > 0.0 else 0.0
	var tablette := mb + (yp - mb) * vb
	var plafond := yp + (ytc - yp) * pow(maxf(0.0, 1.0 - pow(clampf(1.0 - dh / 0.085, 0.0, 1.0), 2.6)), 1.0 / 2.6) if dh > 0.0 else tablette
	for k in pts.size():
		var y := ym + (pts[k].y - ym) / maxf(sy, 0.001)      # hauteur avant l'arrondi des bouts
		if y <= yp:
			pts[k].y = mb + (y - mb) * vb
		elif dh <= 0.0:
			pts[k].y = tablette
		else:
			var t := sstep(yp, yp + 0.018, y)
			pts[k] = Vector2(pts[k].x * lerpf(1.0, lh / maxf(wf, 0.001), t), minf(y, plafond))


## Anneau complet (gauche → dessus ← droite) pour le loft ; `ouvert` : le dessus (capot) est laissé libre.
## `epaule` : sous l'habitacle, le dessus de la section (au-delà de l'épaulement, au-dessus de la ceinture) est aussi
## laissé libre : depuis la place du conducteur on voit la contre-porte de l'habitacle, pas l'envers de la tôle.
func anneau(z: float, ouvert: bool, epaule: bool = false) -> Dictionary:
	var r := demi_section(z)
	var pts := PackedVector2Array()
	for k in range(r.size() - 1, -1, -1):
		pts.append(Vector2(-r[k].x, r[k].y))
	pts.append_array(r)
	var n := r.size()
	# le milieu du fond reste ouvert (le plancher le ferme), sauf aux deux bouts : la section s'y referme en pointe, et
	# l'ouverture se verrait de face comme un triangle noir au-dessus de la plaque
	var saut := [] if z > zf - 0.14 or z < zr + 0.14 else [n - 1]
	if epaule:
		# points 20 à 26 de la demi-section : clés 10 à 13 (haut de la tôle, au-dessus de la ceinture)
		for j in range(0, n - 20):
			saut.append(j)
			saut.append(2 * n - 2 - j)
	return {"z": z, "pts": pts, "ferme": not ouvert, "saut": saut}


## Abscisse x de la tôle du flanc à la hauteur y (côté +x).
func x_flanc(z: float, y: float) -> float:
	var cle := Vector2(z, y)
	if not _memo_flanc.has(cle):
		_memo_flanc[cle] = _x_flanc(z, y)
	return _memo_flanc[cle]


## Les deux côtés de la voiture demandent les mêmes points : mémoire des mesures de tôle, vidée à la fin de la construction.
var _memo_flanc := {}
var _memo_bout := {}
var _memo_long := {}


## Des dictionnaires neufs : vidé par clear(), un dictionnaire garde toute sa place. Les tables des deux bouts se recalculent si un kit
## de tuning les redemande.
func oublier_mesures() -> void:
	_memo_flanc = {}
	_memo_bout = {}
	_memo_long = {}
	_memo_demi = {}
	_tables = {}


func _x_flanc(z: float, y: float) -> float:
	var r := demi_section(z)
	var best := 0.0
	for k in r.size() - 1:
		var a := r[k]
		var b := r[k + 1]
		if (y >= a.y and y <= b.y) or (y <= a.y and y >= b.y):
			var dy := b.y - a.y
			var t := (y - a.y) / (dy if dy != 0.0 else 1.0)
			return a.x + (b.x - a.x) * t
		best = maxf(best, a.x)
	return best


# ═══════════ Capot (zone) et tranches de la coque (§5) ═══════════

func _zone_capot() -> void:
	lid_lo = zr + L * (1.0 - float(sh.get("lidR", 0.93))) if rear_lid else zc
	lid_hi = zrb - 0.02 if rear_lid else zf - 0.13


## Abscisses des tranches : régulières (plus serrées aux bouts) + autour des passages de roue et du capot.
func tranches() -> PackedFloat32Array:
	var ens := {}
	var N := roundi(L * 18.0)
	for k in N + 1:
		ens[snappedf(zr + L * (0.5 - 0.5 * cos(PI * k / N)), 0.0001)] = true
	for r: Array in roues:
		var R := arch_r(r[1])
		# dans l'arche : une tranche à chaque point de l'arrondi, les mêmes que le pare-boue (FlancsVoiture.coquilles_de_roue)
		for z: float in ens.keys():
			if absf(z - float(r[0])) < R + 0.002:
				ens.erase(z)
		for k in ARCHE + 1:
			ens[snappedf(float(r[0]) + R * cos(PI * k / ARCHE), 0.0001)] = true
		for s: float in [-1.0, 1.0]:
			for e: float in [0.001, 0.03, 0.06]:
				ens[snappedf(float(r[0]) + s * (R + e), 0.0001)] = true
	for e: float in [-0.003, 0.0, 0.003]:
		ens[snappedf(lid_lo + e, 0.0001)] = true
		ens[snappedf(lid_hi + e, 0.0001)] = true
	if sh.has("pare_chocs"):
		for e: float in [-0.004, 0.0, 0.002, 0.006, 0.013, 0.024, 0.04]:
			ens[snappedf(zf - float(sh.pare_chocs[0]) - e, 0.0001)] = true
			ens[snappedf(zr + float(sh.pare_chocs[2]) + e, 0.0001)] = true
	# les deux bouts exactement à zr et zf (l'arrondi au dixième de millimètre pourrait les faire sortir de la caisse)
	ens.erase(snappedf(zr, 0.0001))
	ens.erase(snappedf(zf, 0.0001))
	ens[zr] = true
	ens[zf] = true
	var liste: Array = ens.keys().filter(func(z: float) -> bool:
		return z >= zr and z <= zf and (z - zr < 0.0001 or zf - z < 0.0001 or (z - zr > 0.005 and zf - z > 0.005)))
	liste.sort()
	return PackedFloat32Array(liste)


# ═══════════ Toit et habitacle (§7) ═══════════

## Profil de l'habitacle à l'abscisse z (gz de js/44b).
class Toit:
	var z: float
	var y0: float
	var yR: float
	var wg: float
	var wt: float
	var h: float
	var cc: float
	var sag: float
	var yW: float


func roof_y(z: float) -> float:
	return toit.y(z)


## Avancée maximale (z) d'une pièce sous le capot à x de l'axe : l'arrondi du nez en plan, moins 3 cm. Sans quoi un bocal ou une
## batterie perce la face des nez ronds.
func z_sous_le_nez(x: float) -> float:
	var w := clampf((absf(x) + 0.035) / hw, 0.0, 0.995)
	var d := _eF * (1.0 - pow(1.0 - pow(w, _nF), 1.0 / _nF))
	return zf - d - (float(sh.pare_chocs[0]) if sh.has("pare_chocs") else 0.0) - 0.03


## Rentre sous le nez les sommets d'une géométrie du compartiment moteur (moteur à l'avant).
func rentrer_sous_le_nez(g: GeoVoiture) -> void:
	for j in g.p.size():
		var v := g.p[j]
		if v.z > zf - _eF - 0.15:
			v.z = minf(v.z, z_sous_le_nez(v.x))
			g.p[j] = v


## Point du dessus de l'habitacle (pare-brise, toit, lunette) à x de l'axe, écarté de `e` m selon la normale : sur une lunette presque
## droite, un écart vertical ferait dépasser le verre au-dessus du toit.
func point_dessus(x: float, z: float, e: float) -> Vector3:
	var pente := (roof_y(z + 0.006) - roof_y(z - 0.006)) / 0.012
	var k := sqrt(1.0 + pente * pente)
	return Vector3(x, dessus_y(gz(z), x) + e / k, z - e * pente / k)


## z à la part s de la longueur de la ligne de toit entre za et zb (les points restent réguliers quand elle est raide) ; `retrait` :
## décalage en mètres le long de cette ligne, compté depuis za.
func z_le_long(za: float, zb: float, s: float, retrait: float = 0.0) -> float:
	var n := 40
	var pas := (zb - za) / n
	var cle := Vector2(za, zb)
	if not _memo_long.has(cle):
		var c := PackedFloat32Array([0.0])
		for k in n:
			var a := za + pas * k
			c.append(c[k] + Vector2(pas, roof_y(a + pas) - roof_y(a)).length())
		_memo_long[cle] = c
	var cumul: PackedFloat32Array = _memo_long[cle]
	var but := s * cumul[n] + retrait
	if but <= 0.0:
		return za + signf(pas) * but
	for k in n:
		if but <= cumul[k + 1]:
			return za + pas * (k + (but - cumul[k]) / maxf(1e-6, cumul[k + 1] - cumul[k]))
	return zb + signf(pas) * (but - cumul[n])


func gz(z: float) -> Toit:
	var g := Toit.new()
	g.z = z
	var wf := end_f(z).x
	var t := top(z)
	g.y0 = t - 0.015
	g.yR = maxf(toit.y(z), t)
	g.wg = ((hw - 0.012) * (1.0 - _cintre) - 0.01) * wf
	g.h = g.yR - g.y0
	g.wt = g.wg * lerpf(1.0, _roofW, sstep(0.0, 0.3, g.h))
	g.cc = minf(_arete, maxf(0.002, g.h) * 0.35)
	g.sag = minf(_bombe_toit, g.h * 0.4)
	g.yW = g.yR - g.sag - g.cc
	return g


## Hauteur du dessus du toit à la distance x de l'axe (bombé en travers).
func toit_y(g: Toit, x: float) -> float:
	return g.yR - g.sag * pow(x / maxf(0.1, g.wt), 2)


## Hauteur réelle du dessus de l'habitacle à la distance x de l'axe : bombé du toit, puis arrondi d'arête près du bord
## (toit_y seul ignore l'arête : une pièce posée au bord flotterait).
func dessus_y(g: Toit, x: float) -> float:
	var ax := absf(x)
	var y := toit_y(g, minf(ax, g.wt))
	var xc := g.wt - g.cc
	if ax > xc:
		var a := clampf((ax - xc) / maxf(g.cc, 0.001), 0.0, 1.0)
		y -= g.cc * (1.0 - sqrt(maxf(0.0, 1.0 - a * a)))
	return y


## x de la paroi latérale de l'habitacle à la hauteur y.
func x_habitacle(g: Toit, y: float) -> float:
	var t := clampf((y - g.y0) / maxf(1e-4, g.yW - g.y0), 0.0, 1.0)
	return g.wg + (g.wt - g.wg) * t + 0.012 * sin(PI * t)


## Demi-largeur du pare-brise et de la lunette : le verre recouvre d'un centimètre le bord de l'ouverture.
func demi_vitre(g: Toit) -> float:
	var large := lerpf(g.wg - 0.07, g.wt - 0.055, sstep(0.0, 0.25, g.h))
	return maxf(0.08, maxf(large, minf(g.wt - g.cc + 0.01, g.wt - 0.004)))


## Demi-largeur de la tôle ou du vitrage à cette hauteur, et hauteur du dessus à cette distance de l'axe : ce que
## l'habitacle ne doit jamais dépasser.
func demi_largeur_en(z: float, y: float) -> float:
	if z > zrb and z < zc:
		var g := gz(z)
		if y > g.y0:
			return x_habitacle(g, y)
	return x_flanc(z, y)


func dessus_en(z: float, x: float) -> float:
	return dessus_y(gz(z), x) if z > zrb and z < zc else top(z)


## Le point p, ramené à `jeu` à l'intérieur du flanc et du toit.
func dans_l_habitacle(p: Vector3, jeu: float) -> Vector3:
	var y := minf(p.y, dessus_en(p.z, p.x) - jeu)
	return Vector3(signf(p.x) * minf(absf(p.x), demi_largeur_en(p.z, y) - jeu), y, p.z)


func win_top(z: float) -> float:
	var y := maxf(toit.y(z) - _bombe_toit - 0.05, ybw_z(z) + 0.03)
	if not sh.has("vitre_ar"):
		return y
	# contour propre au modèle : le bord arrière de la vitre est une ligne inclinée qui part de la ceinture (sh.vitre_ar : sa pente) ;
	# faible, la vitre finit en pointe ; forte, le montant est presque droit
	var bas := ybw_z(z)
	return maxf(bas + 0.001, minf(minf(y, toit.y(z) - _bombe_toit - 0.03), ybw_z(zE) + 0.004 + (z - zE) * float(sh.vitre_ar)))


## Bas des vitres latérales à l'abscisse z : la ceinture peut remonter vers l'arrière (retouche Godot « ceinture_montante »,
## en mètres, atteinte au bout de la vitre ; Thalie V, 28, Galet).
func ybw_z(z: float) -> float:
	var m := float(sh.get("ceinture_montante", 0.0))
	if m == 0.0 or zS - zE < 0.1:
		return ybw
	var t := clampf((zS - z) / (zS - zE), 0.0, 1.0)
	return ybw + m * pow(t, float(sh.get("ceinture_galbe", 2.0)))


func side_x(z: float, y: float) -> float:
	return x_habitacle(gz(z), y) + 0.0135


func _ligne_de_toit() -> void:
	# hayon presque droit : pas de galbe marqué, la ligne ferait un ventre au-dessus du pied de lunette
	var galbe := lerpf(minf(float(sh.rb), 0.5), float(sh.rb), sstep(0.2, 0.45, zRr - zrb))
	var pts := PackedVector2Array([
		Vector2(zrb, top(zrb)),
		Vector2(lerpf(zrb, zRr, 0.25), lerpf(top(zrb), H, galbe)),
		Vector2(zRr, float(sh.vr) * H if sh.has("vr") else H - 0.03 - float(sh.descend)),
		Vector2(uz(float(sh.crete)) if sh.has("crete") else lerpf(zRr, zRf, 0.62 if float(sh.descend) > 0.0 else 0.5), H),
		Vector2(zRf, minf(H - 0.012, float(sh.vf) * H) if sh.has("vf") else H - 0.012),
		Vector2(lerpf(zRf, zc, 0.55), lerpf(H - 0.012, top(zc), 0.4 + float(sh.fb) * 0.2)),
		Vector2(zc, top(zc)),
	])
	if bool(sh.get("toit_en_arc", false)):
		# point d'appui à mi-chemin entre l'arrière du toit et son point haut (parabole) : sans lui, un toit plat qui
		# finit en hayon vertical ondule de quelques millimètres
		var ar: Vector2 = pts[2]
		var haut: Vector2 = pts[3]
		pts.insert(3, Vector2((ar.x + haut.x) * 0.5, ar.y + (haut.y - ar.y) * 0.75))
	toit = CourbeLisse.fonction(pts)


## Bas des vitres, début et fin de la vitre latérale, montants de porte.
func _zone_vitree() -> void:
	_ligne_de_toit()
	z_lun_haut = z_le_long(zRr, zrb, 0.0, 0.035)
	z_lun_bas = z_le_long(zRr, zrb, 1.0, -0.045)
	ybw = hb + 0.028
	var z_s := zc
	var seuil := 0.075 if sh.has("vitre_ar") else 0.15      # vitre qui commence en pointe au pied du montant
	while z_s > zRf and toit.y(z_s) < ybw + seuil:
		z_s -= 0.01
	z_s -= 0.04
	var z_e := zrb
	while z_e < zRr and toit.y(z_e) < ybw + 0.15:
		z_e += 0.01
	z_e += float(sh.cp)
	# custode : la vitre latérale s'arrête `custode` m en avant de la fin du toit
	z_e = maxf(z_e, zRr + float(sh.custode))
	if sh.get("vitres_avant_seules", false):
		z_e = maxf(z_e, uz(float(sh.pill[0])) + 0.055)      # utilitaire tôlé : rien derrière la porte avant
	zS = z_s
	zE = z_e
	pilier_z = PackedFloat32Array()
	if int(car.get("doors", 5)) > 3:
		for u: float in sh.get("pill", []):
			pilier_z.append(uz(u))


## Hauteurs des 6 points du flanc de l'habitacle et présence de la vitre.
func hauteurs_du_flanc(g: Toit) -> Array:
	var haut := g.yW
	if haut < ybw + 0.08:
		var ys := PackedFloat32Array()
		for k in 6:
			ys.append(g.y0 + maxf(0.002, haut - g.y0) * k / 5.0)
		return [ys, false]
	var yb := ybw_z(g.z)
	var yw := clampf(win_top(g.z), yb + (0.001 if sh.has("vitre_ar") else 0.03), haut - 0.003)
	return [PackedFloat32Array([g.y0, yb, yw, lerpf(yw, haut, 0.4), lerpf(yw, haut, 0.75), haut]), true]


## Tronçons du pourtour de l'habitacle laissés vides : baies vitrées (côtés, pare-brise, lunette) ; montants pleins.
func baies(z: float, nd: int, vitre_ok: bool) -> Array:
	var saut := [nd - 1]
	if not vitre_ok:
		return saut
	var dans_baie := z > zE + 0.01 and z < zS - 0.01
	for b in pilier_z:
		if absf(z - b) < 0.055:
			dans_baie = false
	if dans_baie:
		saut.append_array([nd + 1, nd - 3])
	var ma := minf(0.04, (zc - zRf) * 0.2)
	var sur_toit: bool = (z > zRf + ma and z < zc - ma) or (z > z_lun_bas + 0.0002 and z < z_lun_haut - 0.0002 and not sh.get("tole_arriere", false))
	if sur_toit:
		for k in range(11, nd - 1):   # à partir de la fin de l'arrondi d'arête : le montant monte jusque sous le verre (demi_vitre)
			saut.append_array([nd + k, nd - 2 - k])
		saut.append(2 * nd - 1)
	return saut


func anneau_habitacle(z: float) -> Dictionary:
	var g := gz(z)
	var demi := PackedVector2Array()
	var fl := hauteurs_du_flanc(g)
	for y: float in fl[0]:
		demi.append(Vector2(x_habitacle(g, y), y))
	var xc := g.wt - g.cc
	for k in range(1, 7):
		var a := k / 6.0 * PI * 0.5
		var x := xc + g.cc * cos(a)
		demi.append(Vector2(x, toit_y(g, minf(x, g.wt)) - g.cc * (1.0 - sin(a))))
	for k in range(1, 4):
		var x := xc * (1.0 - k / 4.0)
		demi.append(Vector2(x, toit_y(g, x)))
	var pts := PackedVector2Array()
	for k in range(demi.size() - 1, -1, -1):
		pts.append(Vector2(-demi[k].x, demi[k].y))
	pts.append_array(demi)
	return {"z": z, "pts": pts, "ferme": true, "saut": baies(z, demi.size(), fl[1])}


# ═══════════ Faces avant et arrière : où poser feux, calandre, plaques (§9) ═══════════

## Table de sections espacées de 4 mm depuis le bout (avant ou arrière) : [[d, demi, bas, haut], …].
func table_bout(front: bool) -> Array:
	if _tables.has(front):
		return _tables[front]
	var E := (_eF if front else _eR) + 0.06
	var tab := []
	var d := 0.0
	var plancher := 9.0
	while d <= E:
		var z := zf - d if front else zr + d
		var demi := demi_section(z)
		# porte-à-faux court (Piccola, Hana, Avril) : on s'arrête au passage de roue, dont la voûte n'est pas la face
		plancher = minf(plancher, demi[0].y)
		if demi[0].y > plancher + 0.02:
			break
		tab.append([d, demi, demi[0].y, demi[demi.size() - 1].y])
		d += 0.004
	_tables[front] = tab
	return tab


const PAS_LARGEUR := 0.003

## Demi-largeur d'une section tous les PAS_LARGEUR m de hauteur (calculée au premier besoin) : la recherche d'un point sur les faces avant
## et arrière la relit des milliers de fois.
static func _demi_largeurs(row: Array) -> PackedFloat32Array:
	var r: PackedVector2Array = row[1]
	var bas: float = row[2]
	var n := maxi(2, ceili((float(row[3]) - bas) / PAS_LARGEUR) + 1)
	var l := PackedFloat32Array()
	l.resize(n)
	var k := 0
	for i in n:
		var y := minf(bas + i * PAS_LARGEUR, row[3])
		while k < r.size() - 2 and r[k + 1].y < y:
			k += 1
		var a := r[k]
		var b := r[k + 1]
		var dy := b.y - a.y
		l[i] = lerpf(a.x, b.x, clampf((y - a.y) / dy, 0.0, 1.0)) if dy > 1e-6 else a.x
	return l


## Marge (m) du point (xa, y) à l'intérieur de la section : positive = dans la tôle.
static func marge_section(row: Array, xa: float, y: float) -> float:
	var bas: float = row[2]
	var haut: float = row[3]
	if y < bas or y > haut:
		return minf(y - bas, haut - y)
	if row.size() < 5:
		row.append(_demi_largeurs(row))
	var l: PackedFloat32Array = row[4]
	var q := (y - bas) / PAS_LARGEUR
	var k := mini(int(q), l.size() - 2)
	var x := lerpf(l[k], l[k + 1], minf(1.0, q - k))
	return minf(x - xa, minf(y - bas, haut - y))


## z de la surface (face avant ou arrière) au point (xa = |x|, y).
func z_bout(front: bool, xa: float, y: float) -> float:
	var cle := Vector3(xa, y, 1.0 if front else 0.0)
	if not _memo_bout.has(cle):
		_memo_bout[cle] = _z_bout(front, xa, y)
	return _memo_bout[cle]


func _z_bout(front: bool, xa: float, y: float) -> float:
	var tab := table_bout(front)
	var lo := 0
	var hi := tab.size() - 1
	if marge_section(tab[hi], xa, y) < 0.0:
		return zf - float(tab[hi][0]) if front else zr + float(tab[hi][0])
	while hi - lo > 1:
		var m := (lo + hi) >> 1
		if marge_section(tab[m], xa, y) >= 0.0:
			hi = m
		else:
			lo = m
	var a := marge_section(tab[lo], xa, y)
	var b := marge_section(tab[hi], xa, y)
	var t := clampf(-a / (b - a), 0.0, 1.0) if b - a > 1e-9 else 1.0
	var d := lerpf(float(tab[lo][0]), float(tab[hi][0]), t)
	return zf - d if front else zr + d


## Hauteur de la tôle à la distance xa de l'axe (partie haute de la section).
static func haut_a(row: Array, xa: float) -> float:
	var r: PackedVector2Array = row[1]
	for k in range(r.size() - 1, 0, -1):
		if r[k - 1].x >= xa and r[k].x <= xa:
			var dx := r[k - 1].x - r[k].x
			var t := (xa - r[k].x) / (dx if dx != 0.0 else 1.0)
			return r[k].y + (r[k - 1].y - r[k].y) * t
	return row[3]


## Ramène (xa, y) à l'intérieur de la section pleine, pour qu'un feu ne déborde jamais de la caisse.
func dans_la_tole(front: bool, xa: float, y: float) -> Vector2:
	var tab := table_bout(front)
	var row: Array = tab[tab.size() - 1]
	var r: PackedVector2Array = row[1]
	# largeur au-dessus du point seulement : sous des hanches marquées, le bas du bouclier est plus large et attirerait le feu vers le sol
	var xmax := 0.0
	for q in r:
		if q.y >= y:
			xmax = maxf(xmax, q.x)
	var yc := clampf(y, float(row[2]) + 0.01, haut_a(row, minf(xa, xmax)) - 0.012)
	var x := 0.0
	for k in r.size() - 1:
		var a := r[k]
		var b := r[k + 1]
		if (yc >= a.y and yc <= b.y) or (yc <= a.y and yc >= b.y):
			var dy := b.y - a.y
			x = a.x + (b.x - a.x) * (yc - a.y) / (dy if dy != 0.0 else 1.0)
			break
	return Vector2(minf(xa, maxf(0.02, x - 0.012)), yc)


# ═══════════ Mesure : enfoncement dans la tôle (§8b) ═══════════

## Profondeur (m) dont le point s'enfonce dans la coque ou dans l'habitacle ; 0 s'il est dehors.
## Le capot (zone ouverte au-dessus de ±62 % de la demi-largeur) n'est pas compté : on y voit le moteur.
func profondeur(x: float, y: float, z: float) -> float:
	var xa := absf(x)
	var pr := 0.0
	if z < zf and z > zr:
		var demi := demi_section(z)
		var row := [0.0, demi, demi[0].y, demi[demi.size() - 1].y]
		var m := marge_section(row, xa, y)
		var sous_capot := z >= lid_lo and z <= lid_hi and xa < 0.62 * half_w(z) and y > top(z) - 0.1
		if m > 0.0 and not sous_capot:
			pr = m
	if y > hb and z < zc and z > zrb:
		var g := gz(z)
		var dehors := x_habitacle(g, y)
		var ty := toit_y(g, minf(xa, g.wt))
		if y < ty - 0.001 and xa < g.wt - g.cc and y > g.y0 + 0.01:
			pr = maxf(pr, ty - y)
		elif y > g.y0 + 0.02 and y < g.yW and xa < dehors:
			pr = maxf(pr, dehors - xa)
	return pr
