class_name GroupeMotopropulseur
extends RefCounted
## Groupe motopropulseur (moteur, boîte, embrayage) de la voiture.
##
## Portage fidèle de js/40m-meca-moteur-boite.js (MWGMP) de la version web, qui reste la référence :
##  · courbe de couple : plateau (turbo et diesel dès 1 850 tr/min), puis puissance maxi jusqu'au régime de puissance,
##    qui retombe d'environ 12 % à la zone rouge ;
##  · boîte : rapports étagés pour atteindre la vraie vitesse maxi au régime de puissance sur le dernier rapport,
##    passages automatiques (près de la zone rouge pied au plancher, plus tôt en roulant tranquillement) ;
##  · embrayage au départ, inertie des pièces tournantes ajoutée à la masse, frein moteur, limiteurs.

const G := 9.81
const RHO := 1.2
const ROULEMENT := 0.012
const RAD := PI / 30.0   # tr/min → rad/s

## Temps de passage (s) et part de la force qui passe pendant le passage, selon le type de boîte.
const BOITES := {
	"man": {"passage": 0.25, "coupure": 0.0},
	"auto": {"passage": 0.24, "coupure": 0.45},
	"dct": {"passage": 0.12, "coupure": 0.8},
	"ev": {"passage": 0.0, "coupure": 1.0},
}

## Surface frontale × coefficient de traînée (m²) selon le type de caisse.
const SCX := {"citadine": 0.66, "berline": 0.62, "suv": 0.84, "utilitaire": 0.95, "sport": 0.6}

## Marques dont les voitures ne sont pas bridées à 250 km/h.
const SANS_LIMITEUR := ["Porsche", "Lamborghini", "Ferrari", "McLaren"]

# ── Caractéristiques (fixées à la création) ──
var ev := false             ## électrique : un seul rapport, couple plein dès l'arrêt
var diesel := false
var turbo := false
var p_max := 0.0          ## puissance maxi (W)
var c_max := 0.0          ## couple maxi (N·m)
var ralenti := 850.0      ## tr/min
var rpm_puissance := 6000.0
var rpm_couple := 1850.0
var rouge := 6500.0       ## zone rouge (tr/min)
var boite := "man"
var passage := 0.25       ## durée d'un passage de rapport (s)
var coupure := 0.0
var rendement := 0.88
var scx := 0.62
var appui := 0.0          ## appui aérodynamique (ailerons, js/58)
var r_roue := 0.31        ## rayon de roulement (m)
var inertie := 0.11       ## inertie du moteur (kg·m²)
var v_limite := 250.0 / 3.6
var v_haut := 60.0
var rapports: Array[float] = []   ## démultiplication globale : rad/s moteur par m/s de la voiture

# ── État (évolue à chaque pas) ──
var rapport := 1          ## 1..n, −1 = marche arrière
var rpm := 0.0
var en_passage := 0.0     ## temps restant du passage en cours (s)
var vers := 1             ## rapport visé par le passage
var attente := 0.0        ## délai avant un nouveau passage (s)
var manuel := false       ## boîte séquentielle au choix du conducteur (demander) ; sinon passages automatiques
var _u := 0.0             ## dernière vitesse vue par force()


static func lisse(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Rayon de roulement (m) d'après une taille de pneu « 205/55 R16 ».
static func rayon_pneu(taille: String) -> float:
	var re := RegEx.new()
	re.compile("(\\d+)/(\\d+)\\s*Z?R\\s*(\\d+)")
	var m := re.search(taille)
	if m == null:
		return 0.31
	return (float(m.get_string(3)) * 25.4 / 2.0 + float(m.get_string(1)) * float(m.get_string(2)) / 100.0) / 1000.0 * 0.97


## Crée le groupe d'après une fiche :
## {ch, nm, rpm, fuel ("essence"/"diesel"), turbo (bool), ccm, gb ("man"/"auto"/"dct"), gears, mass, kind, tyre}
## Crée le groupe d'après une fiche de voiture AU FORMAT DU CATALOGUE WEB (Catalogues.voiture(id), js/44) :
##   {mk, kind, drive, gb, gears, mass, tyre, ev, rapports, pont, eng: {ch, nm, rpm, rpmNm, fuel, asp, ccm}}
## et des réglages facultatifs (MW.drv de js/58 et js/63b) : {ch, nm, mass, vm (m/s), eng, demul, trainee, appui, libre,
## volantAllege}. Portage ligne à ligne de MWGMP.creer (js/40m).
static func creer(fiche: Dictionary, reglages: Dictionary = {}) -> GroupeMotopropulseur:
	var g := GroupeMotopropulseur.new()
	var e: Dictionary = fiche.get("eng", {})
	var r := reglages
	g.ev = bool(fiche.get("ev", false)) or e.get("fuel", "") == "electrique"
	g.diesel = e.get("fuel", "") == "diesel"
	g.turbo = str(e.get("asp", "")).contains("turbo")
	var ch := float(r.get("ch", e.get("ch", 90.0)))
	var masse := float(r.get("mass", fiche.get("mass", 1250.0)))
	var rpm_fiche := float(e.get("rpm", 4800.0 if g.diesel else 6000.0))
	var mult_moteur := clampf(float(r.get("eng", 1.0)), 0.0, 1.5)
	g.p_max = ch * 735.5 * mult_moteur
	g.c_max = float(r.get("nm", e.get("nm", ch * 1.7))) * mult_moteur
	g.ralenti = 0.0 if g.ev else (800.0 if g.diesel else 850.0)
	g.rpm_puissance = 14000.0 if g.ev else (rpm_fiche * 0.82 if g.diesel else rpm_fiche)
	g.rouge = 16000.0 if g.ev else (rpm_fiche if g.diesel else rpm_fiche + 500.0)
	var gb := str(fiche.get("gb", "man"))
	g.boite = "ev" if g.ev else (gb if BOITES.has(gb) else "man")
	g.rendement = 0.92 if g.ev else (0.84 if fiche.get("drive", "fwd") == "awd" else 0.88)
	g.scx = float(SCX.get(fiche.get("kind", ""), 0.64)) * (1.0 + 3.0 * float(r.get("trainee", 0.0)))
	g.appui = float(r.get("appui", 0.0))
	g.r_roue = rayon_pneu(str(fiche.get("tyre", "")))
	g.rpm_couple = float(e.get("rpmNm", 1850.0 if (g.diesel or g.turbo) else 0.62 * g.rpm_puissance))
	g.passage = float(BOITES[g.boite]["passage"])
	g.coupure = float(BOITES[g.boite]["coupure"])
	g.inertie = 0.06 if g.ev else clampf(0.12 * pow(float(e.get("ccm", 1600)) / 1600.0, 0.7), 0.07, 0.3) * (0.75 if r.get("volantAllege", false) else 1.0)
	# limiteur : 250 km/h chez la plupart des constructeurs, aucun chez les marques de supercars ; électriques bridées selon la puissance
	var libre := SANS_LIMITEUR.has(str(fiche.get("mk", ""))) or bool(r.get("libre", false))
	var limiteur := (minf(230.0, 118.0 + 0.0013 * ch * ch) / 3.6) if g.ev else ((360.0 if libre else 250.0) / 3.6)
	var vm_reglage := float(r.get("vm", 0.0))
	g.v_limite = minf(limiteur, vm_reglage) if vm_reglage > 0.0 else limiteur
	g.v_haut = minf(g.vitesse_maxi(masse), limiteur * (1.04 if g.ev else 1.25))
	var n := 1 if g.ev else clampi(int(fiche.get("gears", 5)), 4, 8)
	var demul := float(r.get("demul", 1.0))
	g.rapports.clear()
	if g.ev:
		g.rapports.append(g.rouge * RAD / (g.v_haut * 1.02))
		return g
	var reels: Array = fiche.get("rapports", [])
	if not reels.is_empty() and fiche.has("pont") and reels.size() == n:
		# étagement réel de la fiche (js/44) : démultiplication globale = rapport × pont ÷ rayon de roue
		for k: float in reels:
			g.rapports.append(k * float(fiche.pont) / g.r_roue / demul)
		return g
	# rapports : le dernier atteint la vitesse maxi au régime de puissance, le 1er monte vers 45 à 60 km/h
	var dernier := g.rpm_puissance * RAD / g.v_haut / demul
	var premier := g.rouge * RAD / (g.v_haut * g.rouge / g.rpm_puissance * (0.2 if n >= 7 else 0.22)) / demul
	for k in n:
		var t := pow(float(k) / float(n - 1), 0.88)
		g.rapports.append(premier * pow(dernier / premier, t))
	return g


## Résistance de l'air et au roulement (N, positive).
func trainee(m: float, u: float) -> float:
	var v := absf(u)
	return ROULEMENT * m * G * minf(1.0, v / 0.3) + 0.5 * RHO * scx * v * v


## Vitesse maxi théorique (m/s) : la puissance égale la traînée et le roulement.
func vitesse_maxi(m: float) -> float:
	var bas := 1.0
	var haut := 150.0
	for i in 40:
		var v := (bas + haut) / 2.0
		if p_max * rendement > trainee(m, v) * v:
			bas = v
		else:
			haut = v
	return bas


## Couple maxi du moteur à ce régime (N·m).
func couple(regime: float) -> float:
	if ev:
		return minf(c_max, p_max / maxf(1.0, regime * RAD))
	var suralimente := turbo or diesel
	var base := 0.5 if suralimente else 0.7
	var montee := lisse(ralenti, 1850.0, regime) if suralimente else lisse(ralenti, 0.62 * rpm_puissance, regime)
	var plateau := c_max * (base + (1.0 - base) * montee)
	var au_dela := maxf(0.0, (regime - rpm_puissance) / maxf(1.0, rouge - rpm_puissance))
	var forme := 1.0 if suralimente else 0.8 + 0.2 * clampf(regime / rpm_puissance, 0.0, 1.0)
	var puissance := p_max * forme * (1.0 - 0.12 * au_dela * au_dela)
	return maxf(0.0, minf(plateau, puissance / maxf(1.0, regime * RAD)))


## Régime que les roues imposent au moteur sur le rapport k.
func rpm_roues(k: int, u: float) -> float:
	return absf(u) * rapports[k - 1] / RAD


## Passage demandé par le conducteur en mode manuel : +1 monte, −1 descend. Refusé pendant un passage, en marche arrière,
## au-delà des rapports, ou si le rapport inférieur ferait dépasser la zone rouge (protection du moteur, comme une
## boîte robotisée). Renvoie vrai si le passage commence.
func demander(sens: int) -> bool:
	if ev or rapports.size() <= 1 or rapport < 1 or en_passage > 0.0:
		return false
	var cible := rapport + signi(sens)
	if cible < 1 or cible > rapports.size():
		return false
	if sens < 0 and rpm_roues(cible, _u) > rouge * 0.98:
		return false
	vers = cible
	if passage > 0.0:
		en_passage = passage
	else:
		rapport = cible
	attente = 0.0
	return true


## Choix automatique du rapport (boîte robotisée « intelligente »). En mode manuel, seul le rétrogradage forcé
## près du ralenti reste automatique (le moteur ne cale jamais).
func _choisir_rapport(u: float, gaz: float) -> int:
	var n := rapports.size()
	if n == 1 or en_passage > 0.0 or attente > 0.0:
		return rapport
	var k := rapport
	var r := rpm_roues(k, u)
	if manuel:
		return k - 1 if k > 1 and r < ralenti * 1.05 and rpm_roues(k - 1, u) < rouge * 0.9 else k
	var plein := gaz > 0.6
	var seuil_montee := rouge * 0.97 if plein else (rpm_couple * 1.25 + 500.0 if gaz > 0.05 else rpm_couple * 1.05)
	if k < n and r > seuil_montee and rpm_roues(k + 1, u) > ralenti * 1.3:
		return k + 1
	if k > 1:
		var en_dessous := rpm_roues(k - 1, u)
		var trop := en_dessous > rouge * 0.9
		if r < ralenti * 1.15 and not trop:
			return k - 1
		if plein and r < rpm_puissance * 0.62 and not trop and en_dessous < rpm_puissance * 1.02:
			return k - 1
	return k


## Fait avancer l'état de h secondes ; renvoie {f (N aux roues, frein moteur négatif), masse (kg ajoutés par l'inertie)}.
func force(u: float, gaz: float, h: float) -> Dictionary:
	_u = u
	var v := absf(u)
	if u < -0.3 or (gaz < -0.05 and v < 0.4):
		rapport = -1
	elif rapport < 1:
		rapport = 1
	var k := maxi(1, rapport)
	if en_passage > 0.0:
		en_passage = maxf(0.0, en_passage - h)
		if en_passage == 0.0:
			rapport = vers
			attente = 0.35
	else:
		attente = maxf(0.0, attente - h)
		var choix := _choisir_rapport(u, gaz) if rapport >= 1 else rapport
		if choix != rapport:
			vers = choix
			if passage > 0.0:
				en_passage = passage
			else:
				rapport = choix
	var demul: float = rapports[k - 1]
	var accel := clampf(gaz, 0.0, 1.0)
	# régime : imposé par les roues, ou tenu au régime de décollage par l'embrayage qui patine
	var roues := v * demul / RAD
	var decollage := 0.0 if ev else ralenti + (maxf(rpm_couple, 0.45 * rpm_puissance) - ralenti) * accel
	var cible := maxf(maxf(roues, 0.0 if ev else ralenti), decollage if k == 1 else 0.0)
	if en_passage > 0.0:
		var suivant: float = v * rapports[vers - 1] / RAD
		cible = maxf(ralenti, suivant + (cible - suivant) * (en_passage / passage))
	rpm += (minf(cible, rouge * 1.01) - rpm) * minf(1.0, h * 25.0)
	var f := 0.0
	if accel > 0.02:
		var rpm_utile := maxf(roues, decollage if k == 1 else ralenti)
		f = couple(rpm_utile) * accel * demul * rendement
		if boite == "auto" and k == 1 and roues < decollage:
			f *= 1.0 + 0.8 * (1.0 - roues / decollage)
		if en_passage > 0.0:
			f *= coupure
		f *= clampf((rouge * 1.01 - roues) / 120.0, 0.0, 1.0)   # limiteur de régime
		f *= clampf((v_limite - v) / 0.8, 0.0, 1.0)              # limiteur de vitesse
	elif v > 1.0 and rapport >= 1:
		# frein moteur (récupération d'énergie pour une électrique)
		var frottement := c_max * 0.12 if ev else c_max * (0.04 + 0.09 * rpm / rouge)
		f = -frottement * demul * rendement * minf(1.0, v / 3.0) * (0.3 if en_passage > 0.0 else 1.0)
	var lie := en_passage == 0.0 and not (k == 1 and roues < decollage)
	var masse := (inertie * demul * demul if lie else 0.0) + 4.0 * 0.9 / (r_roue * r_roue)
	return {"f": f, "masse": masse}


## Remet l'état à neuf (voiture arrêtée au point mort, 1er rapport).
func reinitialiser() -> void:
	rapport = 1
	rpm = 0.0
	en_passage = 0.0
	vers = 1
	attente = 0.0
