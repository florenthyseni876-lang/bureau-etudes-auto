class_name PhysiqueVoiture
extends RefCounted
## Physique de conduite : modèle « bicyclette » à deux essieux.
##
## Portage de js/40p-meca-physique.js (MWPHYS), la référence du gameplay :
##  · force motrice réelle (GroupeMotopropulseur), inertie, traînée ;
##  · adhérence saturante (tanh) par essieu avec cercle d'adhérence ;
##  · transfert de charge longitudinal (frein/accélération) et réduction d'adhérence en virage ;
##  · braquage progressif au clavier, angle limité à haute vitesse, rayon de braquage réel (≈ 5 m, soit ≈ 10 m de diamètre) ;
##  · aides : anti-patinage, correcteur de trajectoire, freinage stable ;
##  · frein à main : l'arrière perd l'essentiel de son adhérence.
##
## Conventions (comme la version web) : x vers l'est, z vers le sud ; cap `ry` : l'avant est (sin ry, 0, cos ry) ;
## la gauche est (cos ry, 0, −sin ry). u = vitesse avant (m/s), w = vitesse latérale vers la gauche, r = lacet (rad/s, + à gauche).
## Dans Godot, rotation.y = ry place l'axe +Z local de la voiture vers l'avant et +X vers la gauche.

const G := 9.81
const MOTRICITE := 1.15
const COUPURE_MAXI := 0.35
const VIRAGE_VISE := 0.88

# ── Gabarit ──
var m := 1250.0
var L := 4.26
var W := 1.80
var H := 1.45
var WB := 2.64
var a := 1.05            ## centre de gravité → essieu avant (m)
var b := 1.58            ## centre de gravité → essieu arrière (m)
var Iz := 2500.0
var h := 0.49            ## hauteur du centre de gravité (m)
var mu := 0.97
var raideur := 11.0
var sous_virage := 1.18
var traction := "fwd"
var delta_max := 0.49    ## braquage maxi des roues (rad)
var brk := 1.0
var appui := 0.0          ## appui aérodynamique (ailerons)
var lsd := 0.0            ## autobloquant (0..0,3)
var gmp: GroupeMotopropulseur

# ── État ──
var x := 0.0
var z := 0.0
var ry := 0.0
var u := 0.0
var w := 0.0
var r := 0.0
var steer := 0.0         ## angle réel des roues (rad, + à gauche)
var volant := 0.0        ## position du volant (−1..1, + à droite)
var ax := 0.0            ## accélérations lissées (transfert de charge, inclinaison de la caisse)
var ay := 0.0
var slip := 0.0          ## glissement des pneus (0 = adhérence, 1 = limite)


static func lisse(a0: float, b0: float, xv: float) -> float:
	var t := clampf((xv - a0) / (b0 - a0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Gabarit d'après une fiche de voiture :
## {L, W, H, WB, mass, ch, nm, rpm, fuel, turbo, ccm, gb, gears, kind, tyre, drive}
## Gabarit d'après une fiche AU FORMAT DU CATALOGUE WEB (Catalogues.voiture(id)) et des réglages facultatifs
## (MW.drv : {vm, acc, brk, turn, eng, mass, ch, nm, grip, trac, gc, demul, trainee, appui, libre, degrade}).
## Portage de MWPHYS.spec (js/40p). Écart volontaire : si la fiche a un champ « braquage » (diamètre entre trottoirs,
## en m), l'angle maxi des roues en découle ; sinon, règle de la version web.
static func creer(fiche: Dictionary, reglages: Dictionary = {}) -> PhysiqueVoiture:
	var p := PhysiqueVoiture.new()
	var r := {"vm": 0.0, "acc": 1.0, "brk": 1.0, "turn": 1.0, "eng": 1.0}
	r.merge(reglages, true)
	# mode dégradé d'une panne (js/63b) : moins de puissance, vitesse plafonnée, adhérence ou freinage réduits
	var deg: Dictionary = r.get("degrade", {})
	if not deg.is_empty():
		r.eng = float(r.eng) * float(deg.get("eng", 1.0))
		var vm_deg := float(deg.get("vm", 0.0))
		if vm_deg > 0.0:
			r.vm = minf(float(r.vm), vm_deg) if float(r.vm) > 0.0 else vm_deg
		r.brk = float(r.brk) * float(deg.get("brk", 1.0))
	p.L = float(fiche.get("L", 4.2))
	p.W = float(fiche.get("W", 1.75))
	p.H = float(fiche.get("H", 1.45))
	p.WB = float(fiche.get("WB", p.L * 0.62))
	p.m = float(r.get("mass", fiche.get("mass", 1250.0)))
	p.traction = str(fiche.get("drive", "fwd"))
	p.a = p.WB * (1.0 - part_avant(fiche))
	p.b = p.WB - p.a
	var serie := adherence_pneus(fiche) * float(deg.get("grip", 1.0))
	if r.has("grip"):
		p.mu = clampf(serie * float(r.grip), 0.7, 1.6)
	else:
		p.mu = clampf(serie * (1.0 + 0.22 * (float(r.turn) - 1.0) + 0.1 * (float(r.brk) - 1.0)), 0.7, 1.5)
	# centre de gravité : plus bas si la caisse est abaissée (js/58)
	var decalage_gc := 0.0
	if r.has("gc") and fiche.has("gc"):
		decalage_gc = (float(r.gc) - float(fiche.gc) * 100.0) / 100.0
	p.h = clampf(maxf(0.45, p.H * 0.34) + decalage_gc, 0.35, 0.8)
	p.Iz = p.m * (p.L * p.L + p.W * p.W) / 12.0 * 1.15
	p.brk = float(r.brk)
	p.appui = float(r.get("appui", 0.0))
	p.lsd = clampf(float(r.get("trac", 0.0)), 0.0, 0.3)
	p.raideur = 11.0 * clampf(float(r.turn), 0.7, 1.8)
	if fiche.has("braquage"):
		var r_ext := float(fiche.braquage) * 0.5
		var voie := p.W - 0.26
		var r_ar := sqrt(maxf(1.0, r_ext * r_ext - p.WB * p.WB)) - voie * 0.5 - 0.1
		p.delta_max = atan(p.WB / maxf(2.0, r_ar))
	else:
		p.delta_max = atan(p.WB / clampf(1.25 + 1.4 * p.WB, 4.6, 5.3))
	# groupe motopropulseur : puissance de la fiche, ou des réglages ; « acc » ne joue que sans « ch » (js/40p)
	var r_gmp := r.duplicate()
	r_gmp.eng = float(r.eng) * (1.0 if r.has("ch") else float(r.acc))
	p.gmp = GroupeMotopropulseur.creer(fiche, r_gmp)
	return p


## Part de la masse sur l'essieu avant selon l'architecture (js/40p partAvant).
static func part_avant(fiche: Dictionary) -> float:
	match str(fiche.get("loc", "front")):
		"rear":
			return 0.40
		"mid":
			return 0.44
	return 0.53 if fiche.get("drive", "fwd") == "rwd" else 0.60


## Adhérence de série selon la largeur des pneus (arrière si différente) : 0,95 pour un 195, ≈ 1,1 pour un 275.
static func adherence_pneus(fiche: Dictionary) -> float:
	var largeur := 195.0
	var re := RegEx.new()
	re.compile("^(\\d+)/")
	var mt := re.search(str(fiche.get("tyreR", fiche.get("tyre", ""))))
	if mt:
		largeur = float(mt.get_string(1))
	return clampf(0.95 + (largeur - 195.0) * 0.002, 0.92, 1.12)


func placer(px: float, pz: float, pry: float) -> void:
	x = px
	z = pz
	ry = pry
	u = 0.0
	w = 0.0
	r = 0.0
	steer = 0.0
	volant = 0.0
	ax = 0.0
	ay = 0.0
	slip = 0.0
	gmp.reinitialiser()


func vitesse_kmh() -> float:
	return absf(u) * 3.6


# ═══════════ Efforts des pneus ═══════════

## Force latérale d'un essieu : saturante, avec cercle d'adhérence.
static func force_laterale(rd: float, fz: float, glissement: float, fx: float, mu_e: float) -> float:
	var limite := mu_e * fz
	var reste := sqrt(maxf(1.0, limite * limite - fx * fx))
	return -reste * tanh(rd * fz * glissement / reste)


## Correcteur de trajectoire (type ESP) : couple de rappel vers la trajectoire voulue.
func _correction_lacet(delta: float, freine: bool) -> float:
	var r_voulue := u * tan(delta) / (WB * (1.0 + 0.0009 * u * u))
	var ecart := r - r_voulue
	var exces := absf(ecart) - 0.12
	var correction := 0.0
	if exces > 0.0:
		correction -= signf(ecart) * minf(exces * 7.0, 2.6)
	if absf(w) > 1.2:
		correction += signf(w) * signf(u) * minf((absf(w) - 1.2) * 1.5, 1.5)
	if freine and absf(delta) < 0.03:
		correction -= 4.0 * r
	return correction


## Volant : au clavier (−1, 0, 1) il tourne progressivement ; à la manette, il suit le stick (même lissage, très court).
func _suivre_volant(cible_volant: float, dt: float) -> void:
	var cible := clampf(cible_volant, -1.0, 1.0)
	var revient := absf(cible) < absf(volant) or cible * volant < 0.0
	var vit := 9.0 if revient else 6.0
	volant += clampf(cible - volant, -vit * dt, vit * dt)


## Force motrice demandée aux roues.
func _force_motrice(gaz: float, dt: float) -> Dictionary:
	var res := gmp.force(u, gaz, dt)
	if gaz > 0.05 and u > -0.3:
		return {"f": res.f, "masse": res.masse, "moteur": true}
	if gaz < -0.05 and u <= 0.4:
		# marche arrière : lente, limitée à une vingtaine de km/h
		var f := -m * 2.6 * -gaz * (1.0 - minf(1.0, absf(minf(u, 0.0)) / 6.0))
		return {"f": f, "masse": res.masse, "moteur": true}
	return {"f": 0.0 if gaz < -0.05 else res.f, "masse": res.masse, "moteur": false}


static func _plafond_anti_patinage(limite: float, fy_demande: float, demande: float, glisse: float) -> float:
	var reste := sqrt(maxf(0.0, limite * limite - fy_demande * fy_demande))
	var plancher := (1.0 - COUPURE_MAXI) * minf(demande, limite) * (1.0 - glisse)
	return maxf(reste * 0.98, plancher)


static func _glisse_essieu(alpha: float, rd: float, mu_e: float) -> float:
	return clampf((absf(alpha) * rd / mu_e - 1.0) / 0.6, 0.0, 1.0)


## Angle maxi des roues à la vitesse v : minimum doux entre la butée et l'angle « au bord de l'adhérence ».
func angle_braquage(v: float) -> float:
	var ay_vise := VIRAGE_VISE * mu * G
	var k := VIRAGE_VISE
	var ecart_derive := mu / raideur * 0.5 * log((1.0 + k) / (1.0 - k)) * (1.0 - 1.0 / sous_virage)
	var au_bord := WB * ay_vise / maxf(0.5, v * v) + ecart_derive
	return pow(pow(delta_max, -4.0) + pow(au_bord, -4.0), -0.25)


## Un sous-pas d'intégration (≈ 4 ms).
func _sous_pas(entree: Dictionary, dt: float) -> void:
	var gaz: float = entree.get("gaz", 0.0)
	var frein_main: bool = entree.get("frein", false)
	var aides: bool = entree.get("aides", true)
	var vitesse_abs := absf(u)
	var sens := 1.0 if u >= -0.2 else -1.0

	var dmax := angle_braquage(vitesse_abs)
	_suivre_volant(float(entree.get("volant", 0.0)), dt)
	var cible := -volant * dmax
	var increment := (4.5 if absf(cible) < absf(steer) else 3.0) * dt / (1.0 + vitesse_abs / 25.0)
	steer += clampf(cible - steer, -increment, increment)
	var delta := steer

	# charges sur les essieux : transfert longitudinal, réduction d'adhérence en virage
	var fz_avant0 := m * G * b / WB
	var fz_arriere0 := m * G * a / WB
	var transfert := m * ax * h / WB
	var charge_aero := 1.0 + appui * 2.2 * minf(1.6, (u * u) / 1600.0)
	var fz_avant := clampf(fz_avant0 - transfert, 0.15 * fz_avant0, 2.0 * fz_avant0) * charge_aero
	var fz_arriere := clampf(fz_arriere0 + transfert, 0.15 * fz_arriere0, 2.0 * fz_arriere0) * charge_aero
	var charge_laterale := minf(1.0, absf(ay) / (mu * G))
	var mu_eff := mu * (1.0 - 0.08 * charge_laterale * charge_laterale)
	var mu_arriere := mu_eff * (0.32 if frein_main else 1.0)

	var u_ref := sens * maxf(vitesse_abs, 1.5)
	var alpha_avant := atan2(w + a * r, absf(u_ref)) * sens - delta * sens
	var alpha_arriere := atan2(w - b * r, absf(u_ref)) * sens

	var fx_avant := 0.0
	var fx_arriere := 0.0
	var moteur := _force_motrice(gaz, dt)
	var f_moteur: float = moteur.f
	if f_moteur != 0.0:
		var rep := [0.4, 0.6] if traction == "awd" else ([0.0, 1.0] if traction == "rwd" else [1.0, 0.0])
		var motricite := MOTRICITE * (1.0 + lsd * 1.5)
		var plafond_av := motricite * mu_eff * fz_avant
		var plafond_ar := motricite * mu_arriere * fz_arriere
		if aides and f_moteur > 0.0:
			var ay_voulue := u * u * absf(tan(delta)) / (WB * (1.0 + 0.0009 * u * u))
			var dynamique := lisse(1.5, 4.0, vitesse_abs)
			var fy_av := maxf(dynamique * absf(force_laterale(raideur, fz_avant, alpha_avant, 0.0, mu_eff)), m * ay_voulue * b / WB)
			var fy_ar := maxf(dynamique * absf(force_laterale(raideur * sous_virage, fz_arriere, alpha_arriere, 0.0, mu_arriere)), m * ay_voulue * a / WB)
			var glisse_av := dynamique * _glisse_essieu(alpha_avant, raideur, mu_eff)
			var glisse_ar := dynamique * _glisse_essieu(alpha_arriere, raideur * sous_virage, mu_arriere)
			plafond_av = minf(plafond_av, motricite * _plafond_anti_patinage(mu_eff * fz_avant, fy_av, absf(f_moteur) * rep[0] / motricite, glisse_av))
			plafond_ar = minf(plafond_ar, motricite * _plafond_anti_patinage(mu_arriere * fz_arriere, fy_ar, absf(f_moteur) * rep[1] / motricite, glisse_ar))
		var signe := signf(f_moteur)
		fx_avant = signe * minf(absf(f_moteur) * rep[0], plafond_av)
		fx_arriere = signe * minf(absf(f_moteur) * rep[1], plafond_ar)
	if gaz < -0.05 and u > 0.4:
		var a_frein := 10.2 * brk * pow(1250.0 / m, 0.3) * -gaz
		var demande := m * a_frein
		fx_avant = -minf(demande * 0.62, mu_eff * fz_avant)
		fx_arriere = -minf(demande * 0.38, mu_arriere * fz_arriere)
	if frein_main:
		fx_arriere -= signf(u) * minf(m * 6.0, 0.9 * fz_arriere) * minf(1.0, vitesse_abs / 0.5)
	var resistance := gmp.trainee(m, u) * signf(u) * minf(1.0, vitesse_abs / 0.3)

	slip = maxf(absf(alpha_avant), absf(alpha_arriere)) / (mu_eff / raideur)
	var fy_avant := force_laterale(raideur, fz_avant, alpha_avant, fx_avant, mu_eff)
	var fy_arriere := force_laterale(raideur * sous_virage, fz_arriere, alpha_arriere, fx_arriere, mu_arriere)

	var cd := cos(delta)
	var sd := sin(delta)
	var frein_derive := lisse(1.0, 4.0, vitesse_abs)
	var force_avant_x := fx_avant * cd - fy_avant * sd * frein_derive
	var force_avant_y := fy_avant * cd + fx_avant * sd
	var masse_longi := m + (float(moteur.masse) if (moteur.moteur or gaz >= -0.05) else 0.0)
	var acc_u := (force_avant_x + fx_arriere - resistance) / masse_longi + w * r
	var acc_w := (force_avant_y + fy_arriere) / m - u * r
	var acc_r := (a * force_avant_y - b * fy_arriere) / Iz
	if aides and vitesse_abs > 4.0:
		acc_r += _correction_lacet(delta, gaz < -0.05)
	ax += (acc_u - ax) * minf(1.0, dt * 12.0)
	ay += ((acc_w + u * r) - ay) * minf(1.0, dt * 12.0)

	u += acc_u * dt
	w += acc_w * dt
	r += acc_r * dt

	if absf(u) < 0.05 and gaz == 0.0 and absf(fx_avant + fx_arriere) < 1.0:
		u = 0.0

	# modèle cinématique à basse vitesse (stabilité en manœuvre)
	var poids := lisse(1.5, 4.0, vitesse_abs)
	if poids < 1.0:
		var r_cine := u * tan(delta) / WB
		r = lerpf(r_cine, r, poids)
		w = lerpf(r_cine * b, w, poids)

	var s := sin(ry)
	var c := cos(ry)
	x += (u * s + w * c) * dt
	z += (u * c - w * s) * dt
	ry += r * dt


## Fait avancer l'état de dt secondes ; entree = {gaz (−1..1), volant (−1..1, droite +), frein (frein à main), aides}.
func pas(entree: Dictionary, dt: float) -> void:
	var n := maxi(1, ceili(dt / 0.004))
	var hh := dt / n
	for i in n:
		_sous_pas(entree, hh)


## Impulsion d'un choc de normale n (de l'obstacle vers la voiture), au point rc relatif au centre (monde, x/z).
## Renvoie la vitesse d'approche (m/s), 0 si la voiture s'éloignait déjà.
func impulsion(nx: float, nz: float, rcx: float, rcz: float, restitution: float = 0.2) -> float:
	var s := sin(ry)
	var c := cos(ry)
	var vx := u * s + w * c
	var vz := u * c - w * s
	var contact_x := vx + r * rcz
	var contact_z := vz - r * rcx
	var vn := contact_x * nx + contact_z * nz
	if vn >= 0.0:
		return 0.0
	var bras := rcz * nx - rcx * nz
	var j := -(1.0 + restitution) * vn / (1.0 / m + bras * bras / Iz)
	vx += j * nx / m
	vz += j * nz / m
	r = clampf(r + j * bras / Iz, -3.5, 3.5)
	var tx := -nz
	var tz := nx
	var vt := vx * tx + vz * tz
	vx -= vt * 0.12 * tx
	vz -= vt * 0.12 * tz
	u = vx * s + vz * c
	w = vx * c - vz * s
	return -vn


## Choc entre deux voitures : impulsion le long de la normale n (de b vers a, plan du sol), aux points de contact
## ra (depuis le centre de a) et rb (depuis le centre de b), en tenant compte des masses et des inerties de lacet :
## la quantité de mouvement est conservée, un choc décentré fait tourner les deux voitures. Renvoie la vitesse de choc (m/s).
static func choc_deux_voitures(a: PhysiqueVoiture, b: PhysiqueVoiture, nx: float, nz: float, ra: Vector2, rb: Vector2,
		restitution: float = 0.25) -> float:
	var va := a.vitesse_point(ra.x, ra.y)
	var vb := b.vitesse_point(rb.x, rb.y)
	var vn := (va.x - vb.x) * nx + (va.y - vb.y) * nz
	if vn >= 0.0:
		return 0.0
	var bras_a := ra.y * nx - ra.x * nz
	var bras_b := rb.y * nx - rb.x * nz
	var j := -(1.0 + restitution) * vn / (1.0 / a.m + 1.0 / b.m + bras_a * bras_a / a.Iz + bras_b * bras_b / b.Iz)
	a.appliquer_impulsion(j * nx, j * nz, bras_a)
	b.appliquer_impulsion(-j * nx, -j * nz, -bras_b)
	return -vn


## Vitesse (monde, x et z) d'un point de la caisse à (rcx, rcz) du centre (monde).
func vitesse_point(rcx: float, rcz: float) -> Vector2:
	var s := sin(ry)
	var c := cos(ry)
	return Vector2(u * s + w * c + r * rcz, u * c - w * s - r * rcx)


## Applique une impulsion (N·s, monde) ; bras = moment autour du centre (m) dans la convention de impulsion().
## Un peu de frottement de caisse à caisse freine le glissement tangentiel.
func appliquer_impulsion(jx: float, jz: float, bras: float) -> void:
	var s := sin(ry)
	var c := cos(ry)
	var vx := u * s + w * c + jx / m
	var vz := u * c - w * s + jz / m
	var jn := sqrt(jx * jx + jz * jz)
	r = clampf(r + jn * bras / Iz, -3.5, 3.5)
	if jn > 0.0:
		var tx := -jz / jn
		var tz := jx / jn
		var vt := vx * tx + vz * tz
		vx -= vt * 0.08 * tx
		vz -= vt * 0.08 * tz
	u = vx * s + vz * c
	w = vx * c - vz * s


# ═══════════ Mesures (tests et fiche technique) ═══════════

## Distance (m) pour passer de v0 (m/s) à l'arrêt, plein frein, ligne droite.
func simuler_freinage(v0: float) -> float:
	placer(0, 0, 0)
	u = v0
	var t := 0.0
	var depart := z
	while u > 0.05 and t < 20.0:
		pas({"gaz": -1.0, "volant": 0.0}, 0.02)
		t += 0.02
	return z - depart


## Rayon (m) du cercle décrit à vitesse constante v, volant à fond (à droite).
func simuler_rayon(v: float) -> float:
	placer(0, 0, 0)
	u = v
	var entree := {"gaz": 0.0, "volant": 1.0}
	var t := 0.0
	while t < 8.0:
		entree.gaz = 0.5 if u < v else 0.0
		pas(entree, 0.01)
		t += 0.01
	var vit := Vector2(u, w).length()
	return vit / absf(r) if absf(r) > 1e-4 else INF


## {t100, t50 (s), vmax (km/h)} en ligne droite, pied au plancher, aides actives.
func performances() -> Dictionary:
	placer(0, 0, 0)
	var t := 0.0
	var t50 := -1.0
	while u < 100.0 / 3.6 and t < 40.0:
		pas({"gaz": 1.0, "volant": 0.0}, 0.02)
		t += 0.02
		if t50 < 0.0 and u >= 50.0 / 3.6:
			t50 = t
	var vmax := 0.0
	var v := 5.0
	while v <= gmp.v_limite + 0.01:
		var meilleure := 0.0
		for k in gmp.rapports:
			var regime: float = v * k * 30.0 / PI
			if regime <= gmp.rouge * 1.005:
				meilleure = maxf(meilleure, gmp.couple(regime) * k * gmp.rendement)
		if meilleure > gmp.trainee(m, v):
			vmax = v
		v += 0.25
	return {"t100": t, "t50": t50 if t50 >= 0.0 else t, "vmax": minf(vmax, gmp.v_limite) * 3.6}
