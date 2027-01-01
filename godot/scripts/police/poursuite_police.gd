class_name PoursuitePolice
extends RefCounted
## Poursuite (js/62 : monter ; js/62i : poursuivre, intercepter, chercher, barrages). Le niveau de recherche (1 à 5) monte
## avec la durée de la poursuite vue, les chocs contre la police et les piétons renversés ; il fixe le nombre de voitures
## engagées et de barrages. Rôles : suiveur, intercepteur (il vise le point où le joueur sera), flanc, recherche.

const SEUILS := [0.0, 0.0, 45.0, 60.0, 75.0]      ## s de poursuite vue avant le niveau suivant (depuis 2, 3, 4)
const VOITURES := [1, 1, 2, 3, 4]                  ## voitures engagées selon le niveau
const HORIZONS := [3.0, 5.0, 7.0, 10.0, 14.0]       ## s : où sera le joueur dans…
const DELAI_RENFORT := 9.0

var affaire: AffairePolice
var police: Police
var barrages: Array[Dictionary] = []               ## {p, voitures: [deux UnitePolice en travers]}
var t_niveau := 0.0

var _t_renfort := 0.0
var _t_roles := 0.0
var _t_barrage := 0.0


func _init(a: AffairePolice) -> void:
	affaire = a
	police = a.police


func etape(dt: float, j: Dictionary) -> void:
	barrages = barrages.filter(func(b: Dictionary) -> bool: return b.voitures.any(func(u: UnitePolice) -> bool: return is_instance_valid(u) and police.unites.has(u)))
	if affaire.vu and affaire.niveau >= 2:
		t_niveau += dt
		if affaire.niveau < 5 and t_niveau > SEUILS[affaire.niveau]:
			monter("la poursuite se prolonge")
	_renforts(dt, j)
	_t_roles -= dt
	if _t_roles <= 0.0:
		_t_roles = 0.5
		_roles(j)
	_t_barrage -= dt
	if _t_barrage <= 0.0:
		_t_barrage = 4.0
		retirer_barrages(false)
		if affaire.vu and barrages.size() < barrages_voulus() and j.au_volant and absf(j.v) > 6.0 and _poser_barrage(j):
			_t_barrage = 12.0
	for u in affaire.engagees:
		u.t_piste = maxf(0.0, u.t_piste - dt)
		match u.role:
			"recherche":
				_chercher(u, dt)
			"intercepteur":
				_intercepter(u, dt, j)
			_:
				police.conduite.suivre(u, dt, j, affaire.niveau)


## Monte d'un niveau (5 au plus).
func monter(raison: String) -> void:
	if affaire.niveau >= 5:
		return
	affaire.niveau += 1
	t_niveau = 0.0
	if affaire.niveau >= 3:
		affaire.frais = true
	Interface.notifier("Recherché : niveau %d sur 5, %s. %s" % [affaire.niveau, raison, "Plus de voitures, des barrages, et %s de frais." % Partie.euros(BaremePolice.FRAIS_POURSUITE) if affaire.niveau >= 3
		else "Plus de voitures vous poursuivent."], "alerte", "police")
	police.alerter("★".repeat(affaire.niveau), AffairePolice.NOMS[affaire.niveau])


# ═══════════ Renforts et rôles ═══════════

func _renforts(dt: float, j: Dictionary) -> void:
	_t_renfort -= dt
	# coincée longtemps loin du joueur et hors de vue : un renfort la remplace
	for u: UnitePolice in affaire.engagees.duplicate():
		var ici := Vector2(u.x, u.z)
		u.t_coince = u.t_coince + dt if absf(u.v) < 1.0 and ici.distance_to(j.p) > 20.0 else 0.0
		if u.t_coince > 7.0 and not police.dans_le_champ(u.x, u.z):
			affaire.engagees.erase(u)
			police.retirer(u)
			_t_renfort = 0.0
	if affaire.engagees.size() >= VOITURES[affaire.niveau - 1] or _t_renfort > 0.0:
		return
	_t_renfort = DELAI_RENFORT
	var u := police.envoyer(j.p if affaire.vu else affaire.zone.get("p", j.p), false, true)
	if u:
		affaire.engager(u)
		if affaire.engagees.size() > 1:
			Interface.notifier("Police : renfort en route (%d voitures)." % affaire.engagees.size(), "attention")


func _roles(j: Dictionary) -> void:
	var tri := affaire.engagees.duplicate()
	var p: Vector2 = j.p
	tri.sort_custom(func(a: UnitePolice, b: UnitePolice) -> bool: return Vector2(a.x, a.z).distance_to(p) < Vector2(b.x, b.z).distance_to(p))
	for i in tri.size():
		var u: UnitePolice = tri[i]
		if not affaire.vu:
			u.role = "recherche"
			continue
		if i == 0 or affaire.niveau < 2:
			u.role = "suiveur"
		elif i == 2:
			u.role = "flanc"
		else:
			u.role = "intercepteur"
		u.recherche = {}
		u.dernier_vu = false


# ═══════════ Interception ═══════════

func _intercepter(u: UnitePolice, dt: float, j: Dictionary) -> void:
	var vp := absf(j.v)
	var r := police.routes
	var vmax := police.conduite.vitesse_poursuite(j.p)
	u.t_inter -= dt
	if u.t_inter <= 0.0:
		u.t_inter = 1.0
		u.horizon = 0
	# un horizon essayé par pas de calcul, du plus proche au plus lointain ; en attendant, elle garde son point
	if vp <= 4.0:
		u.inter = {}
	elif u.horizon >= 0 and police.conduite.calculs > 0:
		police.conduite.calculs -= 1
		var t: float = HORIZONS[u.horizon]
		u.horizon = u.horizon + 1 if u.horizon + 1 < HORIZONS.size() else -1
		var but := r.prevoir(j.p, j.ry, vp, t)
		var ch: Array = [] if but.is_empty() else police.conduite.itineraire(u, but)
		if not ch.is_empty() and RoutesPolice.longueur(ch, r.projeter(ch[0], Vector2(u.x, u.z)).s, but.s) / (vmax * 0.85) < t:
			u.inter = but
			u.chemin = ch
			u.etape_chemin = 0
			u.voie_cible = but.voie
			u.t_chemin = 1.5
			u.horizon = -1
		elif u.horizon < 0:
			u.inter = {}
	var rel := Vector2(u.x, u.z) - (j.p as Vector2)
	var passe := rel.dot(Vector2(sin(j.ry), cos(j.ry))) < -4.0
	if u.inter.is_empty() or (passe and rel.length() < 40.0) or vp < 4.0:
		police.conduite.suivre(u, dt, j, affaire.niveau)
	else:
		police.conduite.aller_par(u, dt, u.inter, vmax, {"arret": true})


# ═══════════ Recherche ═══════════

## Les voitures se partagent la recherche : une au dernier point connu, une dans la direction de fuite, les autres
## quadrillent la zone, loin des points déjà pris.
func _point(u: UnitePolice) -> Dictionary:
	var r := police.routes
	var d := affaire.derniere
	var autres := affaire.engagees.filter(func(o: UnitePolice) -> bool: return o != u and not o.recherche.is_empty())
	var pris := func(genre: String) -> bool: return autres.any(func(o: UnitePolice) -> bool: return o.recherche.genre == genre)
	if not u.dernier_vu and not pris.call("dernier"):
		u.dernier_vu = true
		var q := r.proche(d.p, NAN, 40.0)
		if q.is_empty():
			return {"p": d.p, "voie": null, "genre": "dernier"}
		return {"p": r.at(q.voie, q.s)[0], "voie": q.voie, "s": q.s, "fin": d.p, "genre": "dernier"}
	if not pris.call("suite"):
		var suite := r.prevoir(d.p, d.ry, maxf(10.0, absf(d.v)), 5.0)
		if not suite.is_empty():
			suite.genre = "suite"
			return suite
	var z: Dictionary = affaire.zone
	var best := {}
	var marge := -1.0
	for q: Dictionary in r.points(z.p, 0.0, maxf(40.0, z.r), 4, police.alea()):
		var m := 1e9
		for o: UnitePolice in autres:
			m = minf(m, (o.recherche.p as Vector2).distance_to(q.p))
		if m > marge:
			marge = m
			best = q
	if best.is_empty():
		return {"p": z.p, "voie": null, "genre": "zone"}
	best.genre = "zone"
	return best


func _chercher(u: UnitePolice, dt: float) -> void:
	if affaire.zone.is_empty():
		return
	u.t_recherche -= dt
	var c := u.recherche
	var arrive: bool = not c.is_empty() and Vector2(u.x, u.z).distance_to(c.p) < 12.0
	if arrive and c.has("fin"):
		# au bord de la route, près du dernier point connu : elle va voir de plus près
		c = {"p": c.fin, "voie": null, "genre": "dernier"}
		u.t_recherche = 10.0
	elif c.is_empty() or u.t_recherche <= 0.0 or arrive:
		c = _point(u)
		u.t_recherche = 18.0 if c.genre == "zone" else 14.0
	u.recherche = c
	if c.voie:
		police.conduite.aller_par(u, dt, c, 17.0)
	else:
		police.conduite.piloter(u, dt, c.p, 8.0, {"arret": true})


# ═══════════ Barrages ═══════════

func barrages_voulus() -> int:
	return 2 if affaire.niveau >= 5 else (1 if affaire.niveau >= 3 else 0)


## Deux voitures en travers d'une sortie (la file du joueur et le milieu : on peut encore se faufiler à gauche), au prochain
## carrefour, hors de vue ; il reste toujours une autre sortie libre.
func _poser_barrage(j: Dictionary) -> bool:
	var pose := false
	var sorties := police.routes.fuites(j.p, j.ry, 150.0 + police.hasard() * 50.0)
	var occupees := 0
	for e: Dictionary in sorties:
		if barrages.size() >= barrages_voulus() or occupees >= sorties.size() - 1:
			break
		var p: Vector2 = e.p
		var d := p.distance_to(j.p)
		if d < 90.0 or (police.dans_le_champ(p.x, p.y) and d < 140.0):
			continue
		if barrages.any(func(b: Dictionary) -> bool: return (b.p as Vector2).distance_to(p) < 60.0) or not police.place_libre(p, 9.0):
			continue
		if not police.place_pour(2, 5):
			break
		var t: Vector2 = e.t
		var travers := atan2(t.x, t.y) + PI * 0.5
		var voitures: Array[UnitePolice] = []
		for k: Array in [[0.0, -0.2], [4.8, 0.25]]:
			var q := p + Vector2(t.y, -t.x) * float(k[0])
			if not police.place_libre(q, 6.0):
				continue
			var u := police.nouvelle(q, travers + k[1], "barrage")
			u.lumieres = true
			u.sirene = false
			voitures.append(u)
		if voitures.is_empty():
			continue
		barrages.append({"p": p, "voitures": voitures})
		occupees += 1
		pose = true
	if pose:
		Interface.notifier("Police : un barrage vous attend plus loin !", "attention")
	return pose


## Retire les barrages dépassés (à plus de 380 m) ; tous à la fin de l'affaire (ceux encore en vue repartent en roulant).
func retirer_barrages(tous: bool) -> void:
	var p: Vector2 = police.joueur().p
	var gardes: Array[Dictionary] = []
	for b in barrages:
		var d := p.distance_to(b.p)
		if d <= 380.0 and not tous:
			gardes.append(b)
			continue
		for u: UnitePolice in b.voitures:
			if not is_instance_valid(u) or not police.unites.has(u):
				continue
			if d > 380.0 or (d > 120.0 and not police.dans_le_champ(u.x, u.z)):
				police.retirer(u)
			else:
				police.conduite.liberer(u)
	barrages = gardes
