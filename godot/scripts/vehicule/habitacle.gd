class_name Habitacle
extends Node3D
## Habitacle d'une voiture (vue intérieure), construit en code d'après le gabarit de la caisse et la fiche du modèle :
##  · planche de bord galbée (surface lissée), casquette au-dessus du combiné, aérateurs, écran central ;
##  · combiné d'instruments : compteur et compte-tours gradués (vitesse maxi et zone rouge de la fiche), aiguilles ;
##  · volant à trois branches gainé de cuir, colonne, pédalier (deux pédales en boîte automatique) ;
##  · console centrale et sélecteur selon la boîte (levier manuel, sélecteur automatique, molette électrique) ;
##  · sièges à joues (assise et dossier galbés), appuis-tête, banquette, garnitures de portes, pavillon ;
##  · montants de pare-brise fins, à plat dans le plan de la vitre (la vue reste dégagée).
## Repère : celui de la partie suspendue de la carrosserie (+X = gauche, côté conducteur ; +Z = avant ; y depuis le sol).
## Utilisation (lot Voitures, Carrosserie.construire_modele) :
##   var h := Habitacle.new(); suspendu.add_child(h); h.construire(gabarit, fiche)
##   puis h.volant, h.aiguille_vitesse, h.aiguille_regime, h.oeil_conducteur, h.regler_compteurs(kmh, rpm).

## Gabarit par défaut : la compacte générique (Carrosserie.construire).
const GABARIT := {
	"W": 1.799,                 ## largeur hors tout (m)
	"ceinture": 1.0,            ## haut des portières, au pied du pare-brise
	"toit": 1.45,
	"demi_toit": 0.63,          ## demi-largeur intérieure du pavillon
	"z_pare_brise_bas": 0.99,
	"z_pare_brise_haut": 0.32,
	"z_lunette": -1.55,         ## haut de la lunette arrière
	"siege_x": 0.37,            ## axe du siège conducteur
}

var volant: Node3D
var aiguille_vitesse: Node3D
var aiguille_regime: Node3D
const PICTO_PHARES := preload("res://scripts/vehicule/temoin_phares.tres")
var oeil_conducteur := Vector3(0.37, 1.17, -0.36)
var vitesse_cadran := 240.0     ## km/h en bout de cadran
var regime_cadran := 7000.0     ## tr/min en bout de cadran
var niveau := GarnituresHabitacle.COURANTE      ## ancienne, courante ou haut de gamme
var _ecran: ShaderMaterial                      ## carte de l'écran central
var _heure: Label3D
var _cap: Label3D
var _affiche := Vector2i(-1, -1)                ## minute et huitième de tour écrits

signal bati                     ## construit en entier
signal _suite
## Construction répartie : une étape par image, au lieu de 30 à 60 ms d'un bloc à la première approche d'un modèle. `terminer()` la finit.
var progressif := false

var _g := {}
var _plastique: StandardMaterial3D
var _plastique_doux: StandardMaterial3D
var _tissu: StandardMaterial3D
var _tissu_joues: StandardMaterial3D
var _cuir: StandardMaterial3D
var _alu: StandardMaterial3D
var _ciel: StandardMaterial3D
var _moquette: StandardMaterial3D
var _moquette_ailes: StandardMaterial3D      ## la même, visible des deux côtés
var _accent: StandardMaterial3D
var _insert: StandardMaterial3D
var _lumiere: OmniLight3D

static var _chine: NoiseTexture2D

static var _grain: NoiseTexture2D


## Habitacles déjà construits, par gabarit et fiche : les suivants du même modèle en sont des copies (maillages et
## matériaux partagés), ≈ 1 ms au lieu de ≈ 30 ms.
## (gardés en PackedScene, donc des ressources : aucun nœud ne survit à la partie)
static var _prototypes := {}


static func _cle(gabarit: Dictionary, fiche: Dictionary) -> String:
	var morceaux: Array[String] = [str(fiche.get("id", "")), str(fiche.get("kind", "")), str(fiche.get("gb", "")),
		str(fiche.get("ev", false)), str(fiche.get("eng", {}).get("ch", 0)), str(fiche.get("eng", {}).get("rpm", 0))]
	var cles := gabarit.keys()
	cles.sort()
	for k in cles:
		if k == "dans_la_tole" or k == "doublure":
			continue                      # même forme que le modèle, déjà dans la clé
		var v: Variant = gabarit[k]
		if k == "paroi":
			var x: Array = v
			for i: int in [0, 16, 32, 48]:
				morceaux.append(str(x[i]))
		elif v is Callable:
			# profil du toit : échantillonné (deux modèles au même profil partagent leur habitacle)
			var f := v as Callable
			morceaux.append("%s=%.3f,%.3f,%.3f" % [k, float(f.call(0.5)), float(f.call(-0.5)), float(f.call(-1.2))])
		else:
			morceaux.append("%s=%s" % [k, str(v)])
	return "|".join(morceaux)


func construire(gabarit: Dictionary = {}, fiche: Dictionary = {}) -> void:
	_g = GABARIT.duplicate()
	_g.merge(gabarit, true)
	name = "Habitacle"
	niveau = GarnituresHabitacle.niveau(fiche)
	_graduations(fiche)
	var sx: float = _g.siege_x
	# les yeux suivent le haut du pare-brise, sans s'approcher trop du volant : un pavillon qui avance loin boucherait sinon la vue de la route
	oeil_conducteur = Vector3(sx, float(_g.toit) - 0.315, clampf(float(_g.z_pare_brise_haut) - 0.2, -0.29, clampf(float(_g.z_pare_brise_bas) - 0.93, -0.07, 0.03)))
	_placer_le_miroir()
	var cle := _cle(gabarit, fiche)
	if _prototypes.has(cle):
		_copier(_prototypes[cle])
		_fini()
		return
	await _construire_tout(fiche)
	await _souffler()
	var racine := Node3D.new()
	for enfant in get_children():
		racine.add_child(enfant.duplicate())
	_donner_proprietaire(racine, racine)
	var proto := PackedScene.new()
	if proto.pack(racine) == OK:
		_prototypes[cle] = proto
	racine.free()
	_fini()


func _process(_delta: float) -> void:
	if progressif:
		_suite.emit()
	else:
		set_process(false)


## Entre deux étapes : attend l'image suivante si la construction est répartie.
func _souffler() -> void:
	if progressif:
		await _suite


## Finit tout de suite ce qui reste (le joueur monte à bord).
func terminer() -> void:
	if progressif:
		progressif = false
		_suite.emit()


func _fini() -> void:
	progressif = false
	bati.emit()


const CHAMP := 1.162                 ## demi-largeur de la vue intérieure à 1 m : 72° de haut, écran 16:10 (le plus étroit)
const MIROIR := Vector2(0.25, 0.068)
var miroir: Vector3                  ## centre du rétroviseur intérieur


## Rétroviseur collé au pare-brise, au-dessus de l'horizon du conducteur ; les yeux restent assez en arrière pour le voir en entier.
func _placer_le_miroir() -> void:
	var o := oeil_conducteur
	var y := o.y + 0.115
	var z := float(_g.z_pare_brise_haut) + 0.05
	while z < float(_g.z_pare_brise_bas) - 0.1 and _toit_en(z + 0.01) > y + 0.055:
		z += 0.01
	z -= 0.04
	var bord := o.x + MIROIR.x * 0.5 + 0.02
	oeil_conducteur.z = maxf(minf(o.z, z - (bord - 0.05) / CHAMP - 0.02), -0.29)
	miroir = Vector3(maxf(0.0, bord - CHAMP * (z - oeil_conducteur.z - 0.02)), y, z)      # au besoin, décalé de 5 cm vers le conducteur


static func _donner_proprietaire(n: Node, racine: Node) -> void:
	for enfant in n.get_children():
		enfant.owner = racine
		_donner_proprietaire(enfant, racine)


## Reprend les nœuds d'un habitacle déjà construit (maillages partagés) et retrouve les pièces animées.
func _copier(proto: PackedScene) -> void:
	var racine := proto.instantiate()
	for enfant in racine.get_children():
		_sans_proprietaire(enfant)
		racine.remove_child(enfant)
		add_child(enfant)
	racine.free()
	volant = find_child("Volant", false, false) as Node3D
	aiguille_vitesse = find_child("AiguilleVitesse", false, false) as Node3D
	aiguille_regime = find_child("AiguilleRegime", false, false) as Node3D
	_lumiere = find_child("LumiereHabitacle", false, false) as OmniLight3D
	_retrouver_ecran()
	regler_compteurs(0.0, 0.0)


static func _sans_proprietaire(n: Node) -> void:
	n.owner = null
	for enfant in n.get_children():
		_sans_proprietaire(enfant)


func _construire_tout(fiche: Dictionary) -> void:
	var sx: float = _g.siege_x
	_materiaux(str(fiche.get("kind", "berline")), str(fiche.get("id", "")))
	await _planche()
	await _souffler()
	await _combine()
	await _souffler()
	_volant(fiche.get("kind", "") == "sport")
	await _souffler()
	_console(str(fiche.get("gb", "man")), bool(fiche.get("ev", false)) or fiche.get("gb", "") == "ev")
	_pedalier(fiche.get("gb", "man") == "man")
	var n0 := get_child_count()
	for x: float in [sx, -sx]:
		await GarnituresHabitacle.siege(self, Vector3(x, 0.0, 0.0), niveau, fiche.get("kind", "") == "sport")
		await _souffler()
	# l'appui-tête (1,30 m au dessin) derrière les yeux du conducteur, donc le dossier plus bas : il ne lui bouche ni les côtés ni l'arrière
	_a_la_taille("SiegesAvant", n0, 0.94, (oeil_conducteur.y + 0.02 - PLANCHER) / (1.3 - PLANCHER))
	n0 = get_child_count()
	_banquette()
	_a_la_taille("Banquette", n0, 0.7)
	await _souffler()
	await _portes_et_pavillon(int(fiche.get("doors", 5)))
	await _souffler()
	# plafonnier : lumière douce (sans ombre) pour lire le relief en vue intérieure ; allumée par la caméra
	_lumiere = OmniLight3D.new()
	_lumiere.name = "LumiereHabitacle"
	_lumiere.position = Vector3(0, float(_g.toit) - 0.12, -0.25)
	_lumiere.omni_range = 1.9
	_lumiere.omni_attenuation = 1.4
	_lumiere.light_energy = 0.55
	_lumiere.light_color = Color(1.0, 0.95, 0.88)
	_lumiere.light_specular = 0.25
	_lumiere.shadow_enabled = false
	_lumiere.visible = false
	add_child(_lumiere)
	await _retenir_dans_la_caisse()
	await _souffler()
	# un maillage par matériau (≈ 60 pièces → une quinzaine) ; le volant et les aiguilles bougent : à part
	await _fondre([volant, aiguille_vitesse, aiguille_regime, get_node_or_null("Ecran"), find_child("Glace", true, false)])
	Carrosserie.sur_la_couche(self)
	_regler_ombres(false)


## Outils3D.fusionner, en rendant la main toutes les 3 ms tant que la construction est répartie.
func _fondre(garder: Array) -> void:
	var groupes := {}
	var a_supprimer: Array[Node] = []
	var inverse := Outils3D._dans_la_scene(self).affine_inverse()
	Outils3D._preparer_ids()
	var debut := Time.get_ticks_usec()
	for n in find_children("*", "MeshInstance3D", true, false):
		Outils3D._fusion_ajouter(n, inverse, garder, groupes, a_supprimer)
		if progressif and Time.get_ticks_usec() - debut > 3000:
			await _souffler()
			debut = Time.get_ticks_usec()
			inverse = Outils3D._dans_la_scene(self).affine_inverse()      # la voiture a pu rouler entre-temps
	await _souffler()
	for cle: String in groupes:
		Outils3D._fusion_poser(self, groupes[cle])
	await _souffler()
	Outils3D._fusion_nettoyer(a_supprimer)


const PLANCHER := 0.3
const FINITIONS := 9.0         ## m : portée des finitions de l'habitacle


## Les sièges ont la taille d'une berline ; dans une voiture basse ou étroite, ils sont réduits pour tenir sous le toit et
## entre les vitres (au plus jusqu'à `mini` en largeur). Concerne les enfants ajoutés depuis l'indice `depuis`.
func _a_la_taille(nom: String, depuis: int, mini: float, haut := 1.0) -> void:
	var enfants := get_children().slice(depuis)
	if enfants.is_empty() or not _g.has("paroi"):
		return
	var boite := AABB()
	for n: Node in enfants:
		var g := n as GeometryInstance3D
		if g:
			var b := g.transform * g.get_aabb()
			boite = b if boite.size == Vector3.ZERO else boite.merge(b)
	var ky := minf(1.0, haut)
	var kx := 1.0
	for p: PackedFloat32Array in _g.paroi:
		# le haut des dossiers et des appuis-tête est dans la moitié arrière du siège
		if p[0] < boite.position.z - 0.05 or p[0] > boite.position.z + boite.size.z * 0.55:
			continue
		ky = minf(ky, (p[5] - 0.05 - PLANCHER) / maxf(0.1, boite.end.y - PLANCHER))
		kx = minf(kx, (p[4] - 0.03) / maxf(0.1, maxf(boite.end.x, -boite.position.x)))
	if ky >= 1.0 and kx >= 1.0:
		return
	ky = clampf(ky, 0.5, 1.0)
	var groupe := Node3D.new()
	groupe.name = nom
	groupe.scale = Vector3(clampf(kx, mini, 1.0), ky, 1.0)
	groupe.position.y = PLANCHER * (1.0 - ky)
	add_child(groupe)
	for n: Node in enfants:
		remove_child(n)
		groupe.add_child(n)


## Dernière sécurité : un sommet qui dépasserait encore la vitre, la tôle ou le toit est ramené juste en deçà.
func _retenir_dans_la_caisse() -> void:
	if not _g.has("paroi"):
		return
	var paroi: Array = _g.paroi
	var z0: float = paroi[0][0]
	var pas: float = (float(paroi[-1][0]) - z0) / (paroi.size() - 1)
	var inverse := global_transform.affine_inverse()
	var debut := Time.get_ticks_usec()
	for n in find_children("*", "MeshInstance3D", true, false):
		if progressif and Time.get_ticks_usec() - debut > 3000:
			await _souffler()
			debut = Time.get_ticks_usec()
			inverse = global_transform.affine_inverse()      # la voiture a pu rouler entre-temps
		var mi := n as MeshInstance3D
		if mi.mesh == null or volant.is_ancestor_of(mi):
			continue
		var t := inverse * mi.global_transform
		var b := t * mi.get_aabb()
		if b.end.y < float(_g.ceinture) - 0.12:
			continue
		var ti := t.affine_inverse()
		var am := ArrayMesh.new()
		var change := false
		for k in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(k)
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in pts.size():
				var p := t * pts[i]
				var c := clampi(roundi((p.z - z0) / pas), 0, paroi.size() - 1)
				if p.z < z0 or absf(p.z - z0 - c * pas) > pas:
					continue
				var w: PackedFloat32Array = paroi[c]
				if p.y < w[1]:
					continue
				var voisin: PackedFloat32Array = paroi[clampi(c + (1 if p.z > z0 + c * pas else -1), 0, paroi.size() - 1)]
				var y := minf(p.y, minf(_plafond(w, p.x), _plafond(voisin, p.x)))
				var lim := INF
				for q: PackedFloat32Array in [w, voisin]:
					lim = minf(lim, lerpf(q[3], q[4], clampf((y - q[1]) / maxf(0.001, q[2] - q[1]), 0.0, 1.0)) - 0.004)
				if y < p.y or absf(p.x) > lim:
					pts[i] = ti * Vector3(clampf(p.x, -lim, lim), y, p.z)
					change = true
			a[Mesh.ARRAY_VERTEX] = pts
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if change:
			mi.mesh = am


## Dessous du toit à la distance x de l'axe : bombé en travers, puis arrondi d'arête (FormeCaisse.dessus_y).
static func _plafond(w: PackedFloat32Array, x: float) -> float:
	var ax := minf(absf(x), w[4])
	var y := w[5] - w[6] * pow(ax / maxf(0.1, w[4]), 2)
	var arete := ax - (w[4] - w[7])
	if arete > 0.0 and w[7] > 0.0:
		y -= w[7] * (1.0 - sqrt(maxf(0.0, 1.0 - pow(arete / w[7], 2))))
	return y


## Pose la doublure tirée de la tôle (DoublureVoiture), calculée en tâche de fond : elle arrive quelques images après l'habitacle.
func poser_doublure(mesh: ArrayMesh, decalage: Vector3, distance: float) -> void:
	var mi := Carrosserie.maille()
	mi.name = "Doublure"
	mi.mesh = mesh
	mi.position = decalage
	mi.visibility_range_end = minf(distance, FINITIONS)      # derrière les vitres teintées, invisible de plus loin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _lumiere and _lumiere.visible else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Lumière d'habitacle (vue intérieure seulement) ; les pièces ne projettent leurs ombres que dans cette vue : de
## l'extérieur, la caisse projette déjà celle de la voiture, et chaque pièce coûterait un appel par cascade d'ombre.
func regler_eclairage(allume: bool) -> void:
	if _lumiere:
		_lumiere.visible = allume
	var miroir_dessine := get_node_or_null("MiroirDessine") as MiroirDessine
	if allume and miroir_dessine == null:
		var glace := find_child("Glace", true, false) as MeshInstance3D
		if glace:
			add_child(MiroirDessine.new(glace))
	elif not allume and miroir_dessine:
		remove_child(miroir_dessine)
		miroir_dessine.queue_free()
	_regler_ombres(allume)


func _regler_ombres(actives: bool) -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if actives else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Au-delà de `distance`, l'habitacle ne se dessine plus (la carrosserie passe à son maillage lointain, vitres opaques).
## Les petites pièces disparaissent quand elles ne font plus que quelques pixels : chiffres des cadrans (2 cm) à 3 m,
## aiguilles, pédales, boutons (moins de 30 cm) à 4,5 m.
func regler_portee(distance: float) -> void:
	for n in find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		var taille := g.get_aabb().size.length()
		g.visibility_range_end = 3.0 if g is Label3D else (4.5 if taille < 0.3 else distance)
		# baguettes, contre-portes, tapis et ciel de toit : invisibles du dehors, derrière les vitres teintées
		if g is MeshInstance3D and (g as MeshInstance3D).material_override in [_alu, _accent, _insert, _moquette, _ciel]:
			g.visibility_range_end = minf(g.visibility_range_end, FINITIONS)


## Aiguilles : vitesse sur 0..vitesse_cadran, régime sur 0..regime_cadran, 240° de course dans le sens horaire (vu du conducteur).
## Témoin bleu des pleins phares, entre les deux cadrans ; créé à la première fois.
func temoin_pleins_phares(oui: bool) -> void:
	var t := get_node_or_null("TemoinPleinsPhares") as MeshInstance3D
	if t == null:
		if not oui or aiguille_vitesse == null or aiguille_regime == null:
			return
		t = Carrosserie.maille()
		t.name = "TemoinPleinsPhares"
		var q := QuadMesh.new()
		q.size = Vector2(0.02, 0.013)
		t.mesh = q
		t.material_override = PICTO_PHARES
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.position = (aiguille_vitesse.position + aiguille_regime.position) * 0.5 + Vector3(0, 0.045, -0.004)
		t.rotation.y = PI
		add_child(t)
	t.visible = oui


func regler_compteurs(kmh: float, rpm: float) -> void:
	if aiguille_vitesse:
		aiguille_vitesse.rotation.z = deg_to_rad(-120.0 + 240.0 * clampf(kmh / vitesse_cadran, 0.0, 1.0))
		aiguille_regime.rotation.z = deg_to_rad(-120.0 + 240.0 * clampf(rpm / regime_cadran, 0.0, 1.0))
	_afficher()


func _retrouver_ecran() -> void:
	_heure = find_child("Heure", false, false) as Label3D
	_cap = find_child("Cap", false, false) as Label3D
	var e := find_child("Ecran", false, false) as MeshInstance3D
	_ecran = e.material_override as ShaderMaterial if e else null


const CAPS := ["sud", "sud-est", "est", "nord-est", "nord", "nord-ouest", "ouest", "sud-ouest"]


## Heure de la partie, cap, et rues autour de la voiture ; les textes ne sont refaits que s'ils changent.
func _afficher() -> void:
	if _heure == null or not is_inside_tree():
		return
	var devant := global_basis.z
	var lacet := atan2(devant.x, devant.z)
	var a := Vector2i(int(Partie.minute) % 1440, posmod(roundi(lacet / (PI * 0.25)), 8))
	if a != _affiche:
		_affiche = a
		_heure.text = "%02d:%02d" % [a.x / 60, a.x % 60]
		if _cap:
			_cap.text = CAPS[a.y]
	if _ecran and _lumiere and _lumiere.visible:
		var p := global_position
		_ecran.set_shader_parameter("ou", Vector2(p.x, p.z))
		_ecran.set_shader_parameter("cap", lacet)
		_ecran.set_shader_parameter("ville", 1.0 if maxf(absf(p.x), absf(p.z)) < 290.0 else 0.0)


# ═══════════ Matériaux ═══════════

func _materiaux(kind: String, id := "") -> void:
	if _grain == null:
		var bruit := FastNoiseLite.new()
		bruit.frequency = 0.9
		_grain = NoiseTexture2D.new()
		_grain.width = 128
		_grain.height = 128
		_grain.seamless = true
		_grain.as_normal_map = true
		_grain.bump_strength = 3.0
		_grain.noise = bruit
	if _chine == null:
		var b2 := FastNoiseLite.new()
		b2.frequency = 0.35
		b2.fractal_octaves = 2
		_chine = NoiseTexture2D.new()
		_chine.width = 128
		_chine.height = 128
		_chine.seamless = true
		_chine.noise = b2
	# palette : planche anthracite, inserts plus clairs, tissu gris chiné, ciel de toit clair
	var teinte_tissu := Color(0.36, 0.365, 0.38)
	var teinte_joues := Color(0.2, 0.2, 0.21)
	var accent := Color(0.62, 0.64, 0.67)
	var insert := Color(0.3, 0.3, 0.31)
	match kind:
		"sport":
			teinte_tissu = Color(0.15, 0.15, 0.155)      # alcantara
			teinte_joues = Color(0.08, 0.08, 0.085)
			accent = Color(0.78, 0.1, 0.07)              # surpiqûres rouges
			insert = Color(0.2, 0.2, 0.21)
		"citadine":
			teinte_tissu = Color(0.42, 0.43, 0.46)
			insert = Color(0.38, 0.39, 0.41)
		"utilitaire":
			teinte_tissu = Color(0.28, 0.29, 0.3)
			insert = Color(0.22, 0.22, 0.23)
	# selle : velours foncé d'une ancienne ; cuir d'une voiture haut de gamme, noir, cognac ou ivoire selon le modèle
	var cuir := -1
	match niveau:
		GarnituresHabitacle.ANCIENNE:
			teinte_tissu = [Color(0.25, 0.27, 0.33), Color(0.3, 0.27, 0.25), Color(0.27, 0.29, 0.28)][absi(id.hash()) % 3]
			teinte_joues = teinte_tissu * 0.62
			insert = Color(0.24, 0.24, 0.25)
			accent = Color(0.42, 0.43, 0.45)
		GarnituresHabitacle.HAUTE:
			cuir = absi(id.hash()) % 3 if kind != "sport" else 0
			teinte_tissu = [Color(0.085, 0.085, 0.09), Color(0.33, 0.18, 0.1), Color(0.52, 0.47, 0.4)][cuir]
			teinte_joues = [Color(0.06, 0.06, 0.064), Color(0.27, 0.145, 0.08), Color(0.45, 0.405, 0.345)][cuir]
			insert = Color(0.17, 0.11, 0.075) if kind != "sport" else Color(0.07, 0.07, 0.075)      # bois sombre, ou noir laqué
	_plastique = _mat(Color(0.1, 0.1, 0.105), 0.78, 0.0, 0.35)
	_plastique_doux = _mat(Color(0.17, 0.17, 0.175), 0.88, 0.0, 0.25)
	_insert = _mat(insert, 0.7, 0.0, 0.3)
	_tissu = _mat(teinte_tissu, 0.97, 0.0, 0.8)
	if cuir < 0:
		_tissu.albedo_texture = _chine        # gris chiné (triplanaire, comme le grain)
	else:
		_tissu.roughness = 0.55
		_insert.roughness = 0.35
	_tissu_joues = _mat(teinte_joues, 0.85 if cuir < 0 else 0.5, 0.0, 0.5 if cuir < 0 else 0.3)
	_cuir = _mat(Color(0.06, 0.06, 0.062), 0.5, 0.0, 0.25)
	_alu = _mat(Color(0.66, 0.68, 0.71), 0.28, 0.85, 0.0)
	_ciel = _mat(Color(0.74, 0.72, 0.68), 0.97, 0.0, 0.6)
	_moquette = _mat(Color(0.09, 0.09, 0.095), 1.0, 0.0, 1.0)
	_moquette_ailes = _moquette.duplicate()
	_moquette_ailes.cull_mode = BaseMaterial3D.CULL_DISABLED
	_accent = _mat(accent, 0.45, 0.0 if kind == "sport" else 0.8, 0.0)


## Matériau double face (on voit l'habitacle de l'intérieur) avec un grain en relief appliqué sans UV (triplanaire).
func _mat(c: Color, rugosite: float, metal: float, grain: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rugosite
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if grain > 0.0:
		m.normal_enabled = true
		m.normal_texture = _grain
		m.normal_scale = grain
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(40, 40, 40)
	return m


# ═══════════ Surfaces lissées ═══════════

## Surface entre des rangées de points (chaque rangée : même nombre de points) ; normales lissées.
func _loft(rangs: Array, mat: Material, nom: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in rangs.size() - 1:
		var a: PackedVector3Array = rangs[k]
		var b: PackedVector3Array = rangs[k + 1]
		for i in a.size() - 1:
			st.add_vertex(a[i])
			st.add_vertex(b[i])
			st.add_vertex(b[i + 1])
			st.add_vertex(a[i])
			st.add_vertex(b[i + 1])
			st.add_vertex(a[i + 1])
	st.index()
	st.generate_normals()
	var mi := Carrosserie.maille()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.name = nom
	add_child(mi)
	return mi


# ═══════════ Planche de bord ═══════════

## Profil de la planche (z, y) du pied du pare-brise jusque sous la planche, vers le conducteur ; `retrait` (0..1)
## fait reculer la face vers l'avant aux extrémités (elle suit les portières).
func _profil_planche(retrait: float) -> PackedVector2Array:
	var zb: float = _g.z_pare_brise_bas
	var cb: float = float(_g.ceinture) - 0.03
	var lev := zb - 0.36 + 0.14 * retrait        # lèvre face au conducteur
	var p := PackedVector2Array()
	p.append(Vector2(zb + 0.02, cb - 0.01))
	p.append(Vector2(lerpf(zb, lev, 0.35), cb - 0.015))
	p.append(Vector2(lerpf(zb, lev, 0.7), cb - 0.035))
	p.append(Vector2(lev + 0.03, cb - 0.07))
	p.append(Vector2(lev, cb - 0.12))
	p.append(Vector2(lev + 0.005, cb - 0.2))
	p.append(Vector2(lev + 0.04, cb - 0.3))
	p.append(Vector2(lev + 0.11, cb - 0.38))
	p.append(Vector2(lev + 0.24, cb - 0.43))
	p.append(Vector2(zb - 0.02, cb - 0.46))
	return p


func _planche() -> void:
	var demi := minf(float(_g.W) * 0.5 - 0.09, float(_g.get("demi_porte", _g.W)) - 0.045)
	var rangs := []
	var n := 28
	var cb_max := float(_g.ceinture) - 0.1
	for k in n + 1:
		var x := lerpf(-demi, demi, float(k) / n)
		var bord := absf(x) / demi
		var retrait := smoothstep(0.75, 1.0, bord)
		var rang := PackedVector3Array()
		for q: Vector2 in _profil_planche(retrait):
			# aux deux bouts, le bas de la planche passe au-dessus de l'aile
			rang.append(Vector3(x, q.y if absf(x) < float(_g.W) * 0.25 else maxf(q.y, minf(_dessus_arche_pres(q.x), cb_max)), q.x))
		rangs.append(rang)
	_loft(rangs, _plastique_doux, "Planche")
	var zb: float = _g.z_pare_brise_bas
	var cb: float = float(_g.ceinture) - 0.03
	var lev := zb - 0.36
	# baguette décorative sur toute la largeur (accent alu ou rouge)
	var rang_a := PackedVector3Array()
	var rang_b := PackedVector3Array()
	for k in n + 1:
		var x := lerpf(-demi + 0.02, demi - 0.02, float(k) / n)
		var r := smoothstep(0.75, 1.0, absf(x) / demi) * 0.14
		rang_a.append(Vector3(x, cb - 0.205 if absf(x) < float(_g.W) * 0.25 else maxf(cb - 0.205, minf(_dessus_arche(lev + r - 0.003), cb_max)), lev + r - 0.003))
		rang_b.append(Vector3(x, cb - 0.22 if absf(x) < float(_g.W) * 0.25 else maxf(cb - 0.22, minf(_dessus_arche(lev + r + 0.002), cb_max)), lev + r + 0.002))
	_loft([rang_a, rang_b], _accent, "Baguette")
	# bandeau clair sous la baguette (insert)
	var rang_c := PackedVector3Array()
	var rang_d := PackedVector3Array()
	for k in n + 1:
		var x := lerpf(-demi + 0.02, demi - 0.02, float(k) / n)
		var r := smoothstep(0.75, 1.0, absf(x) / demi) * 0.14
		rang_c.append(Vector3(x, cb - 0.225 if absf(x) < float(_g.W) * 0.25 else maxf(cb - 0.225, minf(_dessus_arche(lev + r - 0.002), cb_max)), lev + r - 0.002))
		rang_d.append(Vector3(x, cb - 0.29 if absf(x) < float(_g.W) * 0.25 else maxf(cb - 0.29, minf(_dessus_arche(lev + r + 0.028), cb_max)), lev + r + 0.028))
	_loft([rang_c, rang_d], _insert, "Insert")
	# aérateurs (grilles) : deux au centre, un à chaque extrémité
	for x: float in [0.13, -0.13, demi - 0.12, -demi + 0.12]:
		var r := smoothstep(0.75, 1.0, absf(x) / demi) * 0.14
		var ae := Outils3D.boite(self, Vector3(0.12, 0.055, 0.02), Vector3(x, cb - 0.15, lev + r - 0.004), _plastique)
		ae.name = "Aerateur"
		for i in 3:
			Outils3D.boite(self, Vector3(0.11, 0.005, 0.012), Vector3(x, cb - 0.165 + i * 0.015, lev + r - 0.012), _alu)
	await _souffler()
	_ecran_central(cb, lev)
	GarnituresHabitacle.bloc_central(self, cb - 0.222, 0.51, lev - 0.002, niveau)
	# tablier (côté moteur) et plancher
	# entre les passages de roue (ils prennent le reste de la largeur) et sous le capot, même très bas
	var haut := minf(0.8, cb - 0.06)
	Outils3D.boite(self, Vector3(float(_g.W) * 0.51, haut - 0.3, 0.04), Vector3(0, (haut + 0.3) * 0.5, zb + 0.15), _moquette)
	_habillage_des_ailes(zb + 0.15, haut)
	Outils3D.boite(self, Vector3(float(_g.W) * 0.51, 0.03, 2.7), Vector3(0, 0.3, -0.3), _moquette)
	var arches: Vector2 = _g.get("arches", Vector2(0.95, -0.95))   # fin de l'arche avant, début de l'arche arrière
	Outils3D.boite(self, Vector3(minf(float(_g.W) - 0.16, 2.0 * float(_g.get("demi_plancher", _g.W)) - 0.08), 0.03, arches.x - arches.y), Vector3(0, 0.301, (arches.x + arches.y) * 0.5), _moquette)


## Écran posé sur la planche : carte, heure et cap ; une ancienne n'a que l'heure, sur l'afficheur de l'autoradio.
func _ecran_central(cb: float, lev: float) -> void:
	if niveau == GarnituresHabitacle.ANCIENNE:
		_heure = _ecrire("Heure", Vector3(0, cb - 0.074, lev + 0.0115), 0.54, 30, Color(1.0, 0.62, 0.2))
		GarnituresHabitacle.autoradio(self, Vector3(0, cb - 0.085, lev + 0.022))
		return
	var t := Vector2(0.23, 0.11) if niveau == GarnituresHabitacle.COURANTE else Vector2(0.29, 0.115)
	var centre := Vector3(0, cb + 0.004, lev + 0.1)
	var pente := -0.18
	var b := Basis(Vector3.RIGHT, pente)
	var cadre := GarnituresHabitacle.coussin(self, self, Vector3(t.x + 0.014, t.y + 0.014, 0.02), centre, _plastique, 0.16, 20, 6)
	cadre.basis = b * Basis.from_scale(cadre.scale)
	Outils3D.boite(self, Vector3(0.07, 0.05, 0.04), centre + Vector3(0, -t.y * 0.5 - 0.012, 0.034), _plastique)
	var e := Carrosserie.maille()
	var q := QuadMesh.new()
	q.size = t
	e.mesh = q
	e.name = "Ecran"
	_ecran = ShaderMaterial.new()
	_ecran.shader = preload("res://scripts/vehicule/ecran_habitacle.gdshader")
	_ecran.set_shader_parameter("rapport", t.x / t.y)
	e.material_override = _ecran
	var vers := b * Vector3(0, 0, -0.0115)
	e.position = centre + vers
	e.basis = b * Basis(Vector3.UP, PI)
	add_child(e)
	var x := -t.x * 0.32                 # le bandeau de droite (vu du conducteur, +X est à gauche)
	_heure = _ecrire("Heure", centre + vers * 1.1 + b * Vector3(x, t.y * 0.16, 0), pente, 40 if niveau == GarnituresHabitacle.COURANTE else 46, Color(0.92, 0.95, 1.0))
	_cap = _ecrire("Cap", centre + vers * 1.1 + b * Vector3(x, -t.y * 0.12, 0), pente, 25, Color(0.55, 0.72, 0.9))


func _ecrire(nom: String, p: Vector3, pente: float, corps: int, c: Color) -> Label3D:
	var l := Label3D.new()
	l.name = nom
	l.font_size = corps
	l.pixel_size = 0.0005
	l.outline_size = 0
	l.modulate = c
	l.shaded = false
	l.position = p
	l.basis = Basis(Vector3.RIGHT, pente) * Basis(Vector3.UP, PI)
	add_child(l)
	return l


## Passages de roue vus de la cabine : dessus et joue moquettés, 2 cm au large de l'arche, et tablier au-dessus d'eux.
func _habillage_des_ailes(z_tablier: float, haut: float) -> void:
	var W: float = _g.W
	var x0 := W * 0.253
	var x1 := minf(W * 0.5 - 0.07, float(_g.get("demi_porte", W)) - 0.05)
	for r: Vector3 in _g.get("passages", []):
		var R := r.z + 0.02
		var avant := r.x > 0.0
		var z0 := r.x - R                                       # de l'arrière de l'arche…
		var z1 := minf(r.x + R, z_tablier) if avant else r.x + R      # … jusqu'au tablier, ou à l'avant de l'arche arrière
		if z1 - z0 < 0.03:
			continue
		for cote: float in [1.0, -1.0]:
			var rangs := []
			for k in 17:
				var z := lerpf(z0, z1, 0.5 - 0.5 * cos(PI * k / 16.0))
				var y := maxf(0.31, r.y + sqrt(maxf(0.0, R * R - (z - r.x) * (z - r.x))))
				if k == 0 or (k == 16 and not avant):
					rangs.append(PackedVector3Array([Vector3(cote * x0, 0.3, z), Vector3(cote * x0, 0.3, z), Vector3(cote * x1, 0.3, z)]))
				rangs.append(PackedVector3Array([Vector3(cote * x0, 0.3, z), Vector3(cote * x0, y, z), Vector3(cote * x1, y, z)]))
			_loft(rangs, _moquette, "PassageDeRoue")
	var bas := maxf(0.3, maxf(_dessus_arche(z_tablier - 0.025), maxf(_dessus_arche(z_tablier), _dessus_arche(z_tablier + 0.025))))
	if haut - bas > 0.02:
		for cote: float in [1.0, -1.0]:
			Outils3D.boite(self, Vector3(x1 - x0, haut - bas, 0.04), Vector3(cote * (x0 + x1) * 0.5, (haut + bas) * 0.5, z_tablier), _moquette)


# ═══════════ Combiné d'instruments ═══════════

func _graduations(fiche: Dictionary) -> void:
	var eng: Dictionary = fiche.get("eng", {})
	var ch := float(eng.get("ch", 120))
	var ev: bool = bool(fiche.get("ev", false)) or fiche.get("gb", "") == "ev"
	vitesse_cadran = 200.0 if ev else (240.0 if ch < 200 else (280.0 if ch < 380 else 340.0))
	var rpm := float(eng.get("rpm", 6000))
	regime_cadran = 12000.0 if ev else maxf(6000.0, ceilf((rpm + 900.0) / 1000.0) * 1000.0)
	_g.rouge = 0.0 if ev else rpm + 400.0


func _combine() -> void:
	var sx: float = _g.siege_x
	var cb: float = float(_g.ceinture) - 0.03
	var lev: float = float(_g.z_pare_brise_bas) - 0.36
	var centre_y := cb - 0.035
	var face := lev - 0.008          # au ras de la lèvre de la planche : plus en retrait, elle en cachait le bas
	# casquette : demi-coque au-dessus des cadrans, juste assez haute pour que l'œil voie leur bord supérieur dessous
	var bord := face - 0.06
	var o := oeil_conducteur
	var haut := 0.05
	for k in 7:
		var th := PI * 0.5 * k / 6.0
		var p := Vector2(0.095 + sin(th) * 0.078, centre_y + cos(th) * 0.078)          # bord extérieur d'un cadran
		var f := (bord - o.z) / (face - o.z)
		haut = maxf(haut, (lerpf(o.y, p.y, f) + 0.004 - cb) / cos(asin(p.x * f / 0.22)))
	var rangs := []
	for k in 13:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(k) / 12.0)
		var x := sx + sin(a) * 0.22
		var h := cos(a)
		var rang := PackedVector3Array()
		rang.append(Vector3(x, cb - 0.02, lev + 0.17))
		rang.append(Vector3(x, cb + (haut - 0.012) * h, lev + 0.09))
		rang.append(Vector3(x, cb + (haut + 0.006) * h, lev))
		rang.append(Vector3(x, cb + haut * h, bord))
		rangs.append(rang)
	_loft(rangs, _plastique, "Casquette")
	# fond du combiné et cadrans gradués
	Outils3D.boite(self, Vector3(0.4, 0.15, 0.05), Vector3(sx, centre_y, face + 0.027), _plastique)
	for i in 2:
		await _souffler()
		var vitesse := i == 0
		var c := Vector3(sx + (0.095 if vitesse else -0.095), centre_y, face)
		var cadran := Carrosserie.maille()
		var q := QuadMesh.new()
		q.size = Vector2(0.15, 0.15)
		cadran.mesh = q
		cadran.position = c
		cadran.rotation.y = PI          # face au conducteur (qui regarde vers +Z)
		var m := StandardMaterial3D.new()
		m.albedo_texture = _texture_cadran(vitesse)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.35
		m.roughness = 0.4
		cadran.material_override = m
		cadran.name = "Cadran"
		add_child(cadran)
		# chiffres : tous les 20 ou 40 km/h, tous les 1 000 tr/min
		var maxi := vitesse_cadran if vitesse else regime_cadran / 1000.0
		var pas := (40.0 if maxi > 200.0 else 20.0) if vitesse else (2.0 if maxi > 8.0 else 1.0)
		var v := 0.0
		while v <= maxi + 0.01:
			var th := deg_to_rad(-120.0 + 240.0 * v / maxi)
			var l := Label3D.new()
			l.text = str(int(v))
			l.font_size = 22
			l.pixel_size = 0.0005
			l.outline_size = 0
			l.modulate = Color(0.92, 0.93, 0.95)
			l.shaded = false
			l.position = c + Vector3(-sin(th) * 0.05, cos(th) * 0.05, -0.002)
			l.rotation.y = PI
			add_child(l)
			v += pas
		var unite := Label3D.new()
		unite.text = "km/h" if vitesse else "×1000 tr/min"
		unite.font_size = 14
		unite.pixel_size = 0.0005
		unite.outline_size = 0
		unite.modulate = Color(0.7, 0.72, 0.75)
		unite.shaded = false
		unite.position = c + Vector3(0, -0.038, -0.002)
		unite.rotation.y = PI
		add_child(unite)
		# aiguille sur pivot (rotation.z positive = sens horaire vu du conducteur)
		var pivot := Node3D.new()
		pivot.name = "AiguilleVitesse" if vitesse else "AiguilleRegime"
		pivot.position = c + Vector3(0, 0, -0.004)
		add_child(pivot)
		Outils3D.boite(pivot, Vector3(0.003, 0.058, 0.002), Vector3(0, 0.024, 0), Outils3D.materiau(Color(1.0, 0.3, 0.08), 0.4, 0.0, 1.6))
		var moyeu := Outils3D.cylindre(pivot, 0.008, 0.006, Vector3.ZERO, _plastique, 12)
		moyeu.rotation.x = PI * 0.5
		if vitesse:
			aiguille_vitesse = pivot
		else:
			aiguille_regime = pivot
	regler_compteurs(0.0, 0.0)


## Fond de cadran dessiné : graduations blanches sur 240°, zone rouge du compte-tours.
## Cadrans déjà dessinés, par (genre, graduation, zone rouge) : le dessin pixel par pixel coûtait ≈ 30 ms par voiture.
static var _cadrans := {}
static var _disque: Image                      ## fond noir cerclé, le même pour tous


func _texture_cadran(vitesse: bool) -> ImageTexture:
	var cle := "%s|%d|%d" % ["v" if vitesse else "r", int(vitesse_cadran if vitesse else regime_cadran), int(_g.get("rouge", 0.0))]
	if not _cadrans.has(cle):
		_cadrans[cle] = _dessiner_cadran(vitesse)
	return _cadrans[cle]


func _dessiner_cadran(vitesse: bool) -> ImageTexture:
	var n := 256
	var c := Vector2(n, n) * 0.5
	var r_ext := n * 0.48
	if _disque == null:
		_disque = Image.create(n, n, false, Image.FORMAT_RGBA8)
		_disque.fill(Color(0, 0, 0, 0))
		for y in n:
			for x in n:
				var d := Vector2(x, y).distance_to(c)
				if d < r_ext:
					_disque.set_pixel(x, y, Color(0.035, 0.037, 0.042) if d < r_ext - 4.0 else Color(0.55, 0.57, 0.6))
	var img := _disque.duplicate() as Image
	var maxi := vitesse_cadran if vitesse else regime_cadran
	var petit := (10.0 if vitesse else 500.0)
	var grand := (20.0 if vitesse else 1000.0)
	var rouge: float = 0.0 if vitesse else float(_g.get("rouge", 0.0))
	var v := 0.0
	while v <= maxi + 0.01:
		var th := deg_to_rad(-120.0 + 240.0 * v / maxi)
		var dir := Vector2(sin(th), -cos(th))
		var fort := fmod(v + 0.01, grand) < 0.1
		var long := 18.0 if fort else 9.0
		var coul := Color(1.0, 0.25, 0.15) if rouge > 0.0 and v >= rouge else Color(0.93, 0.94, 0.96)
		for s in int(long):
			for e in (3 if fort else 2):
				var p := c + dir * (r_ext - 8.0 - s) + Vector2(-dir.y, dir.x) * (e - 1)
				img.set_pixelv(p.round(), coul)
		v += petit
	# arc rouge du compte-tours
	if rouge > 0.0:
		for i in 200:
			var k := rouge / maxi + (1.0 - rouge / maxi) * i / 199.0
			var th := deg_to_rad(-120.0 + 240.0 * k)
			var dir := Vector2(sin(th), -cos(th))
			for e in 4:
				img.set_pixelv((c + dir * (r_ext - 6.0 - e)).round(), Color(0.85, 0.12, 0.08))
	return ImageTexture.create_from_image(img)


# ═══════════ Volant, colonne, pédalier ═══════════

## De combien baisser le volant (10 cm au plus) pour que sa couronne ne passe que devant le bas des cadrans, vue des yeux du conducteur.
func _baisse_du_volant() -> float:
	var o := oeil_conducteur
	var lev := float(_g.z_pare_brise_bas) - 0.36
	var face := lev - 0.008
	var axe_y := float(_g.ceinture) - 0.17
	var baisse := 0.0
	for k in 25:
		var a := deg_to_rad(-60.0 + 5.0 * k)
		var y := axe_y + cos(a) * 0.19 * sin(deg_to_rad(64)) + 0.014
		var z := lev - 0.21 + cos(a) * 0.19 * cos(deg_to_rad(64))
		var f := (z - o.z) / (face - o.z)          # où la ligne de l'œil au cadran croise la couronne
		if absf(absf(sin(a) * 0.19 / f) - 0.095) < 0.075:
			baisse = maxf(baisse, y - lerpf(o.y, float(_g.ceinture) - 0.065 - 0.015, f))
	return minf(baisse, 0.1)


func _volant(sport := false) -> void:
	var sx: float = _g.siege_x
	var lev: float = float(_g.z_pare_brise_bas) - 0.36
	volant = Node3D.new()
	volant.name = "Volant"
	volant.position = Vector3(sx, float(_g.ceinture) - 0.17 - _baisse_du_volant(), lev - 0.21)
	volant.rotation.x = deg_to_rad(-64)   # colonne inclinée : le plan du volant fait face au conducteur
	add_child(volant)
	GarnituresHabitacle.volant(self, volant, niveau, sport)
	Outils3D.fusionner(volant)
	# colonne et carénage, dans l'axe du volant vers la planche
	var axe := Vector3(0, -cos(deg_to_rad(64)), sin(deg_to_rad(64)))
	var colonne := Outils3D.cylindre(self, 0.045, 0.24, volant.position + axe * 0.16, _plastique, 14)
	colonne.rotation.x = deg_to_rad(-64)
	GarnituresHabitacle.commodos(self, volant.position, axe)


func _pedalier(trois: bool) -> void:
	var sx: float = _g.siege_x
	var zb: float = _g.z_pare_brise_bas
	var pedales: Array[float] = [sx + 0.05, sx - 0.1]
	if trois:
		pedales = [sx + 0.12, sx, sx - 0.11]
	# le passage de roue mord sur le pédalier : les pédales se décalent vers le milieu, comme sur une vraie voiture
	var decale := maxf(0.0, pedales[0] + 0.05 - float(_g.W) * 0.26)
	for i in pedales.size():
		pedales[i] -= decale
		var large: bool = (not trois and i == 0) or (trois and i == 1)
		var p := Outils3D.boite(self, Vector3(0.1 if large else 0.06, 0.09, 0.012), Vector3(pedales[i], 0.42, zb - 0.02), _alu)
		p.rotation.x = -0.5
		Outils3D.boite(self, Vector3(0.015, 0.2, 0.015), Vector3(pedales[i], 0.52, zb + 0.03), _plastique).rotation.x = -0.3


# ═══════════ Console, sélecteur ═══════════

func _console(gb: String, ev: bool) -> void:
	var zb: float = _g.z_pare_brise_bas
	var lev := zb - 0.36
	var cb: float = float(_g.ceinture) - 0.03
	# console : section arrondie qui descend de la planche jusqu'entre les sièges
	var rangs := []
	var pts_z: Array[float] = [lev + 0.12, lev - 0.02, lev - 0.25, lev - 0.55, lev - 0.95]
	var pts_y: Array[float] = [cb - 0.42, 0.56, 0.5, 0.49, 0.6]
	for k in pts_z.size():
		var rang := PackedVector3Array()
		for i in 9:
			var a := lerpf(-PI * 0.5, PI * 0.5, i / 8.0)
			var larg := 0.11 if k < pts_z.size() - 1 else 0.095
			rang.append(Vector3(sin(a) * larg, 0.32 + (pts_y[k] - 0.32) * (0.75 + 0.25 * cos(a)), pts_z[k]))
		rangs.append(rang)
	_loft(rangs, _plastique, "Console")
	# accoudoir central, cousu
	GarnituresHabitacle.coussin(self, self, Vector3(0.18, 0.062, 0.32), Vector3(0, 0.63, lev - 0.85), _tissu_joues, 0.3).name = "Accoudoir"
	var couture := PackedVector3Array()
	for cote: float in [1.0, -1.0]:
		couture = PackedVector3Array([Vector3(cote * 0.07, 0.6605, lev - 0.985), Vector3(cote * 0.07, 0.6605, lev - 0.715)])
		GarnituresHabitacle.piqure(self, self, couture, Vector3.UP, _accent)
	GarnituresHabitacle.console(self, Vector3(0, 0.5, lev - 0.3), gb, ev, niveau)


# ═══════════ Sièges ═══════════

## Hauteur sous laquelle rien ne peut tenir contre la tôle à l'abscisse z : le dessus du passage de roue.
func _dessus_arche(z: float) -> float:
	var y := 0.0
	for r: Vector3 in _g.get("passages", []):
		var d := absf(z - r.x)
		if d < r.z + 0.01:
			y = maxf(y, r.y + sqrt(maxf(0.0, r.z * r.z - d * d)) + 0.015)
	return y


## Le même, à 8 cm près : pour les points écartés dont la face ne doit pas couper l'arche entre eux.
func _dessus_arche_pres(z: float) -> float:
	var y := 0.0
	for k in 5:
		y = maxf(y, _dessus_arche(z + (k - 2) * 0.04))
	return y


func _banquette() -> void:
	# l'assise tient entre les passages de roue ; le haut du dossier prend toute la largeur au-dessus d'eux
	# (voitures basses : tout le dossier est à hauteur des passages de roue)
	var pleine := float(_g.W) - 0.3 if float(_g.ceinture) > 1.04 else float(_g.W) * 0.5
	var larg := minf(pleine, float(_g.W) - 0.3 if _dessus_arche(-1.24) < 0.35 else float(_g.W) * 0.51)
	var rangs := []
	for k in 5:
		var z := lerpf(-0.78, -1.22, k / 4.0)
		var rang := PackedVector3Array()
		for i in 13:
			var x := lerpf(-larg * 0.5, larg * 0.5, i / 12.0)
			rang.append(Vector3(x, 0.56 - 0.02 * cos(x * 9.0), z))
		rangs.append(rang)
	_loft(rangs, _tissu, "Banquette")
	Outils3D.boite(self, Vector3(larg, 0.18, 0.46), Vector3(0, 0.46, -1.0), _tissu_joues)
	var coupe := maxf(0.58, maxf(_dessus_arche(-1.2), maxf(_dessus_arche(-1.3), _dessus_arche(-1.4))) + 0.03)
	var dos := Outils3D.boite(self, Vector3(pleine, 1.14 - coupe, 0.1), Vector3(0, (1.14 + coupe) * 0.5, -1.3 - ((1.14 + coupe) * 0.5 - 0.86) * 0.15), _tissu)
	dos.rotation.x = -0.15
	if coupe > 0.58:
		Outils3D.boite(self, Vector3(larg, coupe - 0.58, 0.1), Vector3(0, (0.58 + coupe) * 0.5, -1.27), _tissu)
	# tablette, sauf si la lunette descend plus en avant que le dossier (deux places, moteur arrière) : elle passerait entre les sièges
	if float(_g.z_lunette) + 0.12 < -1.35:
		Outils3D.boite(self, Vector3(pleine + 0.04, 0.02, 0.45), Vector3(0, float(_g.ceinture), float(_g.z_lunette) + 0.12), _plastique)


# ═══════════ Portes, montants, pavillon ═══════════

func _portes_et_pavillon(portes := 5) -> void:
	var W: float = _g.W
	var cb: float = _g.ceinture
	var toit: float = _g.toit
	var zb: float = _g.z_pare_brise_bas
	var zh: float = _g.z_pare_brise_haut
	var zl: float = _g.z_lunette
	var dt: float = _g.demi_toit
	var peau: Callable = _g.get("dans_la_tole", Callable())
	for cote: float in [1.0, -1.0]:
		var x := cote * minf(W * 0.5 - 0.075, float(_g.get("demi_porte", W * 0.5)) - 0.045)
		# garniture de porte galbée : panneau, accoudoir, poignée, haut-parleur
		var rangs := []
		for k in 17:
			var z := lerpf(zb - 0.03, zl + 0.25, k / 16.0)   # depuis le bout de la planche de bord
			var rang := PackedVector3Array()
			var pas := absf(zb - 0.28 - zl) / 16.0   # le bas passe au-dessus de l'aile, y compris entre deux rangs
			var sur_aile := maxf(_dessus_arche(z), maxf(_dessus_arche(z - pas), _dessus_arche(z + pas)))
			# voiture basse : les pièces du haut descendent avec la ceinture, dans le même ordre
			for i in 12:
				var q := Vector3(x, maxf(lerpf(0.33, cb, i / 11.0), minf(sur_aile, cb)), z)
				rang.append(peau.call(q) if peau.is_valid() else q)
			rangs.append(rang)
		_loft(rangs, _plastique_doux, "Garniture")
		# un point de la garniture telle qu'elle est maillée : ce qu'on y pose ne la traverse nulle part
		var mur := func(y: float, z: float, e: float) -> Vector3:
			var fz := clampf(inverse_lerp(zb - 0.03, zl + 0.25, z) * 16.0, 0.0, 15.999)
			var k := int(fz)
			var xs := 0.0
			for d: int in [0, 1]:
				var rang: PackedVector3Array = rangs[k + d]
				var i := 0
				while i < 10 and rang[i + 1].y < y:
					i += 1
				var xd := lerpf(rang[i].x, rang[i + 1].x, clampf(inverse_lerp(rang[i].y, rang[i + 1].y, y), 0.0, 1.0)) if rang[i + 1].y > rang[i].y + 0.0001 else rang[i].x
				xs += xd * ((fz - k) if d == 1 else 1.0 - (fz - k))
			return Vector3(xs - cote * (e + 0.004), y, z)
		await _souffler()
		var arches: Vector2 = _g.get("arches", Vector2(0.95, -0.95))
		var milieu := float(_g.get("z_montant_b", -0.6))
		await GarnituresHabitacle.porte(self, cote, milieu + 0.06, minf(zb - 0.24, arches.x), cb, 0.33, mur, niveau, true)
		if portes >= 4:
			await _souffler()
			await GarnituresHabitacle.porte(self, cote, maxf(arches.y + 0.03, zl + 0.3), milieu - 0.08, cb, 0.33, mur, niveau, false)
		if _g.has("doublure"):
			continue                   # montants et ciel de toit sont ceux de la doublure
		# montant de pare-brise : fin et à plat dans le plan de la vitre
		var a := Vector3(cote * _pied_montant(zb, 0.035), cb, zb)
		var b := Vector3(cote * (_demi_toit_en(zh) - 0.01), toit - 0.02, zh)
		_montant(a, b, 0.045, 0.025, cote)
		# montant milieu (B), plus large mais derrière le conducteur ; custode arrière. Le haut suit le pavillon réel du
		# modèle (gabarit du lot Voitures : z_montant_b, z_custode, hauteur_toit(z), demi_toit_a(z)) ; sinon, valeurs
		# génériques. Un peu sous le pavillon : rien ne traverse le toit d'une caisse dont le pavillon descend vers l'arrière.
		var zb_m := float(_g.get("z_montant_b", -0.6))
		_montant(Vector3(cote * _pied_montant(zb_m, 0.06), cb, zb_m), Vector3(cote * (_demi_toit_en(zb_m) + 0.02), _toit_en(zb_m) - 0.04, zb_m), 0.08, 0.03, cote)
		var zc0 := zl + 0.3
		var zc1 := float(_g.get("z_custode", zl + 0.45))
		_montant(Vector3(cote * _pied_montant(zc0, 0.07), minf(cb, _toit_en(zc0) - 0.1), zc0), Vector3(cote * (_demi_toit_en(zc1) - 0.03), _toit_en(zc1) - 0.06, zc1), 0.22, 0.03, cote)
	if not _g.has("doublure"):
		_pavillon(zh, zl)
	# pare-soleils, plafonnier, rétroviseur intérieur
	if not _g.has("doublure"):      # sinon, dans la doublure : un appel de dessin de moins
		for x: float in [float(_g.siege_x), -float(_g.siege_x)]:
			var ps := Outils3D.boite(self, Vector3(0.34, 0.016, 0.15), Vector3(x, toit - 0.06, zh - 0.08), _ciel)
			ps.rotation.x = 0.22
		Outils3D.boite(self, Vector3(0.12, 0.012, 0.07), Vector3(0, toit - 0.04, zh - 0.14), _ciel)
	Outils3D.boite(self, Vector3(0.018, 0.05, 0.018), miroir + Vector3(0, 0.045, 0.02), _plastique)
	var retro := Node3D.new()
	retro.name = "Retroviseur"
	retro.position = miroir
	retro.rotation = Vector3(0.05, 0.12, 0)     # orienté vers le conducteur
	add_child(retro)
	# boîtier plastique noir aplati aux coins arrondis ; glace (reflet) seulement côté conducteur (face −Z)
	var boitier := Carrosserie.maille()
	boitier.mesh = _plaque_arrondie(MIROIR.x, MIROIR.y, 0.018, 0.032)
	boitier.material_override = _plastique
	boitier.name = "Boitier"
	retro.add_child(boitier)
	var glace := Carrosserie.maille()
	glace.mesh = _plaque_arrondie(0.236, 0.055, 0.013, 0.002)
	var reflet := StandardMaterial3D.new()
	reflet.albedo_color = Color(0.5, 0.53, 0.56)
	reflet.metallic = 0.85
	reflet.roughness = 0.06
	glace.material_override = reflet
	glace.position = Vector3(0, 0, -0.017)
	glace.name = "Glace"
	retro.add_child(glace)
	# poignées de maintien au-dessus des portes
	for cote: float in [1.0, -1.0]:
		var ou := Vector3(cote * (dt - 0.02), toit - 0.1, -0.35)
		if peau.is_valid():      # contre le ciel de toit, même très courbe : à hauteur fixe elle flottait dans une voiture basse
			ou = (peau.call(Vector3(cote * (_demi_toit_en(-0.35) + 0.01), toit + 0.1, -0.35)) as Vector3) + Vector3(-cote * 0.012, -0.012, 0)
		var poignee := Outils3D.boite(self, Vector3(0.025, 0.02, 0.2), ou, _plastique_doux)
		poignee.rotation.z = cote * 0.5


## Pavillon (ciel de toit) : légèrement bombé, plus bas sur les bords ; suit le profil réel du toit s'il est connu
func _pavillon(zh: float, zl: float) -> void:
	var rangs_p := []
	for k in 9:
		var z := lerpf(zh - 0.02, zl + 0.15, k / 8.0)
		var hz := _toit_en(z)
		var dz := _demi_toit_en(z)
		var rang := PackedVector3Array()
		for i in 11:
			var x := lerpf(-dz, dz, i / 10.0)
			rang.append(Vector3(x, hz - 0.03 - 0.035 * pow(absf(x) / dz, 3.0), z))
		rangs_p.append(rang)
	_loft(rangs_p, _ciel, "Pavillon")


## Plaque aux coins arrondis (largeur × hauteur dans le plan XY, rayon des coins, épaisseur selon Z), centrée.
func _plaque_arrondie(largeur: float, hauteur: float, rayon: float, epaisseur: float) -> ArrayMesh:
	var contour := PackedVector2Array()
	var centres := [Vector2(largeur * 0.5 - rayon, hauteur * 0.5 - rayon), Vector2(-largeur * 0.5 + rayon, hauteur * 0.5 - rayon),
		Vector2(-largeur * 0.5 + rayon, -hauteur * 0.5 + rayon), Vector2(largeur * 0.5 - rayon, -hauteur * 0.5 + rayon)]
	for c in 4:
		for i in 7:
			var a := PI * 0.5 * c + PI * 0.5 * i / 6.0
			contour.append(centres[c] + Vector2(cos(a), sin(a)) * rayon)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var e := epaisseur * 0.5
	var n := contour.size()
	for i in n:
		var p0 := contour[i]
		var p1 := contour[(i + 1) % n]
		# faces avant et arrière (éventail depuis le centre), flanc
		for z: float in [-e, e]:
			st.add_vertex(Vector3(0, 0, z))
			st.add_vertex(Vector3(p0.x, p0.y, z))
			st.add_vertex(Vector3(p1.x, p1.y, z))
		st.add_vertex(Vector3(p0.x, p0.y, -e))
		st.add_vertex(Vector3(p1.x, p1.y, -e))
		st.add_vertex(Vector3(p1.x, p1.y, e))
		st.add_vertex(Vector3(p0.x, p0.y, -e))
		st.add_vertex(Vector3(p1.x, p1.y, e))
		st.add_vertex(Vector3(p0.x, p0.y, e))
	st.generate_normals()
	return st.commit()


## Hauteur intérieure du pavillon à z (gabarit du modèle : Callable hauteur_toit ; sinon toit constant).
func _toit_en(z: float) -> float:
	var f: Variant = _g.get("hauteur_toit")
	if f is Callable and (f as Callable).is_valid():
		return float((f as Callable).call(z))
	return float(_g.toit)


## Écart au milieu du pied d'un montant à z : au bas des vitres (gabarit : demi_ceinture(z)), la caisse rentrant au-dessus
## de la ceinture ; sans cette clé, la largeur hors tout moins `marge`.
func _pied_montant(z: float, marge: float) -> float:
	var x := float(_g.W) * 0.5 - marge
	var f: Variant = _g.get("demi_ceinture")
	if f is Callable and (f as Callable).is_valid():
		x = minf(x, float((f as Callable).call(z)))
	return x


## Demi-largeur du pavillon à z (Callable demi_toit_a ; sinon demi_toit constant).
func _demi_toit_en(z: float) -> float:
	var f: Variant = _g.get("demi_toit_a")
	if f is Callable and (f as Callable).is_valid():
		return float((f as Callable).call(z))
	return float(_g.demi_toit)


## Montant entre a et b : bande de largeur `large` tangente à la vitre, épaisseur `epais` vers l'intérieur.
func _montant(a: Vector3, b: Vector3, large: float, epais: float, cote: float) -> void:
	var axe := (b - a).normalized()
	var lateral := Vector3(cote, 0, 0)
	var dans_vitre := (lateral - axe * lateral.dot(axe)).normalized()   # largeur : vers l'extérieur, perpendiculaire au montant
	var interieur := axe.cross(dans_vitre).normalized()
	if interieur.y > 0.0:
		interieur = -interieur
	var demi := dans_vitre * large * 0.5
	var rangs := []
	var peau: Callable = _g.get("dans_la_tole", Callable())   # le montant suit la vitre et le toit, qui sont courbes
	for k in 15:
		var p := a.lerp(b, k / 14.0) - demi   # le point donné est le bord extérieur : toute la largeur va vers l'intérieur (rien ne perce la tôle)
		var rang := PackedVector3Array()
		rang.append(p - demi)
		rang.append(p - demi * 0.6 + interieur * epais)
		rang.append(p + demi * 0.6 + interieur * epais)
		rang.append(p + demi)
		if peau.is_valid():
			# la tranche est déplacée d'un bloc : ramener chaque point séparément l'aplatirait en ruban
			for passe in 2:
				var d := Vector3.ZERO
				for q: Vector3 in rang:
					var e: Vector3 = (peau.call(q) as Vector3) - q
					d = Vector3(e.x if absf(e.x) > absf(d.x) else d.x, minf(d.y, e.y), 0.0)
				for i in rang.size():
					rang[i] += d
		rangs.append(rang)
	_loft(rangs, _plastique_doux, "Montant")
