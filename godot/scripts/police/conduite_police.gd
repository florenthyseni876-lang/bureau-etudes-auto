class_name ConduitePolice
extends RefCounted
## Conduite des voitures de police en intervention (js/62v : piloter, viser ; js/62i : itineraire, allerPar, suivre,
## repartir). Même physique que la voiture du joueur (PhysiqueVoiture, réglages « police » du web), volant par poursuite
## pure vers un point, freinage derrière les obstacles, marche arrière quand la voiture est coincée.

const REGLAGES := {"vm": 46.0, "acc": 1.25, "brk": 1.1, "turn": 1.15, "eng": 1.5}

var police: Police
var calculs := 1                 ## itinéraires encore permis dans ce pas (un par pas : pas d'à-coup quand quatre voitures poursuivent)


## Passe l'unité en conduite physique, à sa position et à sa vitesse actuelles.
static func preparer(u: UnitePolice) -> void:
	if u.phys == null:
		u.phys = PhysiqueVoiture.creer(Catalogues.voiture(u.mecanique), REGLAGES)
	u.phys.placer(u.x, u.z, u.ry)
	u.phys.u = u.v
	u.bloque = 0.0
	u.recul = 0.0


## Roule vers `cible` à `v_voulue` (m/s) au plus. o : {arret (s'arrêter au point), ignore_joueur}. Renvoie la distance.
func piloter(u: UnitePolice, dt: float, cible: Vector2, v_voulue: float, o := {}) -> float:
	if u.phys == null:
		preparer(u)
	var s := u.phys
	var v := s.u
	var d := cible - Vector2(s.x, s.z)
	var dist := d.length()
	var ecart := wrapf(atan2(d.x, d.y) - s.ry, -PI, PI)
	var vise := minf(v_voulue, 60.0)
	if o.get("arret", false):
		vise = minf(vise, sqrt(11.0 * maxf(0.0, dist - 0.5)))
	# virage : la courbure demandée limite la vitesse à ce que permet l'adhérence (≈ 7,5 m/s²)
	var courbure := absf(2.0 * sin(ecart) / maxf(4.0, dist))
	if courbure > 1e-4:
		vise = minf(vise, maxf(4.0, sqrt(7.5 / courbure)))
	var ob := police.circulation.obstacle_couloir(u.obstacle, 8.0 + absf(v) * 1.9, u.W * 0.5 + 0.25, o.get("ignore_joueur", false))
	if not ob.is_empty():
		vise = minf(vise, sqrt(ob.v * ob.v + 14.0 * maxf(0.0, ob.d - (3.0 if ob.genre == 1 or ob.genre == 2 else 2.0))))
	u.devant = ob
	if u.recul > 0.0:
		u.recul -= dt
		s.pas({"gaz": -0.8, "volant": 0.9 if ecart > 0.0 else -0.9, "frein": false, "aides": true}, dt)
	else:
		var delta := atan(2.0 * sin(ecart) / maxf(4.0, dist) * s.WB)
		var volant := clampf(-delta / maxf(0.05, s.angle_braquage(absf(v))), -1.0, 1.0)
		if absf(ecart) > 1.6 and absf(v) < 4.0:
			volant = -1.0 if ecart > 0.0 else 1.0
		var gaz := 0.04
		if v < vise - 0.3:
			gaz = clampf((vise - v) * 0.35 + 0.25, 0.15, 1.0)
		elif v > vise + 0.4:
			gaz = -clampf((v - vise) * 0.22, 0.12, 1.0)
		if vise < 0.2 and absf(v) < 0.3:
			gaz = 0.0
		s.pas({"gaz": gaz, "volant": volant, "frein": vise < 0.2 and absf(v) < 0.3, "aides": true}, dt)
		# coincée : elle veut avancer mais n'avance pas ; chaque nouvel essai recule un peu plus longtemps
		if vise > 2.0 and absf(s.u) < 0.6 and not (not ob.is_empty() and ob.d < 3.0):
			u.bloque += dt
			if u.bloque > 1.4:
				u.essais += 1
				u.recul = minf(3.0, 1.1 + 0.6 * u.essais)
				u.bloque = 0.0
		elif absf(s.u) < 0.3 and not ob.is_empty() and ob.genre == 0 and ob.d < 0.5 and ob.v < 0.3:
			# nez à nez avec une voiture arrêtée, qui attend peut-être la même chose : elle recule un peu
			u.bloque += dt * 0.35
			if u.bloque > 1.4:
				u.recul = 1.4
				u.bloque = 0.0
		else:
			u.bloque = maxf(0.0, u.bloque - dt)
			if absf(s.u) > 4.0:
				u.essais = 0
	u.deplacer()
	return dist


## Point d'appui sur l'itinéraire u.chemin, d mètres devant : {p, virage (vitesse permise), fin (reste à parcourir)} ou {}.
func viser(u: UnitePolice, d: float, decalage: float) -> Dictionary:
	var ch := u.chemin
	if ch.is_empty():
		return {}
	var ici := Vector2(u.x, u.z)
	var r := police.routes
	var i := clampi(u.etape_chemin, 0, ch.size() - 1)
	var q := r.projeter(ch[i], ici)
	# voie suivante au bout de la courante, ou quand la suivante est plus proche
	while i < ch.size() - 1:
		var q2 := r.projeter(ch[i + 1], ici)
		if q.s > ch[i].longueur - 1.5 or q2.d < q.d - 0.5:
			i += 1
			q = q2
		else:
			break
	u.etape_chemin = i
	var a := _plus_loin(ch, i, q.s, d)
	var b := _plus_loin(ch, i, q.s, 20.0)
	var fin: float = ch[i].longueur - q.s
	for j in range(i + 1, ch.size()):
		fin += ch[j].longueur
	var tournant := absf((r.at(ch[i], q.s)[1] as Vector2).angle_to(b[1]))
	var t: Vector2 = a[1]
	return {"p": a[0] + Vector2(t.y, -t.x) * decalage, "fin": fin, "virage": sqrt(7.2 * (20.0 / tournant if tournant > 0.02 else 1e4))}


func _plus_loin(ch: Array, i: int, s: float, d: float) -> Array:
	var k := i
	var pos := s + d
	while k < ch.size() - 1 and pos > ch[k].longueur:
		pos -= ch[k].longueur
		k += 1
	return police.routes.at(ch[k], minf(ch[k].longueur, pos))


static func _route(v: RoutesPolice.Voie) -> bool:
	return v.genre != "demi"


## Itinéraire vers {voie, s} : dans son sens de marche, ou après un demi-tour si c'est bien plus court.
func itineraire(u: UnitePolice, cible: Dictionary) -> Array:
	var r := police.routes
	var ici := Vector2(u.x, u.z)
	var devant := r.proche(ici, u.ry, 25.0)
	if devant.is_empty():
		devant = r.proche(ici, NAN, 40.0)
	var best: Array = []
	var lmin := INF
	for e: Array in [[devant, 0.0], [r.proche(ici, u.ry + PI, 18.0), 45.0 + absf(u.v) * 3.0]]:
		var q: Dictionary = e[0]
		if q.is_empty():
			continue
		var ch := r.itineraire(q.voie, q.s, cible.voie, cible.s)
		if ch.is_empty():
			continue
		var l: float = RoutesPolice.longueur(ch, q.s, cible.s) + e[1]
		if l < lmin:
			best = ch
			lmin = l
	return best


## Roule vers {voie, s, p} par les routes ; renvoie la distance qui reste (m).
func aller_par(u: UnitePolice, dt: float, cible: Dictionary, vitesse: float, o := {}) -> float:
	# elle vient de buter : elle ne se presse pas, même partie en recherche, tant qu'elle n'a pas retrouvé une rue et son allure
	if u.t_piste > 0.0:
		if police.routes.proche(Vector2(u.x, u.z), NAN, 9.0, true).is_empty():
			vitesse = minf(vitesse, ALLURE_PISTE)
		elif u.v > ALLURE_PISTE:
			u.t_piste = 0.0
	u.t_chemin -= dt
	if u.chemin.is_empty() or (calculs > 0 and (u.t_chemin <= 0.0 or u.voie_cible != cible.voie)):
		calculs -= 1
		u.t_chemin = 1.2 + police.hasard() * 0.4
		u.chemin = itineraire(u, cible)
		u.etape_chemin = 0
		u.voie_cible = cible.voie
	if u.chemin.is_empty():
		return piloter(u, dt, cible.p, minf(vitesse, 14.0), o)      # hors des routes : tout droit
	# obstacle lent devant : on se décale à gauche
	if not u.devant.is_empty() and u.devant.genre != 3 and u.devant.d < 22.0 and u.devant.v < u.v - 2.0:
		u.depasse = 3.6
	else:
		u.depasse = maxf(0.0, u.depasse - dt * 1.2)
	var pt := viser(u, clampf(6.0 + absf(u.v) * 0.45, 6.0, 26.0), u.depasse)
	var fin: float = pt.fin
	# le chemin s'arrête au bout de la voie visée ; la cible est à l'abscisse s de cette voie
	if u.voie_cible == cible.voie:
		fin -= (cible.voie as RoutesPolice.Voie).longueur - cible.s
	var v := minf(vitesse, pt.virage)
	if o.get("arret", false) and fin < 40.0:
		v = minf(v, sqrt(10.0 * maxf(0.0, fin - 2.0)))
	piloter(u, dt, pt.p, v, {"ignore_joueur": o.get("ignore_joueur", false)})
	return fin


## Point de la route où est le joueur, `avance` mètres devant lui : {voie, s, p, t} ou {}.
func cible_joueur(j: Dictionary, avance: float) -> Dictionary:
	var r := police.routes
	var q := {}
	if j.au_volant and absf(j.v) > 1.0:
		q = r.proche(j.p, j.ry, 22.0, true)
	if q.is_empty():
		q = r.proche(j.p, NAN, 22.0, true)
	return {} if q.is_empty() else r.avancer(q.voie, q.s, avance)


## Vitesse de poursuite (js/62i : vitessePoursuite ; js/45r : vmFactor) : 100 km/h en ville, 130 sur nationale, 160 sur
## autoroute ; une voiture rapide peut donc semer la police.
func vitesse_poursuite(p: Vector2) -> float:
	var v := police.jeu.voiture_conduite
	var vm: float = v.reglages.get("vm", 0.0) if v else 0.0
	var limite := Limitations.en(p)
	var k := 1.7 if limite >= 110 else (1.3 if limite >= 80 else 1.0)
	return clampf((vm if vm > 0.0 else 22.0) * k * 1.12 + 3.0, 24.0, 50.0)


## Suit le joueur : dans son sillage quand elle le voit de près, sinon par les routes.
func suivre(u: UnitePolice, dt: float, j: Dictionary, niveau: int) -> void:
	var p: Vector2 = j.p
	var avant := Vector2(sin(j.ry), cos(j.ry))
	var gauche := Vector2(avant.y, -avant.x)
	var ici := Vector2(u.x, u.z)
	var d := ici.distance_to(p)
	var vp := absf(j.v)
	var vmax := vitesse_poursuite(p)
	var rel := (ici - p).dot(avant)
	_noter_piste(p)
	# droit sur lui, sauf si elle vient de buter sur quelque chose (voiture garée, clôture)
	if u.essais > 0:
		u.t_piste = DETOUR
	if d < 45.0 and u.voit_joueur and (u.t_piste <= 0.0 or d < 9.0):
		if vp < 1.5:
			# il s'arrête : derrière lui, ou à côté si on l'a déjà dépassé
			if rel > -2.0:
				piloter(u, dt, p + gauche * 4.5 - avant * 2.0, 9.0)
			else:
				piloter(u, dt, p - avant * 6.5, 9.0, {"arret": true})
			return
		if niveau >= 2 and d < 26.0 and vp > 5.0 and u.role == "suiveur":
			if rel < 1.5:
				piloter(u, dt, p + avant * 7.0 + gauche * 3.6, minf(vmax, vp + 7.0))      # à sa hauteur, par la gauche
			else:
				piloter(u, dt, p + avant * 13.0, maxf(0.0, vp - 5.0))                     # devant lui : elle lui coupe la route
			return
		if u.role == "flanc" and d < 30.0:
			piloter(u, dt, p - avant * 5.0 - gauche * 3.2, minf(vmax, vp + 5.0))
			return
		# écart qui grandit avec l'allure (9 m fixes sur le web) : elle ne le touche pas s'il freine fort
		var ecart := 9.0 + 0.4 * vp
		piloter(u, dt, p + avant * (j.v * clampf(d / 25.0, 0.2, 1.2) - 5.0), minf(vmax, vp + clampf((d - ecart) * 0.6, -3.0, 10.0)))
		return
	var c := cible_joueur(j, minf(25.0, vp * 1.2))
	if u.t_piste > 0.0 and _suivre_la_piste(u, dt, c.is_empty()):
		return
	if c.is_empty():
		piloter(u, dt, p, minf(vmax, 16.0))
	else:
		aller_par(u, dt, c, vmax)


const PAS_PISTE := 3.0          ## m entre deux points de la trace du joueur
const POINTS_PISTE := 90
const DETOUR := 6.0             ## s
const ALLURE_PISTE := 7.0       ## m/s

var piste := PackedVector2Array()        ## par où le joueur est passé, le plus récent à la fin


func _noter_piste(p: Vector2) -> void:
	if not piste.is_empty():
		var d := piste[-1].distance_to(p)
		if d < PAS_PISTE:
			return
		if d > 30.0:
			piste.clear()
	piste.append(p)
	if piste.size() > POINTS_PISTE:
		piste.remove_at(0)


## Elle a buté hors des rues (elle ou le joueur) : elle se dégage au ralenti par où il est passé, sans quoi elle resterait contre le mur.
## Seulement pour se dégager : couper par une pelouse doit rester une façon de la semer. Loin de sa trace, elle gagne par les rues
## l'endroit où il a quitté la chaussée. Faux : rien à suivre, les rues suffisent.
func _suivre_la_piste(u: UnitePolice, dt: float, joueur_hors_route: bool) -> bool:
	var ici := Vector2(u.x, u.z)
	if piste.size() < 2 or not (joueur_hors_route or police.routes.proche(ici, NAN, 9.0, true).is_empty()):
		return false
	var rang := -1
	var ecart := 25.0
	for i in piste.size():
		var d := ici.distance_to(piste[i])
		if d <= ecart:
			ecart = d
			rang = i
	if rang >= 0:
		piloter(u, dt, piste[mini(rang + 3, piste.size() - 1)], ALLURE_PISTE)
		return true
	for i in range(piste.size() - 1, -1, -1):
		var q := police.routes.proche(piste[i], NAN, 9.0, true)
		if not q.is_empty():
			aller_par(u, dt, police.routes.avancer(q.voie, q.s, 0.0), 17.0)
			return true
	return false


## Fin d'intervention : gyrophares éteints, elle reprend la route.
func liberer(u: UnitePolice) -> void:
	u.etat = "repart"
	u.lumieres = false
	u.role = ""
	u.chemin = []
	u.t_repart = 0.0
	var q := police.routes.proche(Vector2(u.x, u.z), u.ry, 30.0)
	if q.is_empty():
		q = police.routes.proche(Vector2(u.x, u.z), NAN, 40.0)
	if not q.is_empty():
		u.chemin = police.routes.avancer(q.voie, q.s, 160.0 + police.hasard() * 120.0).chemin
		u.etape_chemin = 0


## Unité qui repart : roule doucement, et reprend sa patrouille dès qu'elle est bien dans sa voie (feux respectés).
func repartir(u: UnitePolice, dt: float) -> void:
	u.t_repart += dt
	if not u.chemin.is_empty():
		var pt := viser(u, clampf(6.0 + u.v * 0.45, 6.0, 20.0), 0.0)
		var v: RoutesPolice.Voie = u.chemin[u.etape_chemin]
		var q := police.routes.projeter(v, Vector2(u.x, u.z))
		# bien dans sa voie, sur une rue : la patrouille reprend sur les rails
		var droite: bool = absf(wrapf(atan2(police.routes.at(v, q.s)[1].x, police.routes.at(v, q.s)[1].y) - u.ry, -PI, PI)) < 0.12
		if (u.t_repart > 3.0 and v.genre == "rue" and q.d < 0.6 and droite and u.depasse <= 0.0 and u.v >= 0.0 and v.longueur - q.s > 20.0) or (pt.fin <= 8.0 and q.d < 3.0):
			police.reprendre_patrouille(u, v, q.s)
			return
		if pt.fin > 8.0:
			# le joueur est resté garé devant : elle recule un peu, puis le contourne par la gauche
			u.devant = police.circulation.obstacle_couloir(u.obstacle, 10.0, u.W * 0.5 + 0.25, false)
			var gene: bool = not u.devant.is_empty() and u.devant.v < 0.5 and u.devant.d < 9.0
			if gene and absf(u.v) < 0.3 and u.devant.d < 5.0 and u.t_gene <= 0.0:
				u.t_gene = 2.6
			if u.t_gene > 0.0:
				# marche arrière, roues droites
				u.t_gene -= dt
				if u.phys == null:
					preparer(u)
				u.phys.pas({"gaz": -0.7 if u.t_gene > 0.5 else 0.3, "volant": 0.0, "frein": u.t_gene < 0.3, "aides": true}, dt)
				u.deplacer()
				return
			u.depasse = 4.2 if gene else move_toward(u.depasse, 0.0, dt * 1.0)
			if u.depasse > 0.0:
				pt = viser(u, 9.0, u.depasse)
			piloter(u, dt, pt.p, minf(5.0 if u.depasse > 0.0 else 13.0, pt.virage))
			return
	piloter(u, dt, Vector2(u.x, u.z) + Vector2(sin(u.ry), cos(u.ry)), 0.0)
	if u.t_repart > 6.0 and not police.dans_le_champ(u.x, u.z):
		police.retirer(u)
