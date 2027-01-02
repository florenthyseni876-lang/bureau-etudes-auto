extends SuiteTests
## Tests du domaine « monde » (lot 2) : plan de la ville de la version web, rues dégagées, garages (ponts, établi,
## étagère, comptoir, portes), hauteur du sol, entrée en voiture sur un pont d'un autre garage, événements de zone.

## Valeurs de la version web (js/40 : ZD puis makeZone), calculées par node sur js/40-meca-monde.js :
## [id, porte x, porte z, cap] et pour les garages [ponts (x, z…), établi x, z, étagère x, z, accueil x, z].
const REFERENCE_WEB := [
	["appart", -30, 10.7, 0],
	["garage1", -72, 10.7, 0, [-77.2, 20.4, -66.8, 20.4], -81.4, 30.8, -62.4, 31.1, -62.2, 15],
	["pieces", 22, 10.7, 0],
	["concess", 66, 10.7, 0],
	["garage2", -78, -10.7, 3.14, [-88.08, -25.44, -78, -25.44, -67.92, -25.44], -92.4, -42.8, -63.4, -43.1, -63.2, -15],
	["garage3", 50, -10.7, 3.14, [40.48, -25.44, 50, -25.44, 59.52, -25.44], 36.6, -42.8, 63.6, -43.1, 63.8, -15],
	["garage4", 110, -10.7, 3.14, [104, -23.76, 116, -23.76], 98.6, -38.8, 121.6, -39.1, 121.8, -15],
	["ecole", -70, 137.3, 3.14],
	["banque", -30, 137.3, 3.14],
	["bureau", 80, 138.3, 3.14],
	["terrain", -160.7, 70, -1.57],
	["loge1", -115, 137.8, 3.14],
	["loge2", 35, 137.8, 3.14],
	["loge3", -100, 162.2, 0],
	["loge4", -35, -12.2, 3.14],
	["garage5", -112, 12.2, 0, [-116.4, 21.06, -107.6, 21.06], -119.4, 30.3, -104.4, 30.6, -104.2, 16.5],
	["garage6", 110, 12.2, 0, [101.6, 23.58, 110, 23.58, 118.4, 23.58], 98.6, 36.3, 121.6, 36.6, 121.8, 16.5],
	["tune1", -60, -139.3, 0, [-66, -127.08, -54, -127.08], -71.4, -113.2, -48.4, -112.9, -48.2, -135],
	["tune2", 60, -160.7, 3.14, [54, -172.92, 66, -172.92], 48.6, -186.8, 71.6, -187.1, 71.8, -165],
	["garage7", 70, 162.2, 0, [53.5, 176.1, 64.5, 176.1, 75.5, 176.1, 86.5, 176.1], 51.6, 192.3, 88.6, 192.6, 88.8, 166.5],
	["usine1", -162.2, -40, -1.57],
	["usine2", -162.2, -95, -1.57],
]


func tests() -> Array:
	return [
		["Objets fondus en un maillage : mêmes places dans la scène et hors d'elle (aperçu de voiture)", _test_fusion_hors_scene],
		["Zones et garages de la version web", _test_zones],
		["Cœurs d'îlot : chaque allée et chaque sentier se parcourt à pied d'un bout à l'autre, rien dans un bâtiment", _test_allees],
		["Rouler la nuit à 50 et à 130 km/h : aucun lampadaire ne s'allume ni ne s'éteint d'un coup, en Haute comme en Basse", _test_lumieres_qui_sautent],
		["La nuit : chaque trottoir et chaque carrefour près d'un lampadaire, allées des îlots éclairées, halls en veilleuse après 20 h", _test_nuit],
		["Rues dégagées (aucune voie bloquée)", _test_voies_degagees],
		["Garages : ponts, établi, étagère, comptoir, portes", _test_garages],
		["Hauteur du sol : trottoirs, chaussée, entrées", _test_hauteur_sol],
		["Entrer au Ventoux en voiture et lever un pont", _test_pont_ventoux],
		["Entrée et sortie des zones (événements)", _test_evenements_zone],
		["Fin de partie : les actions des portes sont oubliées", _test_portes_oubliees],
		["Lumière du jour : enrobé sombre, brume au loin seulement", _test_lumiere],
		["Réglages inchangés : le moteur ne recompile rien", _test_filtre_ombres],
		["Nuit : tous les garages, le commissariat et la circulation des régions la suivent", _test_nuit_partout],
		["Ville : les mêmes immeubles à chaque partie", _test_meme_ville],
		["Portées : aucun objet de la ville ou d'une région ne disparaît quand on est encore à côté de l'un de ses bouts", _test_portees],
		["Arrêts de bus : place pour se ranger et repartir, loin des carrefours, des garages et des portes ; trottoir dégagé, plan et attente", _test_arrets_bus],
		["Cœurs d'îlot et résidence du studio : à l'écart des bâtiments, des trottoirs, des entrées et des portes ; peu d'appels ; réduits en qualité Basse", _test_coeurs],
		["Murs : garages, immeubles, concessions et cour vieillis, façade d'accueil propre, rien en qualité Basse", _test_murs],
		["Verdure : trois appels en tout, basse, hors des sols, des portes et des trajets, sans image longue", _test_verdure, MESURE],
		["Ciel : des nuages à toute heure, qui n'entrent ni dans la lumière ni dans les reflets", _test_nuages],
		["Programmes graphiques à #include : lus par load, jamais par preload (sinon fermer pendant la lecture bloque le moteur)", _test_inclusions],
		["Sols : trottoirs des régions en dalles, repère de route pour l'usure, rien de tout cela en qualité Basse", _test_sols],
		["Cour du studio : décor fusionné", _test_cour],
		["Pièces fondues : formes lues une fois, mêmes sommets", _test_formes_fondues],
		["Réserve agrandie : rayonnages visibles dans chaque garage", _test_reserve],
		["Commerces : devantures nommées, variées, sans maillage de plus", _test_commerces],
		["Arbres : une essence par rue, un maillage léger par essence, feuilles découpées", _test_arbres],
		["Accueil des garages : poste garni, vue dégagée devant la personne à qui l'on parle", _test_accueil],
		["Personnel : à l'accueil et au fond des grands garages aux heures d'ouverture, personne chez le joueur patron", _test_personnel],
		["Halls vitrés : pièces, école, banque, centre technique ouverts sur la rue, quelqu'un au guichet, la porte ouvre le panneau", _test_halls],
		["Se baisser pour regarder sous la voiture (touche X, bouton X)", _test_se_baisser],
		["Places des clients devant chaque garage : aucune devant la porte d'un pont, jamais deux voitures l'une dans l'autre, rien dessous", _test_places_des_garages],
	]


const SOMME_EMPRISES := 14777.83


func _proche(a: float, b: float, tol: float = 0.06) -> bool:
	return absf(a - b) <= tol


## Toutes les zones de MW.zones, aux coordonnées de la version web (portes, caps, ponts, établis, étagères, comptoirs).
func _test_zones() -> Array:
	var erreurs: Array[String] = []
	# les zones de js/40 (ZD) plus les deux concessions du centre-ville ajoutées par js/45k (MW.addZone)
	if Monde.zones_ville().size() != REFERENCE_WEB.size() + 2:
		erreurs.append("%d zones au lieu de %d" % [Monde.zones_ville().size(), REFERENCE_WEB.size() + 2])
	for r: Array in [["concess_rd", -26.2, -93.0, -1.57], ["concess_pc", 26.2, 86.0, 1.57]]:
		var q := Monde.zone(r[0])
		var porte: Vector2 = q.get("porte", Vector2.INF)
		if q.is_empty() or not (_proche(porte.x, r[1]) and _proche(porte.y, r[2]) and _proche(q.ry, r[3], 0.01)):
			erreurs.append("concession %s absente ou porte (%s)" % [r[0], porte])
		elif jeu.ville.concessions.get(r[0]) == null:
			erreurs.append("concession %s non construite" % r[0])
	var nb_ponts := 0
	for r: Array in REFERENCE_WEB:
		var q := Monde.zone(r[0])
		if q.is_empty():
			erreurs.append("zone absente : " + String(r[0]))
			continue
		var porte: Vector2 = q.porte
		if not (_proche(porte.x, r[1]) and _proche(porte.y, r[2]) and _proche(q.ry, r[3], 0.01)):
			erreurs.append("%s : porte (%.2f, %.2f) cap %.2f" % [r[0], porte.x, porte.y, q.ry])
		if r.size() > 4:
			var ponts: Array = r[4]
			if q.ponts.size() * 2 != ponts.size():
				erreurs.append("%s : %d ponts" % [r[0], q.ponts.size()])
				continue
			for i in q.ponts.size():
				nb_ponts += 1
				if not (_proche(q.ponts[i].x, ponts[2 * i]) and _proche(q.ponts[i].z, ponts[2 * i + 1])):
					erreurs.append("%s : pont %d en (%.2f, %.2f)" % [r[0], i, q.ponts[i].x, q.ponts[i].z])
			for k: Array in [["etabli", 5], ["etagere", 7], ["accueil", 9]]:
				var p: Vector2 = q[k[0]]
				if not (_proche(p.x, r[k[1]]) and _proche(p.y, r[k[1] + 1])):
					erreurs.append("%s : %s en (%.2f, %.2f)" % [r[0], k[0], p.x, p.y])
	# MW.zoneAt : intérieur d'un garage, parvis d'un bâtiment sans intérieur, rue
	var dans: bool = Monde.zone_en(-72.0, 22.0).get("id", "") == "garage1"
	var parvis: bool = Monde.zone_en(22.0, 10.0).get("id", "") == "pieces"
	var rue := Monde.zone_en(0.0, 0.0).is_empty()
	if not (dans and parvis and rue):
		erreurs.append("zone_en : garage %s, parvis %s, rue %s" % [dans, parvis, rue])
	return [erreurs.is_empty(), "%d zones (%d garages, %d ponts) aux coordonnées web ; zone_en : garage1, parvis des Pièces, rue libre%s" % [
		Monde.zones_ville().size(), Monde.zones_du_type("garage").size(), nb_ponts, "" if erreurs.is_empty() else " ; ÉCARTS : " + "; ".join(erreurs)]]


## Le long de chaque voie de chaque rue (sauf les carrefours), une boîte de la taille d'une voiture ne touche aucun
## obstacle fixe (immeubles, garages, lampadaires, arbres, feux, panneaux) : js/45rt « voies dégagées ».
func _test_voies_degagees() -> Array:
	var espace := jeu.get_world_3d().direct_space_state
	var forme := BoxShape3D.new()
	forme.size = Vector3(1.9, 1.0, 1.9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var bloques: Array[String] = []
	var essais := 0
	for horizontal: bool in [true, false]:
		var axes: Array[float] = Monde.RZ if horizontal else Monde.RX
		for a in axes:
			for voie: float in [-Ville.VOIE, Ville.VOIE]:
				var t := -Monde.ETENDUE_RUES + 3.0
				while t < Monde.ETENDUE_RUES - 3.0:
					var p := Vector3(t, 0.9, a + voie) if horizontal else Vector3(a + voie, 0.9, t)
					q.transform = Transform3D(Basis(), p)
					essais += 1
					if not espace.intersect_shape(q, 1).is_empty():
						bloques.append("(%.0f, %.0f)" % [p.x, p.z])
					t += 2.0
	return [bloques.is_empty(), "%d positions testées sur 12 voies de 600 m : %d bloquée(s)%s" % [essais, bloques.size(), "" if bloques.is_empty() else " : " + ", ".join(bloques.slice(0, 8))]]


func _test_garages() -> Array:
	var erreurs: Array[String] = []
	var espace := jeu.get_world_3d().direct_space_state
	var forme := BoxShape3D.new()
	forme.size = Vector3(1.9, 1.0, 1.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var nb := 0
	for z in Monde.zones_du_type("garage"):
		if z.region != "":
			continue   # garages des régions : construits à l'approche (tests du domaine regions)
		var g := Garage.de_zone(z.id)
		if g == null:
			erreurs.append("%s absent de la scène" % z.id)
			continue
		nb += 1
		if g.ponts.size() != z.ponts.size():
			erreurs.append("%s : %d ponts" % [z.id, g.ponts.size()])
		for i in g.ponts.size():
			var p := g.ponts[i].global_position
			if Vector2(p.x - z.ponts[i].x, p.z - z.ponts[i].z).length() > 0.05:
				erreurs.append("%s : pont %d mal placé" % [z.id, i])
			# allée libre de la rue jusqu'au pont, par sa porte (une voiture de 1,9 m passe)
			var depart := g.approche_pont(i)
			for k in 20:
				var c := depart.lerp(p, k / 20.0 * 0.82)
				q.transform = Transform3D(Basis(), c + Vector3(0, 0.9, 0))
				if not espace.intersect_shape(q, 1).is_empty():
					erreurs.append("%s : allée du pont %d bloquée en (%.1f, %.1f)" % [z.id, i, c.x, c.z])
					break
		for k: Array in [["etabli", g.etabli], ["etagere", g.etagere], ["accueil", g.comptoir]]:
			var n: Node3D = k[1]
			var ref: Vector2 = z[k[0]]
			if n == null or Vector2(n.global_position.x - ref.x, n.global_position.z - ref.y).length() > 1.0:
				erreurs.append("%s : %s absent ou loin de la position web" % [z.id, k[0]])
	return [erreurs.is_empty(), "%d garages en scène : ponts aux positions web, allées libres de la rue aux ponts, établi, étagère et comptoir présents%s" % [
		nb, "" if erreurs.is_empty() else " ; " + "; ".join(erreurs)]]


func _test_hauteur_sol() -> Array:
	var v := jeu.ville
	var mesures := {
		"trottoir": v.hauteur_sol(-30.0, 8.5),
		"chaussée": v.hauteur_sol(-30.0, 2.0),
		"entrée du Garage du Coin": v.hauteur_sol(-77.2, 8.5),
		"carrefour": v.hauteur_sol(0.0, 0.0),
		"trottoir d'angle": v.hauteur_sol(8.5, 8.5),
		"parvis des Pièces": v.hauteur_sol(22.0, 11.0),
	}
	var ok: bool = _proche(mesures["trottoir"], Ville.HAUTEUR_TROTTOIR, 0.001) and mesures["chaussée"] == 0.0 and mesures["entrée du Garage du Coin"] == 0.0 \
		and mesures["carrefour"] == 0.0 and _proche(mesures["trottoir d'angle"], Ville.HAUTEUR_TROTTOIR, 0.001) and _proche(mesures["parvis des Pièces"], Ville.HAUTEUR_TROTTOIR, 0.001)
	var l: Array[String] = []
	for k: String in mesures:
		l.append("%s %.2f m" % [k, mesures[k]])
	return [ok, ", ".join(l)]


## La voiture du joueur entre par la porte du pont du milieu de l'Atelier Ventoux, s'arrête sur le pont ; le joueur
## descend, vise la commande, appuie sur E : le pont monte.
func _test_pont_ventoux() -> Array:
	var g := Garage.de_zone("garage2")
	var pont := g.ponts[1]
	var v := jeu.voiture
	v.placer(g.approche_pont(1), g.cap_pont())
	var avant := Vector3(sin(g.cap_pont()), 0, cos(g.cap_pont()))
	v.commande_externe = {"gaz": 0.25, "volant": 0.0}
	var t := 0.0
	while (pont.global_position - v.global_position).dot(avant) > 0.45 and t < 25.0:
		v.commande_externe.gaz = 0.25 if v.vitesse_kmh() < 8.0 else 0.0
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {"gaz": -0.5, "volant": 0.0}
	while v.vitesse_kmh() > 0.1 and t < 30.0:
		await _images(1)
		t += 1.0 / 60.0
	v.commande_externe = {}
	await _images(10)
	var local := pont.global_transform.affine_inverse() * v.global_position
	if pont.voiture_en_place() != v:
		return [false, "voiture mal placée sur le pont du milieu (écart %.2f, %.2f m)" % [local.x, local.z]]
	await _appuyer("voiture")
	var j: Array[String] = []
	if not await _geste(pont.commande, "monde:pont:garage2:1", 0.0, j, Vector3(1, 0, -0.6)):
		return [false, "commande du pont : " + "; ".join(j)]
	var t_montee := 0.0
	while not pont.est_leve() and t_montee < 12.0:
		await _images(1)
		t_montee += 1.0 / 60.0
	return [pont.est_leve() and v.position.y > 1.7, "entrée en %.1f s par la porte du pont ; voiture à %.2f / %.2f m du centre ; pont levé en %.1f s, voiture à %.2f m" % [
		t, local.x, local.z, t_montee, v.position.y]]


func _test_evenements_zone() -> Array:
	var recus: Array[String] = []
	var f := func(nom: String, d: Dictionary) -> void:
		if nom.begins_with("monde:"):
			recus.append("%s %s" % [nom, d.get("zone", "")])
	Partie.evenement.connect(f)
	await _appuyer("voiture")
	jeu.pieton.placer(Vector3(-72.0, 0, 24.0), 0.0)
	await _images(30)
	jeu.pieton.placer(Vector3(-40.0, 0, 3.0), 0.0)
	await _images(30)
	Partie.evenement.disconnect(f)
	var ok := recus.has("monde:entre_zone garage1") and recus.has("monde:quitte_zone garage1")
	return [ok, "événements reçus : " + ", ".join(recus)]


## Une fonction anonyme gardée en variable statique jusqu'à l'arrêt du moteur corrompt la mémoire à la fermeture.
func _test_portes_oubliees() -> Array:
	var avant := AccesMonde._portes.size()
	jeu.queue_free()
	jeu = null
	await get_tree().process_frame
	return [avant > 0 and AccesMonde._portes.is_empty(), "%d portes d'autres domaines pendant la partie, %d après" % [avant, AccesMonde._portes.size()]]


## Mesuré à l'image : enrobé vers 110 sur 255 à midi (il sortait à 149, délavé). Estimation sans rendu : éclairement × teinte.
func _test_lumiere() -> Array:
	var erreurs: Array[String] = []
	jeu.ciel.regler_heure(720.0)
	var env := jeu.ciel.environnement
	jeu.ciel.regler_brume(1.0)
	if jeu.ciel.brume_a(Regions.VUE) < 0.99:
		erreurs.append("les unités cachées à %.0f m se verraient partir" % Regions.VUE)
	jeu.ciel.regler_brume(0.0)
	var brume_pres := jeu.ciel.brume_a(15.0)
	var brume_loin := jeu.ciel.brume_a(Regions.VUE_VILLE - 20.0)
	if brume_pres > 0.01 or jeu.ciel.brume_a(150.0) > 0.15:
		erreurs.append("voile au premier ou au deuxième plan (%.0f %% à 150 m)" % (jeu.ciel.brume_a(150.0) * 100.0))
	if brume_loin < 0.99:
		erreurs.append("la limite de vue se verrait")
	var soleil := jeu.ciel.soleil
	var recu := soleil.light_energy * soleil.global_basis.z.y + env.ambient_light_energy * 0.6
	var enrobe := (RouteMaillage.ASPHALTE.get_luminance() * recu)
	var valeur := Color(enrobe, enrobe, enrobe).linear_to_srgb().r * 255.0
	if valeur < 70.0 or valeur > 125.0:
		erreurs.append("enrobé trop clair ou trop sombre")
	# sous le toit d'un garage (n'importe lequel) : pas de reflet du ciel, ambiance faible
	jeu.camera.changer_mode("libre")
	for id: String in ["garage4", "garage1"]:
		jeu.camera.global_position = Garage.de_zone(id).W(0.0, 6.0, 1.7)
		await _images(50)
		if env.reflected_light_source != Environment.REFLECTION_SOURCE_DISABLED or env.ambient_light_energy > 0.35:
			erreurs.append("%s : lumière du dehors sous le toit" % id)
	jeu.camera.global_position = Vector3(0, 2, 60)
	await _images(50)
	if env.reflected_light_source != Environment.REFLECTION_SOURCE_SKY:
		erreurs.append("plus de reflet du ciel dehors")
	var clair := 0.72 * recu
	if clair > 1.3:
		erreurs.append("façades claires brûlées")
	return [erreurs.is_empty(), "brume %.0f %% à 15 m, %.0f %% à 150 m et %.0f %% à %.0f m ; enrobé vers %.0f sur 255%s" % [brume_pres * 100.0, jeu.ciel.brume_a(150.0) * 100.0, brume_loin * 100.0,
		Regions.VUE_VILLE - 20.0, valeur, "" if erreurs.is_empty() else " ; ERREURS : " + ", ".join(erreurs)]]


## Un lieu resté de jour en pleine nuit : ses appliques éteintes, ses portes éclairées par un soleil couché.
func _test_nuit_partout() -> Array:
	var avant := Partie.minute
	var faux: Array[String] = []
	for cas: Array in [[1380.0, 1.0], [780.0, 0.0]]:
		Partie.minute = cas[0]
		await _images(3)
		if absf(Partie.nuit - float(cas[1])) > 0.01:
			faux.append("Partie.nuit %.2f à %.0f h" % [Partie.nuit, cas[0] / 60.0])
		for id: String in Garage.par_zone:
			var g := Garage.de_zone(id)
			if g and g.construit and absf(float(g._mat_ext.get_shader_parameter("nuit")) - float(cas[1])) > 0.01:
				faux.append("%s à %.0f h" % [id, cas[0] / 60.0])
		var bat := jeu.find_child("Commissariat", true, false).get_node("Batiment") as MeshInstance3D
		if absf(float((bat.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter("nuit")) - float(cas[1])) > 0.01:
			faux.append("commissariat à %.0f h" % (cas[0] / 60.0))
	Partie.minute = avant
	await _images(2)
	return [faux.is_empty(), "%d garages suivis ; en retard : %s" % [Garage.par_zone.size(), faux]]


## La place des immeubles ne dépend ni des textures déjà en mémoire ni des parties d'avant (celle-ci n'est pas la première du moteur).
func _test_meme_ville() -> Array:
	var v := jeu.ville
	var somme := 0.0
	for r in v.emprises:
		somme += r.position.x * 1.3 + r.position.y * 0.7 + r.size.x
	return [v.nb_immeubles == 236 and absf(somme - SOMME_EMPRISES) < 0.1, "%d immeubles, somme %.2f" % [v.nb_immeubles, somme]]


## Rien de solide ailleurs que derrière les façades : chaque collision est loin des trottoirs, des entrées de garage et des portes.
## La portée se mesure depuis le centre d'un objet : si sa boîte est plus grande qu'elle, il s'efface sous les yeux du joueur.
func _test_portees() -> Array:
	var faux: Array[String] = []
	var n := 0
	await Regions.instance.preparer_autour(0.0, 1300.0, true)
	await Regions.instance.preparer_autour(1760.0, 430.0, true)
	for racine: Node in [jeu.ville, Regions.instance]:
		for g: GeometryInstance3D in racine.find_children("*", "GeometryInstance3D", true, false):
			if g.visibility_range_end <= 0.0:
				continue
			n += 1
			var b := g.global_transform * g.get_aabb()
			var demi := Vector2(b.size.x, b.size.z).length() * 0.5
			if demi > maxf(25.0, g.visibility_range_end * 0.8):
				faux.append("%s : portée %.0f m, demi-taille %.0f m" % [str(g.get_path()).get_slice("/Jeu/", 1), g.visibility_range_end, demi])
	# semis de toute la ville (leur boîte n'est pas connue sans affichage) : aucune portée d'ensemble
	for m in jeu.ville.mobilier.get_children():
		if m is MultiMeshInstance3D and (m as MultiMeshInstance3D).visibility_range_end > 0.0:
			faux.append("semis %s : portée %.0f m" % [m.name, (m as MultiMeshInstance3D).visibility_range_end])
	return [faux.is_empty(), "%d objets à portée limitée%s" % [n, "" if faux.is_empty() else " ; %d trop courtes : " % faux.size() + " | ".join(faux.slice(0, 14))]]


func _test_arrets_bus() -> Array:
	var v := jeu.ville
	var erreurs: Array[String] = []
	var gares: Array[Vector2] = []
	for g: Garage in v.garages.values():
		for p in g.places_clients:
			gares.append(Vector2(p.x, p.z))
	for i in 12:
		var g := jeu.get_node_or_null("Garee%d" % i) as Node3D
		if g:
			gares.append(Vector2(g.global_position.x, g.global_position.z))
	var par_ligne := {}
	for a in ArretsBus.ARRETS:
		var nom: String = a.nom
		par_ligne[a.ligne] = int(par_ligne.get(a.ligne, 0)) + 1
		var sens: Vector2 = a.sens
		# l'avant du bus sur la file de stationnement, à droite de son sens de marche
		var axe := ArretsBus.point(a, 0.0, 0.0)
		var pos: float = axe.y if absf(sens.x) > 0.5 else axe.x
		if not (Monde.RZ if absf(sens.x) > 0.5 else Monde.RX).any(func(r: float) -> bool: return absf(r - pos) < 0.01):
			erreurs.append("%s : pas sur la file de stationnement" % nom)
		for d in int(ArretsBus.LONG_BUS) + 1:
			var p := ArretsBus.point(a, d, Ville.STATIONNEMENT)
			for r: float in (Monde.RX if absf(sens.x) > 0.5 else Monde.RZ):
				if absf((p.x if absf(sens.x) > 0.5 else p.y) - r) < 25.0:
					erreurs.append("%s : carrefour à moins de 25 m" % nom)
			for b in v.bateaux + v.seuils:
				if b.grow(0.5).has_point(ArretsBus.point(a, d, 8.5)):
					erreurs.append("%s : entrée de garage ou portail" % nom)
			for q in Monde.zones():
				if (q.porte as Vector2).distance_to(ArretsBus.point(a, d, 10.0)) < 3.0:
					erreurs.append("%s : devant la porte de %s" % [nom, q.id])
		var debut := ArretsBus.point(a, -ArretsBus.DEVANT, 4.0)
		var file := Rect2(debut, Vector2.ZERO).expand(ArretsBus.point(a, ArretsBus.LONG_BUS + ArretsBus.DERRIERE, 7.0))
		for g in gares:
			if file.grow(1.0).has_point(g):
				erreurs.append("%s : voiture garée en %s" % [nom, g])
		# le trottoir : rien d'autre que l'arrêt
		var e := ArretsBus.emprise(a)
		for b in v.emprises:
			if b.intersects(e):
				erreurs.append("%s : contre un bâtiment" % nom)
		for l in v.mobilier.lampadaires:
			if l.y < 7.0 and e.grow(0.2).has_point(Vector2(l.x, l.z)):
				erreurs.append("%s : lampadaire" % nom)
		var attente := 0
		for p in v.mobilier.places:
			if e.grow(0.6).has_point(Vector2(p.pos.x, p.pos.z)):
				if p.genre == "abribus":
					attente += 1
				else:
					erreurs.append("%s : %s sur l'arrêt" % [nom, p.genre])
		if attente < 4:
			erreurs.append("%s : %d places pour attendre" % [nom, attente])
	# chaque ligne tourne toujours à gauche
	for ligne: int in par_ligne:
		var l := ArretsBus.ARRETS.filter(func(a: Dictionary) -> bool: return a.ligne == ligne)
		for i in l.size():
			var s0: Vector2 = l[i].sens
			var s1: Vector2 = l[(i + 1) % l.size()].sens
			if s0 != s1 and s1 == Vector2(-s0.y, s0.x):
				erreurs.append("ligne %d : virage à droite après %s" % [ligne + 1, l[i].nom])
	return [erreurs.is_empty() and ArretsBus.ARRETS.size() >= 8, "%d arrêts, par ligne %s%s" % [ArretsBus.ARRETS.size(), par_ligne, "" if erreurs.is_empty() else " ; " + "; ".join(erreurs.slice(0, 10))]]


func _test_coeurs() -> Array:
	var faux: Array[String] = []
	var v := jeu.ville
	var solides := v.coeurs.get_node("Collisions").get_children()
	for c: StaticBody3D in solides:
		var p := Vector2(c.position.x, c.position.z)
		var forme := (c.get_child(0) as CollisionShape3D).shape
		var demi := Vector2(0.15, 0.15)
		if forme is BoxShape3D:
			var t := (forme as BoxShape3D).size
			var tourne := absf(sin(c.rotation.y)) > 0.7
			demi = Vector2(t.z if tourne else t.x, t.x if tourne else t.z) * 0.5
		var r := Rect2(p - demi, demi * 2.0)
		for coin: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), p]:
			if v.hauteur_sol(coin.x, coin.y) > 0.01 or minf(_ecart(coin.x), _ecart(coin.y)) < Ville.BORD_TROTTOIR + 2.0 or Monde.entree_de_garage(coin):
				faux.append("solide sur un trajet en %s" % coin)
		for q in Monde.zones_ville():
			if r.grow(4.0).has_point(q.porte) or r.grow(4.0).has_point(q.entree):
				faux.append("devant %s" % q.id)
	for a in v.amenages:
		for b in v.emprises:
			if a.intersects(b.grow(0.3)):
				faux.append("%s dans un bâtiment %s" % [a, b])
		for b in v.seuils:
			if a.intersects(b):
				faux.append("%s devant une porte" % a)
	for a: Array in v.mobilier.arbres:
		if a[1].y < 0.01 and v.amenages.any(func(r: Rect2) -> bool: return r.has_point(Vector2(a[1].x, a[1].z))):
			faux.append("arbre planté dans un aménagement en %s" % a[1])
	var dessins := v.coeurs.find_children("*", "GeometryInstance3D", true, false)
	dessins = dessins.filter(func(n: Node) -> bool: return not str(n.get_path()).contains("/Garees"))          # comptées avec celles des régions
	if dessins.size() > CoeursIlot.ILOTS.size() * 4:
		faux.append("%d maillages" % dessins.size())
	# le joueur entre toujours en voiture dans sa cour, derrière le studio, par l'avenue
	var forme := BoxShape3D.new()
	forme.size = Vector3(2.1, 1.0, 2.1)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var trajet: Array[Vector2] = [Vector2(-4.0, 30.0), Vector2(-29.5, 30.0), Vector2(-31.0, 44.0)]
	for i in 2:
		for d in int(trajet[i].distance_to(trajet[i + 1])):
			var p := trajet[i].move_toward(trajet[i + 1], d)
			q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.y))
			if not jeu.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				faux.append("cour du joueur bloquée en %s" % p)
	v.coeurs.regler_qualite(0)
	for i in v.coeurs._par_ilot:
		if i.decor and (i.decor.racine as Node3D).visible:
			faux.append("voitures garées en qualité Basse")
	v.coeurs.regler_qualite(Reglages.qualite)
	# hall vitré : la coque se voit de loin, les meubles non
	for id: String in ["pieces", "ecole"]:
		var portees := {}
		for n: GeometryInstance3D in v.get_node("Hall_" + id).find_children("*", "GeometryInstance3D", true, false):
			portees[n.visibility_range_end] = true
		if not (portees.has(0.0) and portees.has(HallVitre.PORTEE_MEUBLES)):
			faux.append("hall %s : portées %s" % [id, portees.keys()])
	return [faux.is_empty() and solides.size() > 20, "%d solides, %d maillages ; %s" % [solides.size(), dessins.size(), faux.slice(0, 5)]]


func _ecart(x: float) -> float:
	return minf(absf(x), absf(absf(x) - 150.0))


## Les grands murs fondus portent leur hauteur dans leurs sommets ; chaque garage sait de quel côté est sa façade d'accueil.
func _test_murs() -> Array:
	var faux: Array[String] = []
	var n := Node3D.new()
	jeu.add_child(n)
	Outils3D.boite(n, Vector3(8, 5, 0.3), Vector3(0, 2.5, 0), Outils3D.mur_exterieur(Color.GRAY, 5.2, 0.8, 0.4))
	Outils3D.boite(n, Vector3(1, 1, 1), Vector3(3, 0.5, 0), Outils3D.materiau(Color.GRAY, 0.8, 0.4))
	Outils3D.fusionner(n)
	var fondus := n.find_children("*", "MeshInstance3D", true, false)
	var hauteurs := {}
	for v: Vector2 in ((fondus[0] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
		hauteurs[snappedf(floorf(v.x * 0.5) * 0.1, 0.1)] = snappedf(fmod(v.x, 2.0), 0.01)
	if fondus.size() != 1 or hauteurs != {5.2: 0.8, 0.0: 0.8}:
		faux.append("mur fondu : %d maillages, hauteurs %s" % [fondus.size(), hauteurs])
	n.queue_free()
	for id: String in Garage.par_zone:
		var g := Garage.de_zone(id)
		if g and g.construit:
			var d: Vector2 = g._mat_ext.get_shader_parameter("devant")
			if d.distance_to(-(g.zone.n as Vector2)) > 0.01:
				faux.append("%s : façade %s" % [id, d])
	var avant := Reglages.qualite
	for q: int in [0, 2]:
		Reglages.qualite = q
		jeu.ville.regler_usure()
		for mat: ShaderMaterial in [jeu.ville.batiments.materiau_facade, Outils3D._materiau_couleur()]:
			if bool(mat.get_shader_parameter("usure")) != (q > 0):
				faux.append("usure en qualité %d" % q)
	Reglages.qualite = avant
	jeu.ville.regler_usure()
	return [faux.is_empty(), "%s" % [faux.slice(0, 5)]]


## Relit les tampons donnés au moteur : chaque plante doit être sur de l'herbe nue, et les hautes loin des portes et des entrées.
func _test_verdure() -> Array:
	var v := jeu.ville.verdure
	var faux: Array[String] = []
	var n := [0, 0, 0]
	var pire := 0
	for i in range(-12, 13):
		for j in range(-12, 13):
			var debut := Time.get_ticks_usec()
			var t := v._semer(Vector2i(i, j))
			var duree := Time.get_ticks_usec() - debut
			for essai in 4:                    # une case vraiment lente l'est à chaque fois ; une machine occupée, non
				if duree < 8000:
					break
				debut = Time.get_ticks_usec()
				v._semer(Vector2i(i, j))
				duree = mini(duree, Time.get_ticks_usec() - debut)
			pire = maxi(pire, duree)
			for g in 3:
				for k in range(0, t[g].size(), 16):
					var p := Vector2(t[g][k + 3], t[g][k + 11])
					n[g] += 1
					if not v.pelouse(p, 0.05):
						faux.append("%s hors de l'herbe" % p)
					if g < 2 and v.gene(p):
						faux.append("%s gêne" % p)
	if v._semer(Vector2i(3, 3)) != v._semer(Vector2i(3, 3)):
		faux.append("tirage changeant")
	for genre: int in [Arbres.HAIE, Arbres.Essence.BUISSON]:
		var haut := Arbres.maillage(genre).get_aabb().end.y * (1.0 if genre == Arbres.HAIE else 0.72) + (0.0 if genre == Arbres.HAIE else 0.32)
		if haut > Verdure.HAUTEUR_MAX + 0.25:
			faux.append("trop haute : %.2f m" % haut)
	var semis := v.get_children().filter(func(x: Node) -> bool: return x is MultiMeshInstance3D)
	return [faux.is_empty() and semis.size() == 3 and n.min() > 100 and pire < 8000, "%d haies, %d arbustes, %d touffes ; case la plus longue %.1f ms ; %s" % [n[0], n[1], n[2], pire / 1000.0, faux.slice(0, 4)]]


## Les nuages sont un décor : le passage du ciel qui éclaire la scène ne doit pas les dessiner. Leur teinte suit l'heure (jamais plus
## clairs que l'horizon en pleine nuit) et leur texture se raccorde bord à bord.
func _test_nuages() -> Array:
	var faux: Array[String] = []
	var ciel := jeu.ciel
	if not ciel.ciel_mat.shader.code.contains("if (!AT_CUBEMAP_PASS"):
		faux.append("les nuages éclairent la scène")
	var bruit := ciel.ciel_mat.get_shader_parameter("bruit") as NoiseTexture2D
	if bruit == null or not bruit.seamless:
		faux.append("texture absente ou à couture")
	var clarte: Array[float] = []
	for m: float in [780.0, 1190.0, 1380.0]:
		ciel.regler_heure(m)
		var clair: Color = ciel.ciel_mat.get_shader_parameter("nuage_clair")
		var ombre: Color = ciel.ciel_mat.get_shader_parameter("nuage_ombre")
		clarte.append(clair.get_luminance())
		if ombre.get_luminance() >= clair.get_luminance():
			faux.append("dessous plus clair que le dessus à %.0f h" % (m / 60.0))
		if not ciel.environnement.fog_light_color.is_equal_approx(ciel.ciel_mat.get_shader_parameter("horizon")):
			faux.append("la brume n'a plus la teinte de l'horizon")
	if clarte[2] > 0.2 or clarte[0] < 0.8:
		faux.append("teintes %s" % [clarte])
	ciel.regler_heure(Partie.minute)
	return [faux.is_empty(), "clarté midi, couchant, nuit : %s ; %s" % [clarte, faux]]


## Godot 4.7.2 : un programme qui en inclut un autre, lu par le fil de lecture du démarrage (EcranDemarrage), laisse le moteur bloqué
## à la fermeture. `load` le lit plus tard, sur le fil principal.
func _test_inclusions() -> Array:
	var avec: Array[String] = []
	var faux: Array[String] = []
	var scripts: Array[String] = []
	var dossiers: Array[String] = ["res://scripts"]
	while not dossiers.is_empty():
		var d: String = dossiers.pop_back()
		for sous in DirAccess.get_directories_at(d):
			dossiers.append(d.path_join(sous))
		for f in DirAccess.get_files_at(d):
			if f.get_extension() == "gdshader" and "#include" in FileAccess.get_file_as_string(d.path_join(f)):
				avec.append(f)
			elif f.get_extension() == "gd":
				scripts.append(d.path_join(f))
	for f in scripts:
		for ligne in FileAccess.get_file_as_string(f).split("\n"):
			if "preload(" in ligne and avec.any(func(x: String) -> bool: return ("/" + x) in ligne):
				faux.append("%s : %s" % [f.get_file(), ligne.strip_edges()])
	return [faux.is_empty() and avec.size() >= 5, "%d programmes à #include ; %s" % [avec.size(), faux]]


## Trottoirs en grandes bandes blanches, ou usure posée de travers : elle suit l'abscisse et l'écart à l'axe donnés à chaque sommet.
func _test_sols() -> Array:
	var faux: Array[String] = []
	var ch := Chemin.new(PackedVector2Array([Vector2(1000, 20), Vector2(1000, 60)]))
	var m := RouteMaillage.new()
	m._rue({"a": {"genre": "bout"}, "b": {"genre": "bout"}, "chemin": ch}, ch, 0.0, 40.0)
	m.dalle(Rect2(1010, 20, 9, 9), 0.02, Color(0.15, 0.15, 0.155, 1.0))
	var t := m.st_route.commit().surface_get_arrays(0)
	var vus := {}
	for i in (t[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var p: Vector3 = t[Mesh.ARRAY_VERTEX][i]
		var uv: Vector2 = t[Mesh.ARRAY_TEX_UV][i]
		var c: Color = t[Mesh.ARRAY_COLOR][i]
		var ecart := absf(p.x - 1000.0)
		if (t[Mesh.ARRAY_NORMAL][i] as Vector3).y < 0.5:
			continue
		if p.x > 1008.0:
			vus["cour"] = true
			if absf(c.a - RouteMaillage.SANS_VOIES) > 0.01:
				faux.append("cour prise pour une route")
		elif c.a > 0.1:
			vus["route" if c.a > 0.9 else "dalles"] = true
			if absf(absf(uv.y) - ecart) > 0.02:
				faux.append("écart %.2f à %.2f m de l'axe" % [uv.y, ecart])
			if c.a < 0.9 and c.r > 0.5:
				faux.append("trottoir blanc")
	m.corps.free()
	var avant := Reglages.qualite
	for q: int in [0, 2]:
		Reglages.qualite = q
		jeu.ville.regler_usure()
		for mat: ShaderMaterial in [jeu.ville.materiau_sol, RouteMaillage.materiau_route]:
			if bool(mat.get_shader_parameter("usure")) != (q > 0):
				faux.append("usure en qualité %d" % q)
	Reglages.qualite = avant
	jeu.ville.regler_usure()
	return [faux.is_empty() and vus.size() == 3, "matières vues : %s ; %s" % [vus.keys(), faux.slice(0, 4)]]


## Donner au moteur la finesse des ombres le fait tout recompiler, même inchangée : seulement quand elle change.
func _test_filtre_ombres() -> Array:
	jeu.appliquer_qualite()
	var actuelle := Ciel._filtre as RenderingServer.ShadowQuality
	var autre := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if actuelle != RenderingServer.SHADOW_QUALITY_SOFT_HIGH else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	var encore := Ciel._filtrer_les_ombres(actuelle)
	var change := Ciel._filtrer_les_ombres(autre)
	var remis := Ciel._filtrer_les_ombres(actuelle)
	return [actuelle >= 0 and not encore and change and remis, "même finesse redonnée : %s ; changée : %s ; remise : %s" % [encore, change, remis]]


func _test_cour() -> Array:
	var cour := jeu.find_child("CourNoir", true, false) as CourNoir
	if cour == null:
		return [false, "cour absente"]
	var fixes := 0
	for n: Node in cour.find_children("*", "MeshInstance3D", true, false):
		var libre := false
		for m: Node in cour.chandelles + [cour._voisine]:
			libre = libre or m.is_ancestor_of(n)
		fixes += 0 if libre else 1
	var decor := cour.get_node("Decor") as Node3D
	var boite := AABB()
	for n: Node in decor.find_children("*", "MeshInstance3D", true, false):
		boite = boite.merge((n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()) if boite.has_volume() else (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
	# du trottoir de la cour jusqu'au toit de la maison voisine
	var ok := fixes <= 8 and boite.size.y > 6.0 and boite.size.x > 35.0 and cour._barriere.get_child_count() == 1
	return [ok, "%d maillages fixes ; décor de %.0f × %.0f m, %.1f m de haut" % [fixes, boite.size.x, boite.size.z, boite.size.y]]


## Chaque garage de la ville : 0, 1, 2 puis 4 rayonnages, contre le mur du fond, sans toucher un meuble ; puis l'achat en jeu.
func _test_reserve() -> Array:
	var erreurs: Array[String] = []
	var comptes: Array[String] = []
	for zid: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[zid]
		var r := ReserveGarage.poser(g, 3)
		comptes.append("%s %d" % [zid, r.places.size()])
		if r.places.size() < 2:
			erreurs.append("%s : %d rayonnage(s) sur 4" % [zid, r.places.size()])
		g.remove_child(r)
		r.free()
	var car := jeu.get_meta("carriere") as Carriere
	var veille := jeu.find_child("ReservesGarages", true, false) as ReservesGarages
	car.embaucher("patron")
	var niveaux: Array[int] = []
	for n in 4:
		car.patron.G("garage1").niv = n
		veille.verifier()
		var r := Garage.de_zone("garage1").get_node_or_null("ReserveAgrandie") as ReserveGarage
		niveaux.append(r.places.size() if r else 0)
	if niveaux != [0, 1, 2, 4]:
		erreurs.append("Garage du Coin : %s" % str(niveaux))
	return [erreurs.is_empty(), "rayonnages au dernier niveau : %s ; niveaux 0 à 3 au Garage du Coin : %s%s" % [", ".join(comptes), str(niveaux),
		"" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## js/47 : X baisse les yeux du joueur ; on marche plus lentement, on ne court pas, et l'on est debout en montant en voiture.
func _test_se_baisser() -> Array:
	var r := {}
	jeu.descendre()
	var p := jeu.pieton
	p.placer(Vector3(-40, 0, 6.5), PI * 0.5)
	await _images(5)
	r.debout = _proche(p.tete.position.y, Pieton.HAUTEUR_YEUX, 0.02)
	await _appuyer("accroupir")
	await _images(60)
	r.baisse = p.accroupi and _proche(p.tete.position.y, Pieton.HAUTEUR_YEUX_BAISSE, 0.02)
	p.commande_externe = {"avant": 1.0, "courir": true}
	await _images(40)
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	r.lent = v > 1.0 and v <= Pieton.MARCHE_BAISSE + 0.05
	p.commande_externe = {}
	await _appuyer("accroupir")
	await _images(60)
	r.releve = not p.accroupi and _proche(p.tete.position.y, Pieton.HAUTEUR_YEUX, 0.02)
	# un panneau ouvert garde la touche pour lui
	(jeu.find_child("AccesMonde", true, false) as AccesMonde).ouvrir(Monde.zone("banque"))
	await _images(3)
	await _appuyer("accroupir")
	r.panneau = not p.accroupi
	Interface.fermer_tout()
	await _images(3)
	# monter en voiture relève
	await _appuyer("accroupir")
	await _images(5)
	var avant := p.accroupi
	jeu.monter(jeu.voiture)
	await _images(3)
	jeu.descendre()
	await _images(3)
	r.voiture = avant and not p.accroupi and _proche(p.tete.position.y, Pieton.HAUTEUR_YEUX, 0.02)
	r.commande = Reglages.conflits("accroupir").is_empty() and "accroupir" in Reglages.ACTIONS_MODIFIABLES and Reglages.nom_bouton("accroupir") == "X"
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; marche baissée %.1f m/s" % [r, v]]


## Rues commerçantes : assez de commerces, deux voisins jamais pareils, tous les noms servis, fenêtres de plusieurs types ;
## les devantures restent dans les maillages de façades (31 pour toute la ville), sous le premier étage.
func _test_commerces() -> Array:
	var erreurs: Array[String] = []
	var bat := jeu.ville.batiments
	var poses := bat.devantures.poses
	var noms := {}
	for i in poses.size():
		var c := poses[i]
		noms[c.nom] = true
		if float(c.l) < 4.5 or float(c.l) > 10.5:
			erreurs.append("%s : %.1f m de large" % [c.nom, c.l])
		if absf(c.porte) > float(c.l) * 0.5 - 0.7:
			erreurs.append("%s : porte hors de la vitrine" % c.nom)
		if i > 0 and c.nom == poses[i - 1].nom and (c.pos as Vector3).distance_to(poses[i - 1].pos) < 30.0:
			erreurs.append("deux %s côte à côte" % c.nom)
	if poses.size() < 80:
		erreurs.append("%d commerces" % poses.size())
	if noms.size() < Devantures.NB_VILLE - 2:
		erreurs.append("%d noms différents" % noms.size())
	# noms peints : chacun entier dans la planche, tracé d'un bout à l'autre, sans mordre sur son voisin
	var planche := Devantures.planche()
	var image: Image = (planche.texture as Texture2D).get_image()
	var places: Array = (planche.noms as Dictionary).values()
	for nom: String in planche.noms:
		var r := Rect2i(planche.noms[nom] as Rect2)
		if not Rect2i(Vector2i.ZERO, image.get_size()).encloses(r):
			erreurs.append("%s dépasse de la planche" % nom)
			continue
		var encre := image.get_region(r)
		encre.clear_mipmaps()
		encre.convert(Image.FORMAT_RGBA8)
		var colonnes := [r.size.x, 0]
		for x in r.size.x:
			for y in range(0, r.size.y, 2):
				if encre.get_pixel(x, y).r > 0.5:
					colonnes = [mini(colonnes[0], x), maxi(colonnes[1], x)]
		if colonnes[0] < 2 or colonnes[0] > 18 or colonnes[1] < r.size.x - 18 or colonnes[1] > r.size.x - 4:
			erreurs.append("%s : tracé de %d à %d sur %d" % [nom, colonnes[0], colonnes[1], r.size.x])
	for i in places.size():
		for j in i:
			if (places[i] as Rect2).intersects(places[j]):
				erreurs.append("deux noms se chevauchent dans la planche")
	var maillages := jeu.ville.find_children("Facades_*", "MeshInstance3D", false, false)
	var types := {}
	for mi: MeshInstance3D in maillages:
		for uv in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
			var code := roundi(uv.x)
			if code % 100 / 10 < 3:
				types[code / 100 % 10] = true
	if types.size() < Batiments.FENETRES.size():
		erreurs.append("%d types de fenêtres" % types.size())
	if maillages.size() > 24:
		erreurs.append("%d maillages de façades" % maillages.size())
	return [erreurs.is_empty(), "%d commerces, %d noms, %d types de fenêtres, %d maillages de façades%s" % [poses.size(), noms.size(), types.size(),
		maillages.size(), "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## La fusion ne relit pas chaque pièce : ce qu'elle pose doit être, sommet par sommet, ce que ces pièces montraient.
func _test_formes_fondues() -> Array:
	var racine := Node3D.new()
	add_child(racine)
	var mat := Outils3D.materiau(Color(0.3, 0.5, 0.7))
	var pieces: Array[MeshInstance3D] = []
	pieces.append(Outils3D.boite(racine, Vector3(1.3, 0.2, 2.7), Vector3(3, 1, -2), mat))
	pieces.append(Outils3D.boite(racine, Vector3(1.3, 0.2, 2.7), Vector3(-3, 1, -2), mat))
	pieces.append(Outils3D.boite(racine, Vector3(0.4, 5.0, 0.4), Vector3(0, 2, 0), mat))
	pieces.append(Outils3D.cylindre(racine, 0.3, 1.2, Vector3(1, 0, 1), mat, 12))
	pieces.append(Outils3D.cylindre(racine, 0.3, 1.2, Vector3(2, 0, 1), mat, 12))
	(pieces[4].mesh as CylinderMesh).top_radius = 0.05          # retouché après coup : il ne doit pas ressembler à son voisin
	pieces[1].rotation.y = 0.7
	var partage := pieces[0].mesh == pieces[1].mesh and pieces[3].mesh != pieces[4].mesh
	var attendus := PackedVector3Array()
	for m in pieces:
		attendus.append_array(m.transform * (m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	Outils3D.fusionner(racine)
	var obtenus: PackedVector3Array = (racine.get_child(0) as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ecart := 0.0
	if obtenus.size() == attendus.size():
		for i in obtenus.size():
			ecart = maxf(ecart, obtenus[i].distance_to(attendus[i]))
	var seul := racine.get_child_count() == 1
	racine.queue_free()
	return [partage and seul and obtenus.size() == attendus.size() and ecart < 1e-5, "%d sommets sur %d, écart %.6f m" % [obtenus.size(), attendus.size(), ecart]]


## Neuf essences ; un arbre entier (tronc et feuillage) tient dans un maillage de moins de 520 triangles et une seule matière ;
## les arbres d'une même rue sont de la même essence ; les tronçons de rue restent dégagés sous les couronnes (1,9 m).
func _test_arbres() -> Array:
	var erreurs: Array[String] = []
	var tailles: Array[int] = []
	for e: int in Arbres.TEINTES:
		var m := Arbres.maillage(e)
		var pts: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		tailles.append(floori(pts.size() / 3.0))
		if pts.size() > 520 * 3 or m.get_surface_count() != 1:
			erreurs.append("essence %d : %d triangles" % [e, pts.size() / 3])
		if e != Arbres.Essence.BUISSON:          # l'ombre : bien plus légère, même silhouette
			var o := Arbres.maillage(e + Arbres.OMBRE)
			var part := float((o.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / pts.size()
			var ecart := (o.get_aabb().get_center() - m.get_aabb().get_center()).length() + (o.get_aabb().size - m.get_aabb().size).length()
			if part > 0.6 or ecart > 1.6:
				erreurs.append("essence %d : ombre à %.0f %% des triangles, silhouette à %.1f m" % [e, part * 100.0, ecart])
		if e in [Arbres.Essence.PLATANE, Arbres.Essence.TILLEUL, Arbres.Essence.BOULEAU]:
			for p in pts:
				if p.y < 1.9 and Vector2(p.x, p.z).length() > 0.6:
					erreurs.append("essence %d : feuillage à %.1f m du sol" % [e, p.y])
					break
	var mob := jeu.ville.mobilier
	var par_rue := {}
	var total := 0
	for mmi in mob.find_children("Arbres*", "MultiMeshInstance3D", false, false):
		var mm := (mmi as MultiMeshInstance3D).multimesh
		total += mm.instance_count
		if (mmi as MultiMeshInstance3D).material_override != Arbres.materiau():
			erreurs.append("%s : autre matière" % mmi.name)
	for a: Array in mob.arbres:
		if a[1].y > 0.01 and absf(a[1].z - Monde.RZ[1]) < 9.0 and absf(a[1].x) < 60.0:
			par_rue[a[0]] = true
	if par_rue.size() != 1:
		erreurs.append("%d essences au centre de la Rue Principale" % par_rue.size())
	var ombres := mob.find_children("*", "MultiMeshInstance3D", false, false).filter(func(n: GeometryInstance3D) -> bool: return n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if ombres.reduce(func(n: int, o: MultiMeshInstance3D) -> int: return n + o.multimesh.instance_count, 0) != total:
		erreurs.append("des arbres sans ombre, ou l'inverse")
	if total < 120:
		erreurs.append("%d arbres" % total)
	return [erreurs.is_empty(), "%d arbres en ville ; triangles par essence %s%s" % [total, tailles, "" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs)]]


## Sur un comptoir : rien de plus de 45 cm, rien de plus de 12 cm devant celui à qui l'on parle, un écran allumé de chaque côté ;
## le point d'interaction de chaque garage est au-dessus de cette zone dégagée.
func _test_accueil() -> Array:
	var erreurs: Array[String] = []
	var n := Node3D.new()
	add_child(n)
	PosteAccueil.comptoir(n, 0.0, Color("e86a1c"))
	var pieces := 0
	var lumineux := 0
	var haut := 0.0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b := mi.global_transform * mi.get_aabb()
		pieces += 1
		haut = maxf(haut, b.end.y)
		if b.end.y > 0.12 and b.end.x > 0.0 and b.position.x < 0.55:
			erreurs.append("objet de %.2f m devant le patron, x = %.2f" % [b.end.y, b.get_center().x])
		if b.end.x > 1.42 or b.position.x < -1.42 or absf(b.get_center().z) > 0.5:
			erreurs.append("objet hors du plateau : %s" % b.get_center())
		var m := mi.material_override as StandardMaterial3D
		if m and m.emission_enabled and b.size.y > 0.2 and b.size.x > 0.3:
			lumineux += 1
	n.free()
	if haut > 0.45 or lumineux < 2 or pieces < 100:
		erreurs.append("%.2f m de haut, %d écrans, %d pièces" % [haut, lumineux, pieces])
	var garages := 0
	for zid: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[zid]
		if g.comptoir == null:
			continue
		garages += 1
		if (g.place_client - g.comptoir.global_position).length() > 1.8:
			erreurs.append("%s : client trop loin du comptoir" % zid)
	return [erreurs.is_empty(), "%d pièces, %.2f m de haut, %d écrans allumés ; %d garages%s" % [pieces, haut, lumineux, garages,
		"" if erreurs.is_empty() else " ; ERREURS : " + "; ".join(erreurs.slice(0, 6))]]


## Garage du Coin tenu par un autre : une personne à l'accueil, qui regarde le joueur puis s'écarte s'il passe derrière le comptoir.
## Ventoux : trois personnes, hors des allées des ponts. La nuit : personne. Joueur patron : personne de plus que son équipe.
func _test_personnel() -> Array:
	var r := {}
	var notes: Array[String] = []
	var pl := jeu.find_child("PersonnelLieux", true, false) as PersonnelLieux
	pl.set_process(false)
	jeu.descendre()
	Partie.minute = 10.0 * 60.0
	var g1: Garage = jeu.garage
	var client := g1.place_client * Vector3(1, 0, 1)
	jeu.pieton.placer(client, 0.0)
	pl.suivre()
	var x: Dictionary = pl.gens.get("accueil|garage1", {})
	r.accueil = not x.is_empty()
	if x.is_empty():
		return [false, "personne à l'accueil : %s" % [pl.gens.keys()]]
	var p: Personnage = x.perso
	r.derriere = ((p.global_position - g1.comptoir.global_position) * Vector3(1, 0, 1)).dot(client - g1.comptoir.global_position * Vector3(1, 0, 1)) < 0.0
	r.regarde = p.regard.distance_to(jeu.pieton.global_position) < 0.1
	r.sans_corps = p.find_children("*", "CollisionObject3D", true, false).is_empty()
	var ici: Vector3 = x.ici
	jeu.pieton.placer(ici + Vector3(0.3, 0, 0), 0.0)
	pl.suivre()
	r.cede = x.a_l_ecart and p.en_marche()
	await _images(120)
	r.ecarte = p.global_position.distance_to(ici) > 0.6
	jeu.pieton.placer(client, 0.0)
	pl.suivre()
	await _images(120)
	r.revient = p.global_position.distance_to(ici) < 0.1
	# Ventoux : personne dans l'allée d'un pont
	var g2 := Garage.de_zone("garage2")
	jeu.pieton.placer(g2.place_client * Vector3(1, 0, 1), 0.0)
	pl.suivre()
	var equipe := pl.gens.keys().filter(func(k: String) -> bool: return k.ends_with("|garage2"))
	r.ventoux = equipe.size() == 3
	r.allees = true
	for k: String in equipe:
		for pt in g2.ponts:
			var l: Vector3 = pt.global_transform.affine_inverse() * (pl.gens[k].ici as Vector3)
			if absf(l.x) < 1.6 and absf(l.z) < 3.2:
				r.allees = false
				notes.append("%s sur un pont" % k)
	# garage à vendre : vide
	r.a_vendre = not pl.tenu("garage5")
	# fermé : on ne disparaît pas sous les yeux du joueur, mais dès qu'il est à plus de 16 m
	Partie.minute = 22.0 * 60.0
	pl.suivre()
	r.reste = pl.gens.has("accueil|garage2")
	jeu.pieton.placer(Vector3(60.0, 0, 5.0), 0.0)
	pl.suivre()
	r.nuit = pl.gens.is_empty()
	# patron : ses salariés seulement
	Partie.minute = 10.0 * 60.0
	(jeu.get_meta("carriere") as Carriere).embaucher("patron")
	jeu.pieton.placer(client, 0.0)
	pl.suivre()
	r.patron = not pl.gens.has("accueil|garage1")
	pl.set_process(true)
	return [r.values().all(func(b: bool) -> bool: return b), "%s ; Ventoux : %s%s" % [r, equipe, " ; " + "; ".join(notes) if notes else ""]]


## On voit le hall depuis le trottoir (rien ne le bouche), la personne est derrière son guichet, et la porte sert toujours.
func _test_halls() -> Array:
	var erreurs: Array[String] = []
	var pl := jeu.find_child("PersonnelLieux", true, false) as PersonnelLieux
	pl.set_process(false)
	if jeu.mode == "volant":
		jeu.descendre()
	Partie.minute = 11.0 * 60.0
	for id: String in ["pieces", "ecole", "banque", "bureau"]:
		var q := Monde.zone(id)
		var h := jeu.ville.get_node_or_null("Hall_" + id) as Node3D
		if h == null or not jeu.ville.guichets.has(id):
			erreurs.append("%s : pas de hall" % id)
			continue
		var g: Dictionary = jeu.ville.guichets[id]
		var dehors := Vector3(-q.n.x, 0, -q.n.y)
		var entree := Vector3(q.entree.x, 0, q.entree.y)
		if (g.ici - entree).dot(dehors) > -1.0 or (g.ici - entree).dot(dehors) < -HallVitre.PROFONDEUR or (g.vers - g.ici).dot(dehors) < 1.0:
			erreurs.append("%s : guichet mal placé" % id)
		# lumières : aucune source réelle de plus
		if not h.find_children("*", "Light3D", true, false).is_empty():
			erreurs.append("%s : source de lumière" % id)
		jeu.pieton.placer(entree + dehors * 3.0, 0.0)
		pl.suivre()
		var x: Dictionary = pl.gens.get("guichet|" + id, {})
		if x.is_empty() or (x.perso as Personnage).regard.distance_to(jeu.pieton.global_position) > 0.1:
			erreurs.append("%s : personne ne nous regarde" % id)
		# la façade est ouverte au milieu : aucune face du bâtiment entre le trottoir et le guichet
		var cote := Vector3.UP.cross(dehors) * 1.6
		if _touche_ville(entree + dehors * 0.4 + cote + Vector3(0, 1.5, 0), -dehors, HallVitre.PROFONDEUR - 0.5):
			erreurs.append("%s : façade murée devant le hall" % id)
		for i: Interactif in jeu.interactions.liste:
			if i.nom == "monde:porte:" + id:
				i.action.call()
		await _images(2)
		if Interface.panneau_actif() == null:
			erreurs.append("%s : la porte n'ouvre rien" % id)
		Interface.fermer_tout()
		await _images(1)
	# le soir, le guichet se vide
	Partie.minute = 22.0 * 60.0
	jeu.pieton.placer(Vector3(0, 0, 0), 0.0)
	pl.suivre()
	var vide := not pl.gens.keys().any(func(c: String) -> bool: return c.begins_with("guichet|"))
	pl.set_process(true)
	return [erreurs.is_empty() and vide, "4 halls ; vides le soir : %s ; erreurs : %s" % [vide, ", ".join(erreurs) if erreurs else "aucune"]]

## Une façade de la ville se trouve-t-elle sur ce rayon, à moins de `long` m ?
func _touche_ville(de: Vector3, sens: Vector3, long: float) -> bool:
	for mi: MeshInstance3D in jeu.ville.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override != jeu.ville.batiments.materiau_facade and (mi.mesh == null or mi.mesh.get_surface_count() == 0 or mi.mesh.surface_get_material(0) != jeu.ville.batiments.materiau_facade):
			continue
		var t := mi.mesh.generate_triangle_mesh()
		var r := t.intersect_ray(mi.global_transform.affine_inverse() * de, sens)
		if not r.is_empty() and (mi.global_transform * (r.position as Vector3)).distance_to(de) < long:
			return true
	return false


## Ventoux, Aurèle, Brivio, Éclat : les voitures arrivent dans l'autre sens, et une place se trouvait devant la porte d'un pont ; deux autres à 3,2 m.
func _test_places_des_garages() -> Array:
	var mal: Array[String] = []
	var n := 0
	var ajoutes: Array[Garage] = []
	for q: Dictionary in Monde.zones_du_type("garage"):
		if not is_instance_valid(Garage.par_zone.get(q.id)):          # régions pas encore bâties
			var g := Garage.new()
			g.zone_id = q.id
			jeu.add_child(g)
			ajoutes.append(g)
	await _images(3)
	for id: String in Garage.par_zone:
		var g: Garage = Garage.par_zone[id]
		var long := Vector3(1, 0, 0) if absf(cos(g.cap_client_gare)) < 0.5 else Vector3(0, 0, 1)
		var places: Array = g.places_clients
		var devant := Vector3(g.zone.entree.x, 0, g.zone.entree.y)
		var route := g.chemin_arrivee()
		route.push_front(g.depart_client)
		route.append_array(g.chemin_depart(places[0]))
		for x: Vector3 in places + route:                    # une cour à 300 m, dans une rue de la ville : les garages des régions
			if x.distance_to(devant) > 75.0:
				mal.append("%s : un point à %.0f m de la porte" % [id, x.distance_to(devant)])
				break
		if g.zone.region != "":                                # il arrive et repart par la vraie route
			for x: Vector3 in [g.depart_client, route[-1]]:
				if not Regions.instance.reseau.plus_proche(x.x, x.z, 0.0).has("troncon"):
					mal.append("%s : arrive ou repart hors de la route" % id)
		for k in places.size():
			var p: Vector3 = places[k]
			n += 1
			for u: float in g.portes_u:
				var e := absf((g.W(u, 0) - p).dot(long))
				var recul := absf((g.W(u, 0) - p).dot(Vector3(g.zone.n.x, 0, g.zone.n.y)))
				if e < 2.4 + 1.7 and recul < 11.0:                                  # demi-longueur d'une voiture, demi-porte
					mal.append("%s : place %d à %.1f m de l'axe d'une porte" % [id, k, e])
			for v in jeu.voitures:
				if v.name.begins_with("Garee") and v.global_position.distance_to(p) < 5.5:
					mal.append("%s : place %d prise par une voiture de décor" % [id, k])
			for m in k:
				if (places[m] as Vector3).distance_to(p) < 5.5:
					mal.append("%s : places %d et %d à %.1f m" % [id, m, k, (places[m] as Vector3).distance_to(p)])
			var f := PhysicsShapeQueryParameters3D.new()
			var boite := BoxShape3D.new()
			boite.size = Vector3(1.9, 1.0, 4.8)
			f.shape = boite
			f.transform = Transform3D(Basis(Vector3.UP, g.cap_client_gare), p + Vector3(0, 1.0, 0))
			f.collision_mask = Outils3D.COUCHE_MURS
			for x: Dictionary in jeu.get_world_3d().direct_space_state.intersect_shape(f, 2):
				mal.append("%s : place %d sur un obstacle (%s)" % [id, k, x.collider.name])
		if places.size() < 2:
			mal.append("%s : une seule place" % id)
	for g in ajoutes:
		Garage.par_zone.erase(g.zone_id)
		g.free()
	return [mal.is_empty() and n >= 20, "%d places, %d garages%s" % [n, Monde.zones_du_type("garage").size(), "" if mal.is_empty() else " ; " + " | ".join(mal)]]


func _test_fusion_hors_scene() -> Array:
	var boites: Array[AABB] = []
	for dedans: bool in [true, false]:
		var racine := Node3D.new()
		racine.position = Vector3(50, 3, -20)
		if dedans:
			add_child(racine)
		var pivot := Node3D.new()
		pivot.position = Vector3(4, 1, 0)
		pivot.rotation.y = PI * 0.5
		racine.add_child(pivot)
		Outils3D.boite(pivot, Vector3(1, 1, 3), Vector3(0, 0, 2), Outils3D.materiau(Color.RED))
		Outils3D.fusionner(racine)
		boites.append((racine.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.get_aabb())
		racine.free()
	return [boites[0].is_equal_approx(boites[1]) and absf(boites[1].get_center().x - 6.0) < 0.01, str(boites)]


func _test_nuit() -> Array:
	var m: Mobilier = jeu.ville.mobilier
	var noirs: Array[String] = []
	var loin := 0.0
	# tous les quatre mètres, au milieu des trottoirs, et aux quatre coins des carrefours
	for r: float in Monde.RX:
		for sd: float in [-8.7, 8.7]:
			for i in 130:
				for p: Vector2 in [Vector2(r + sd, -258.0 + i * 4.0), Vector2(-258.0 + i * 4.0, r + sd)]:
					var d := INF
					for l in m.lampadaires:
						d = minf(d, p.distance_to(Vector2(l.x, l.z)))
					loin = maxf(loin, d)
					if d > 27.0:
						noirs.append("%.0f, %.0f" % [p.x, p.y])
	var allees := m.get_node("GlobesAllees") as MultiMeshInstance3D
	var genes := 0
	for i in allees.multimesh.instance_count:
		var q := allees.multimesh.get_instance_transform(i).origin
		if CoeursIlot.emprises().any(func(e: Rect2) -> bool: return e.has_point(Vector2(q.x, q.z))) or jeu.ville.emprises.any(func(e: Rect2) -> bool: return e.has_point(Vector2(q.x, q.z))):
			genes += 1
	# halls : en veilleuse la nuit, rallumés le matin
	var minute := Partie.minute
	var vus: Array[float] = []
	for h: float in [15.0, 21.0, 3.0, 9.0]:
		Partie.minute = h * 60.0
		await _images(2)
		for g: MeshInstance3D in get_tree().get_nodes_in_group(HallVitre.HALLS).slice(0, 1):
			vus.append(float(g.get_instance_shader_parameter(&"eclairage")))
	Partie.minute = minute
	var halls: bool = vus.size() == 4 and vus[0] == 1.0 and vus[1] < 0.5 and vus[2] < 0.5 and vus[3] == 1.0
	return [noirs.is_empty() and allees.multimesh.instance_count >= 12 and genes == 0 and halls, "trottoir à %.0f m au plus d'un lampadaire%s ; %d lampes d'allée, %d gênantes ; éclairage des halls à 15, 21, 3 et 9 h : %s" % [loin,
		"" if noirs.is_empty() else " ; trop noir : " + ", ".join(noirs.slice(0, 6)), allees.multimesh.instance_count, genes, vus]]


func _test_allees() -> Array:
	var forme := CylinderShape3D.new()
	forme.radius = 0.4
	forme.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forme
	q.collision_mask = Outils3D.COUCHE_MURS
	var espace: PhysicsDirectSpaceState3D = jeu.get_world_3d().direct_space_state
	var caisse := BoxShape3D.new()
	caisse.size = Vector3(2.9, 1.6, 0.6)
	var large := PhysicsShapeQueryParameters3D.new()
	large.shape = caisse
	large.collision_mask = Outils3D.COUCHE_MURS
	var etroit: Array[String] = []
	var points := 0
	var fautes: Array[String] = []
	for o: Dictionary in CoeursIlot.ILOTS:
		for a: Array in o.get("allees", []) + o.get("sentiers", []):
			for i in a.size() - 1:
				var de: Vector2 = a[i]
				var vers: Vector2 = a[i + 1]
				var l := de.distance_to(vers)
				for k in ceili(l / 0.5):
					var p := de.lerp(vers, k * 0.5 / l)
					# on peut s'écarter d'un demi-mètre de l'axe : un passage libre suffit
					var passe := false
					for e: float in [0.0, -0.45, 0.45]:
						var d := p + (vers - de).orthogonal().normalized() * e
						q.transform = Transform3D(Basis(), Vector3(d.x, 1.1, d.y))
						passe = passe or espace.intersect_shape(q, 1).is_empty()
					points += 1
					# et une voiture roule sur les grandes allées : on fuit aussi par là
					if a in o.get("allees", []) and l > 12.0 and k > 4 and k * 0.5 < l - 2.0:
						large.transform = Transform3D(Basis(Vector3.UP, atan2(vers.x - de.x, vers.y - de.y)), Vector3(p.x, 1.3, p.y))
						if not espace.intersect_shape(large, 1).is_empty():
							etroit.append("%s en %.0f, %.0f" % [o.nom, p.x, p.y])
					if not passe:
						fautes.append("%s en %.0f, %.0f" % [o.nom, p.x, p.y])
		for c: Array in o.get("pieces", []):
			for b: Rect2 in jeu.ville.emprises:
				if c[0] in ["pergola", "pingpong", "agres", "annonces", "table"] and b.intersects(CoeursIlot._rect(c[1])):
					fautes.append("%s : %s dans un bâtiment" % [o.nom, c[0]])
		for c: Array in o.get("arbres", []) + o.get("mail", []):
			if jeu.ville.emprises.any(func(b: Rect2) -> bool: return b.grow(0.5).has_point(Vector2(c[0], c[1]))):
				fautes.append("%s : arbre dans un mur en %s, %s" % [o.nom, c[0], c[1]])
	return [fautes.is_empty() and etroit.is_empty() and points > 1500, "%d points sondés ; trop étroit pour une voiture : %s ; %s" % [points, "nulle part" if etroit.is_empty() else " | ".join(etroit.slice(0, 8)), "tout est libre" if fautes.is_empty() else " | ".join(fautes.slice(0, 10))]]


## Éclairement du sol au pied de chaque lampe (vraie lumière, puis rond au loin), image par image, le long de la Rue Principale et de
## l'allée de l'école : la part perdue ou gagnée en une image.
func _test_lumieres_qui_sautent() -> Array:
	var m: Mobilier = jeu.ville.mobilier
	var nuit := m._nuit
	var nb := m._nb_lumieres
	m.regler_nuit(1.0)
	var bilan: Array[String] = []
	var bon := true
	var halo := DecorRegion._mat_halo()
	for q: int in [0, 2, 3]:
		m._nb_lumieres = Mobilier.LUMIERES_PAR_QUALITE[q]
		for cas: Array in [[13.9, Vector3(-260, 1.5, 3.2), Vector3(1, 0, 0), 520.0], [36.1, Vector3(-260, 1.5, 3.2), Vector3(1, 0, 0), 520.0], [13.9, Vector3(-93, 1.5, 12), Vector3(0, 0, 1), 70.0]]:
			var s := 0.0
			var avant := {}
			var pire := 0.0
			var ou := 0.0
			m._minuterie = 0.0
			for k in 40:
				m.suivre_camera(cas[1], 1.0 / 60.0)
			while s < float(cas[3]):
				var cam: Vector3 = cas[1] + cas[2] * s
				m.suivre_camera(cam, 1.0 / 60.0)
				var ici := {}
				for l in m._lumieres:
					if l.visible:
						ici[l.position] = l.light_energy / 6.0
				var debut: float = halo.get_shader_parameter("debut")
				var fondu: float = halo.get_shader_parameter("fondu")
				for p in m.lampadaires:
					var d := Vector2(p.x - cam.x, p.z - cam.z).length()
					if d < 300.0:
						ici[p] = float(ici.get(p, 0.0)) + 0.5 * smoothstep(debut, debut + fondu, d)
				for p: Vector3 in ici:
					if not avant.is_empty() and p.distance_to(cam) < 250.0 and absf(float(ici[p]) - float(avant.get(p, 0.0))) > pire:
						pire = absf(float(ici[p]) - float(avant.get(p, 0.0)))
						ou = s
				avant = ici
				s += float(cas[0]) / 60.0
			# à 130 km/h on franchit 0,6 m par image : un fondu de trente mètres en prend une cinquantaine
			bon = bon and pire < 0.1
			bilan.append("qualité %d à %.0f km/h : %.0f %% au plus (à %.0f m)" % [q, float(cas[0]) * 3.6, pire * 100.0, ou])
	m._nb_lumieres = nb
	m.regler_nuit(nuit)
	return [bon, " ; ".join(bilan)]
