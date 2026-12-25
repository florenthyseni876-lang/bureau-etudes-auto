class_name Personnage
extends Node3D
## Une personne à pied : corps articulé (scripts/personnages), visage, vêtements. Elle marche le long d'une suite de points, les pieds
## posés au sol, puis attend en se tournant vers un point : elle respire, change d'appui, regarde autour d'elle, cligne des yeux.
## Postures : `pose` = "idle", "capot" (penché sous le capot), "roue" (genou à terre), "dessous" (bras levés sous la voiture),
## "clavier" (mains sur le comptoir), "telephone", "assis", "parle" (assis, avec les mains), "discute" (debout), "menace" (poing levé),
## "salue" (fait signe d'un bras).

signal arrive

const VITESSE := 1.3
var vitesse := VITESSE           ## le client pressé marche plus vite : on l'attend
const LOIN := 12.0             ## au-delà : maillage simple, visage et doigts absents
const PORTEES := [3.5, 7.0, LOIN, LOIN]     ## la même distance, selon la qualité graphique (Reglages.qualite)
const RECOUVREMENT := 0.05      ## m
const CUISSE := 0.4302           ## longueurs et inclinaisons au repos des deux os de la jambe (CorpsPersonnage.REPOS)
const TIBIA := 0.4157
const INCL_CUISSE := -0.0279
const INCL_TIBIA := 0.0578
const NB := 30
## réglages d'une posture (radians, mètres)
enum { BAS, AVANT, COTE, PITCH, LACET, ROULIS, DOS, THORAX, TORSION, COU, TETE_Y, TETE_R, BRAS_G, OUVRE_G, VRILLE_G, COUDE_G, MAIN_G, DOIGTS_G, BRAS_D, OUVRE_D, VRILLE_D, COUDE_D, MAIN_D, DOIGTS_D,
	PIED_Z_G, PIED_Y_G, PIED_P_G, PIED_Z_D, PIED_Y_D, PIED_P_D }

var chemin: Array[Vector3] = []
var allure := -1.0              ## ≥ 0 : déplacé de l'extérieur (autre joueur), jambes à cette vitesse (m/s)
var regard := Vector3.ZERO      ## point vers lequel se tourner une fois arrivé
var pose := "idle"
var humeur := 0.0               ## −1 fâché … 1 souriant : sourcils et coins de la bouche
var parle := false              ## les lèvres bougent (toujours vrai dans les poses « parle » et « discute »)
var bras_tendus := false        ## les deux mains portent quelque chose devant soi

var apparence := {}
var tenue := ""
var _os: Skeleton3D
var _pres: MeshInstance3D
var _loin: MeshInstance3D
var _ombre: MeshInstance3D       ## de près, l'ombre est celle du maillage simple : le détail n'y compte que pour la carte graphique
var _portee := 0.0
var _t := 0.0
var _phase := 0.0
var _marche := 0.0              ## 0 à l'arrêt … 1 en marche
var _v := 0.0
var _p := PackedFloat32Array()
var _but := PackedFloat32Array()
var _retard := 0.0
var _saut := 0
var _graine := 0.0
var _rang := {}
var _de_pres := true
var _variante := {}
var _tache := -1                ## corps en cours de fabrication

static var _materiau: Shader


## Compatibilité : quatre couleurs suffisent, le reste de la personne en découle toujours de la même façon.
func construire(couleur_haut: Color, couleur_bas: Color, couleur_peau := Color(0.85, 0.66, 0.52), couleur_cheveux := Color(0.2, 0.14, 0.1), bande := false) -> void:
	var ap := ApparencePersonnage.de(couleur_haut.to_html() + couleur_bas.to_html(), false)
	for k: Array in [["skin", couleur_peau], ["hair", couleur_cheveux], ["shirt", couleur_haut], ["pants", couleur_bas], ["work", couleur_haut]]:
		ap[k[0]] = (k[1] as Color).to_rgba32() >> 8
	habiller(ap, "travail" if bande else "ville")


## Donne son corps à la personne ; peut être rappelée pour changer de tenue.
func habiller(ap: Dictionary, p_tenue := "ville") -> void:
	apparence = ap
	tenue = p_tenue
	var d := ApparencePersonnage.detail(ap, p_tenue)
	if _os == null:
		_os = CorpsPersonnage.squelette()
		_os.name = "Corps"
		add_child(_os)
		_pres = MeshInstance3D.new()
		_loin = MeshInstance3D.new()
		_ombre = MeshInstance3D.new()
		_pres.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for m: MeshInstance3D in [_pres, _loin, _ombre]:
			_os.add_child(m)
			m.skin = CorpsPersonnage.peau(_os)
			m.skeleton = NodePath("..")
		_regler_portee()
		_p.resize(NB)
		_but.resize(NB)
		for k: String in CorpsPersonnage.REPOS:
			_rang[k] = CorpsPersonnage.os(k)
	if _materiau == null:
		_materiau = load("res://scripts/personnages/personnage.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _materiau
	mat.set_shader_parameter("couleurs", d.palette)
	mat.set_shader_parameter("barbe", d.barbe)
	mat.set_shader_parameter("crane", 0.55 if d.variante.coiffure == "rase" else 0.92)
	corps_pret()
	_variante = d.variante
	if CorpsPersonnage.pret(_variante):
		_poser_corps()
	else:       # une quarantaine de millisecondes : bâti dans un autre fil, la personne paraît quelques images plus tard
		_os.visible = false
		_tache = WorkerThreadPool.add_task(_batir.bind(_variante), true, "Personnage")
	_pres.material_override = mat
	_loin.material_override = mat
	_ombre.material_override = mat
	_graine = float(int(ap.get("seed", 0)) % 1000) * 0.137
	_t = _graine
	_phase = fmod(_graine, 1.0)        # deux personnes ne marchent pas au même pas
	# morphologie
	var e := float(d.taille) / 1.75
	_os.scale = Vector3.ONE * e
	var l: float = d.large
	var v: float = d.ventre
	for k: Array in [["v_thorax", l, lerpf(1.0, v, 0.35)], ["v_dos", l * lerpf(1.0, v, 0.5), v], ["v_bassin", lerpf(1.0, l, 0.7) * lerpf(1.0, v, 0.2), lerpf(1.0, v, 0.5)], ["v_bras_g", l, l], ["v_bras_d", l, l],
			["v_avant_g", l, l], ["v_avant_d", l, l], ["v_cuisse_g", l, l], ["v_cuisse_d", l, l], ["v_mollet_g", l, l], ["v_mollet_d", l, l], ["nez", d.nez, d.nez]]:
		_os.set_bone_pose_scale(_rang[k[0]], Vector3(k[1], 1.0, k[2]))
	_os.set_bone_pose_scale(_rang.tete, (d.visage as Vector3) / sqrt(e))        # la tête varie moins que la taille
	for c: String in ["g", "d"]:
		var r: Vector3 = _os.get_bone_rest(_rang["epaule_" + c]).origin
		_os.set_bone_pose_position(_rang["epaule_" + c], Vector3(r.x * l, r.y, r.z))
	_viser()
	_p = _but.duplicate()
	_articuler()


static func _batir(v: Dictionary) -> void:
	CorpsPersonnage.calculer(v, true)
	CorpsPersonnage.calculer(v, false)


func _poser_corps() -> void:
	_pres.mesh = CorpsPersonnage.maillage(_variante, true)
	_loin.mesh = CorpsPersonnage.maillage(_variante, false)
	_ombre.mesh = _loin.mesh
	_os.visible = true


## Distance du passage au maillage simple, selon la qualité graphique. Les deux portées se recouvrent un peu, sans marge : avec une
## marge (hystérésis), une personne qui paraît juste à cette distance n'a encore aucun des deux corps et reste invisible.
func _regler_portee() -> void:
	var d: float = PORTEES[clampi(Reglages.qualite, 0, PORTEES.size() - 1)]
	if d == _portee:
		return
	_portee = d
	for m: MeshInstance3D in [_pres, _ombre]:
		m.visibility_range_end = d + RECOUVREMENT
	_loin.visibility_range_begin = d - RECOUVREMENT


## Attend la fin du corps s'il est en train d'être bâti.
func corps_pret() -> void:
	if _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)
		_tache = -1
		_poser_corps()


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and _tache >= 0:
		WorkerThreadPool.wait_for_task_completion(_tache)


func aller(points: Array[Vector3], vers: Vector3) -> void:
	chemin = points.duplicate()
	regard = vers


func en_marche() -> bool:
	return not chemin.is_empty()


## Point entre les deux yeux, dans le monde.
func yeux() -> Vector3:
	return _os.global_transform * (_os.get_bone_global_pose(_rang.tete) * Vector3(0, 0.0935, 0.07)) if _os else global_position + Vector3(0, 1.62, 0)


func _process(delta: float) -> void:
	_v = 0.0
	if allure >= 0.0:
		_v = allure if allure > 0.3 else 0.0
	elif chemin.is_empty():
		var d := regard - global_position
		if d.length() > 0.1:
			global_rotation.y = lerp_angle(global_rotation.y, atan2(d.x, d.z), minf(1.0, delta * 4.0))
	else:
		var cible := chemin[0]
		var d := cible - global_position
		d.y = 0.0
		var pas_m := vitesse * delta
		if d.length() <= pas_m:
			global_position = Vector3(cible.x, global_position.y, cible.z)
			chemin.remove_at(0)
			if chemin.is_empty():
				arrive.emit()
		else:
			global_position += d.normalized() * pas_m
			global_rotation.y = lerp_angle(global_rotation.y, atan2(d.x, d.z), minf(1.0, delta * 8.0))
		_v = vitesse
	if _os == null:
		return
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache):
			return
		corps_pret()
	_retard += delta
	# au loin, une image sur trois suffit ; hors de vue, les jambes attendent
	_saut += 1
	if not _de_pres and _saut % 3 != 0:
		return
	if not is_visible_in_tree():
		_retard = 0.0
		return
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_regler_portee()
	_de_pres = cam == null or cam.global_position.distance_squared_to(global_position) < (_portee + 1.0) * (_portee + 1.0)
	_animer(_retard)
	_retard = 0.0


func _animer(dt: float) -> void:
	_t += dt
	_marche = move_toward(_marche, 1.0 if _v > 0.0 else 0.0, dt * 4.5)
	if _v > 0.0:
		_phase = fmod(_phase + dt * _v / _foulee(), 1.0)
	_viser()
	var k := 1.0 - exp(-dt * 7.0)
	for i in NB:
		_p[i] = lerpf(_p[i], _but[i], k)
	_articuler()
	if _de_pres:
		_visage()


## Longueur d'un cycle (deux pas) : on allonge la foulée avec l'allure.
func _foulee() -> float:
	return (0.7 + 0.42 * clampf(_v, 0.6, 4.5)) * _os.scale.x


## Posture voulue, hors marche.
func _viser() -> void:
	var p := pose if _v <= 0.0 else "idle"
	_but.fill(0.0)
	var s1 := sin(_t * 3.1)
	var s2 := sin(_t * 2.3 + 1.0)
	_regler(0.05, 0.035, 0.0, -0.18, 0.0, 0.25)
	_but[PIED_Z_G] = 0.02
	_but[PIED_Z_D] = -0.02
	_but[COU] = 0.03
	match p:
		"capot":
			_poser([BAS, -0.03, AVANT, -0.12, PITCH, 0.34, DOS, 0.3, THORAX, 0.18, COU, -0.1, TORSION, 0.08 * s2, PIED_Z_G, 0.14, PIED_Z_D, -0.12])
			_bras_de(BRAS_G, -1.15 + 0.08 * s1, 0.12, 0.15, -0.75 - 0.2 * s1, 0.2, 0.7)
			_bras_de(BRAS_D, -1.3 + 0.1 * s2, 0.08, 0.2, -0.55 - 0.25 * s2, 0.1, 0.8)
		"roue":       # un genou à terre
			_poser([BAS, -0.43, AVANT, -0.03, PITCH, 0.12, DOS, 0.16, THORAX, 0.12, COU, 0.05, PIED_Z_G, 0.33, PIED_Z_D, -0.42, PIED_Y_D, 0.03, PIED_P_D, 1.25, TORSION, 0.06 * s1])
			_bras_de(BRAS_G, -1.0 + 0.1 * s1, 0.1, 0.1, -0.55 - 0.15 * s1, 0.0, 0.8)
			_bras_de(BRAS_D, -1.15 + 0.12 * s2, 0.08, 0.1, -0.4 - 0.2 * s2, 0.0, 0.9)
		"dessous":
			_poser([PITCH, -0.05, DOS, -0.08, THORAX, -0.08, COU, -0.42, PIED_Z_G, 0.1, PIED_Z_D, -0.1])
			_bras_de(BRAS_G, -2.35 + 0.06 * s1, 0.14, 0.0, -0.75 - 0.1 * s1, 0.2, 0.7)
			_bras_de(BRAS_D, -2.45 + 0.08 * s2, 0.1, 0.0, -0.55 - 0.14 * s2, 0.1, 0.9)
		"clavier":
			_poser([PITCH, 0.03, DOS, 0.08, THORAX, 0.06, COU, 0.24])
			_bras_de(BRAS_G, -0.42, 0.1, 0.25, -1.05 + 0.02 * sin(_t * 9.0), 0.1 + 0.06 * sin(_t * 13.0), 0.35 + 0.15 * sin(_t * 17.0))
			_bras_de(BRAS_D, -0.42, 0.1, 0.25, -1.05 + 0.02 * sin(_t * 8.0), 0.1 + 0.06 * sin(_t * 11.0), 0.35 + 0.15 * sin(_t * 15.0))
		"telephone":  # le combiné à l'oreille, l'autre main sur le comptoir
			_poser([PITCH, 0.0, TETE_R, 0.1, TETE_Y, 0.12 * s2, COU, 0.05])
			_bras_de(BRAS_D, -0.85, 0.3, 0.45, -2.35, 0.15, 0.95)
			_bras_de(BRAS_G, -0.42, 0.1, 0.25, -1.0, 0.1, 0.3)
		"assis", "parle":
			_poser([BAS, -0.415, AVANT, -0.02, PITCH, -0.06, DOS, 0.05, THORAX, 0.05, PIED_Z_G, 0.4, PIED_Z_D, 0.36])
			_bras_de(BRAS_G, -0.42, 0.06, 0.28, -0.82, 0.12, 0.3)
			_bras_de(BRAS_D, -0.42, 0.06, 0.28, -0.82, 0.12, 0.3)
			if p == "parle":
				_gestes_de_parole(true)
		"discute":
			_attente()
			_gestes_de_parole(false)
		"salue":
			_attente()
			_bras_de(BRAS_G, 0.05, 0.035, 0.0, -0.18, 0.0, 0.25)
			_bras_de(BRAS_D, -2.7, 0.2 + 0.3 * sin(_t * 7.0), 0.0, -0.35, 0.0, 0.05)
		"menace":
			_attente()
			_poser([THORAX, 0.1])
			_bras_de(BRAS_D, -2.2 + 0.35 * sin(_t * 7.5), 0.25, 0.0, -1.1 - 0.4 * sin(_t * 7.5), 0.0, 1.5)
		_:
			_attente()
	if bras_tendus:
		_bras_de(BRAS_G, -0.75, 0.06, 0.2, -0.75, 0.0, 0.7)
		_bras_de(BRAS_D, -0.75, 0.06, 0.2, -0.75, 0.0, 0.7)
	var souffle := sin(_t * 1.5)
	_but[THORAX] += 0.012 * souffle
	_but[COU] -= 0.01 * souffle


## Debout sans rien faire : appui d'une jambe sur l'autre, regard qui se promène, mains qui changent de place.
func _attente() -> void:
	var appui := clampf(sin(_t * 0.31 + _graine) * 3.0, -1.0, 1.0)
	_poser([COTE, 0.035 * appui, ROULIS, 0.045 * appui, TETE_R, -0.02 * appui, BAS, -0.012 - 0.006 * absf(appui), LACET, 0.05 * appui, TORSION, -0.06 * appui])
	_but[PIED_Z_G] += 0.05 * maxf(0.0, appui)
	_but[PIED_Z_D] += 0.05 * maxf(0.0, -appui)
	_but[TETE_Y] = 0.38 * _palier(_t * 0.27 + _graine * 3.0)
	_but[COU] += 0.07 * _palier(_t * 0.21 + _graine)
	match int(absf(_t + _graine * 7.0) / 14.0) % 4 if tenue != "police" else 1:
		1:      # mains croisées devant
			_bras_de(BRAS_G, -0.32, 0.1, 0.62, -0.72, 0.1, 0.5)
			_bras_de(BRAS_D, -0.38, 0.1, 0.62, -0.74, 0.1, 0.5)
		2:      # une main sur la hanche
			_bras_de(BRAS_D if int(_graine * 10.0) % 2 == 0 else BRAS_G, 0.42, 0.62, 0.95, -1.5, 0.3, 0.6)


## Valeur qui saute d'un palier à l'autre, comme un regard : ni sinusoïde, ni tremblement.
func _palier(x: float) -> float:
	var i := floorf(x)
	var a := sin(i * 127.1 + 3.0)
	var b := sin((i + 1.0) * 127.1 + 3.0)
	return lerpf(a, b, smoothstep(0.75, 1.0, x - i)) * 0.9


## Un bras levé, l'autre au repos : la personne fait vraiment signe.
func fait_signe() -> bool:
	return pose == "salue" and _p[BRAS_D] < -2.0 and _p[BRAS_G] > -0.5


func _gestes_de_parole(assis: bool) -> void:
	var a := sin(_t * 2.1) * 0.5 + sin(_t * 3.7) * 0.3
	var b := sin(_t * 1.7 + 2.0) * 0.5 + sin(_t * 4.1) * 0.25
	_bras_de(BRAS_D, -0.42 - 0.12 * a, 0.12, 0.15 - 0.3 * a, -1.35 - 0.22 * b, -0.1 + 0.2 * a, 0.2 + 0.2 * b)
	if not assis or sin(_t * 0.6) > 0.2:
		_bras_de(BRAS_G, -0.4 - 0.1 * b, 0.12, 0.15 - 0.25 * b, -1.3 - 0.2 * a, -0.1 + 0.2 * b, 0.2)
	_but[TETE_Y] = 0.06 * b
	_but[COU] += 0.05 * a


func _poser(l: Array) -> void:
	for i in range(0, l.size(), 2):
		_but[l[i]] = l[i + 1]


func _bras_de(i: int, bras: float, ouvre: float, vrille: float, coude: float, main: float, doigts: float) -> void:
	_but[i] = bras
	_but[i + 1] = ouvre
	_but[i + 2] = vrille
	_but[i + 3] = coude
	_but[i + 4] = main
	_but[i + 5] = doigts


func _regler(bras: float, ouvre: float, vrille: float, coude: float, main: float, doigts: float) -> void:
	_bras_de(BRAS_G, bras, ouvre, vrille, coude, main, doigts)
	_bras_de(BRAS_D, bras, ouvre, vrille, coude, main, doigts)


## Pied dans le cycle : [avancée, hauteur de cheville, inclinaison]. L'appui recule à la vitesse du corps : le pied ne glisse pas.
func _pas(u: float) -> Vector3:
	u = fposmod(u, 1.0)
	var f := _foulee() / _os.scale.x
	var appui := 0.62 if _v < 2.0 else 0.45
	var demi := f * appui * 0.5
	var haut := clampf(_v * 0.075, 0.05, 0.28)
	if u < appui:
		var q := u / appui
		var talon := smoothstep(0.62, 1.0, q)              # le talon se lève avant de quitter le sol
		return Vector3(lerpf(demi, -demi, q) - 0.03, 0.085 * talon + 0.028 * (1.0 - smoothstep(0.0, 0.14, q)), -0.3 * (1.0 - smoothstep(0.0, 0.14, q)) + 0.75 * talon)
	var w := (u - appui) / (1.0 - appui)
	return Vector3(lerpf(-demi, demi, w * w * (3.0 - 2.0 * w)) - 0.03, 0.085 * (1.0 - smoothstep(0.0, 0.6, w)) + 0.028 * w + haut * sin(PI * w), lerpf(0.75, -0.3, smoothstep(0.0, 0.7, w)))


func _articuler() -> void:
	var m := smoothstep(0.0, 1.0, _marche)
	var p := _p
	var s := sin(_phase * TAU)
	var c := cos(_phase * TAU)
	var course := clampf((_v - 1.8) / 1.5, 0.0, 1.0)
	var bas := lerpf(p[BAS], -0.028 - 0.04 * course + 0.018 * cos((_phase - 0.31) * TAU * 2.0), m)
	var pitch := lerpf(p[PITCH], 0.05 + 0.08 * course, m)
	var lacet := lerpf(p[LACET], -0.1 * c, m)
	var roulis := lerpf(p[ROULIS], 0.035 * s, m)
	var bassin := Vector3(lerpf(p[COTE], 0.016 * s, m), 0.95 + bas, lerpf(p[AVANT], 0.0, m))
	var q_bassin := Quaternion(Vector3.UP, lacet) * Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.BACK, roulis)
	_os.set_bone_pose_position(_rang.bassin, bassin)
	_os.set_bone_pose_rotation(_rang.bassin, q_bassin)
	_os.set_bone_pose_rotation(_rang.dos, Quaternion(Vector3.RIGHT, lerpf(p[DOS], 0.02, m)) * Quaternion(Vector3.BACK, -roulis))
	_os.set_bone_pose_rotation(_rang.thorax, Quaternion(Vector3.RIGHT, lerpf(p[THORAX], 0.02, m)) * Quaternion(Vector3.UP, lerpf(p[TORSION], 0.2 * c, m)))
	_os.set_bone_pose_rotation(_rang.cou, Quaternion(Vector3.RIGHT, p[COU] * 0.5) * Quaternion(Vector3.UP, lerpf(p[TETE_Y] * 0.4, -0.05 * c, m)))
	_os.set_bone_pose_rotation(_rang.tete, Quaternion(Vector3.UP, lerpf(p[TETE_Y] * 0.6, -0.05 * c, m)) * Quaternion(Vector3.RIGHT, p[COU] * 0.5) * Quaternion(Vector3.BACK, p[TETE_R]))
	var inv := q_bassin.inverse()
	var hp := bassin - Vector3(0, 0.95, 0)
	for i in 2:
		var cote: String = "g" if i == 0 else "d"
		var signe := -1.0 if i == 0 else 1.0
		var o := BRAS_G + i * 6
		# bras : balancement opposé à la jambe du même côté
		var bal := (c if i == 0 else -c) * m
		var libre := 0.0 if bras_tendus else m
		var bras := lerpf(p[o], (0.38 + 0.3 * course) * bal + 0.06, libre)
		_os.set_bone_pose_rotation(_rang["epaule_" + cote], Quaternion(Vector3.BACK, signe * lerpf(p[o + 1], 0.1, libre)) * Quaternion(Vector3.RIGHT, bras) * Quaternion(Vector3.UP, -signe * lerpf(p[o + 2], 0.15, libre)))
		_os.set_bone_pose_rotation(_rang["coude_" + cote], Quaternion(Vector3.RIGHT, lerpf(p[o + 3], -0.3 + 0.18 * minf(0.0, bal) - 1.0 * course, libre)))
		_os.set_bone_pose_rotation(_rang["main_" + cote], Quaternion(Vector3.RIGHT, lerpf(p[o + 4], 0.0, libre)))
		_os.set_bone_pose_rotation(_rang["doigts_" + cote], Quaternion(Vector3.BACK, -signe * lerpf(p[o + 5], 0.4 + 0.5 * course, libre)))
		# jambe : la cheville est placée, la hanche et le genou s'en déduisent
		var f := PIED_Z_G + i * 3
		var pas := _pas(_phase + 0.5 * i)
		var pied := Vector3(p[f], p[f + 1], p[f + 2]).lerp(pas, m)
		var hanche := q_bassin * Vector3(signe * 0.092, -0.02, 0) + hp + Vector3(0, 0.95, 0)
		var d := inv * (Vector3(signe * (0.1 if m < 0.5 else 0.085), 0.085 + pied.y, pied.x - 0.012) - hanche)
		var lon := clampf(d.length(), 0.2, CUISSE + TIBIA - 0.001)
		var dir := atan2(-d.z, -d.y)
		var a := acos(clampf((CUISSE * CUISSE + lon * lon - TIBIA * TIBIA) / (2.0 * CUISSE * lon), -1.0, 1.0))
		var g := PI - acos(clampf((CUISSE * CUISSE + TIBIA * TIBIA - lon * lon) / (2.0 * CUISSE * TIBIA), -1.0, 1.0))
		var ecart := asin(clampf(d.x / lon, -0.6, 0.6))
		_os.set_bone_pose_rotation(_rang["hanche_" + cote], Quaternion(Vector3.BACK, ecart) * Quaternion(Vector3.RIGHT, dir - a - INCL_CUISSE))
		_os.set_bone_pose_rotation(_rang["genou_" + cote], Quaternion(Vector3.RIGHT, g - INCL_TIBIA + INCL_CUISSE))
		_os.set_bone_pose_rotation(_rang["pied_" + cote], Quaternion(Vector3.RIGHT, pied.z - (dir - a) - g + INCL_TIBIA - pitch) * Quaternion(Vector3.UP, signe * 0.12))


## Yeux, paupières, sourcils et bouche ; seulement de près.
func _visage() -> void:
	var c := fmod(_t * 0.9 + _graine, 3.6)
	var ferme := 0.0
	if c < 0.16:
		ferme = sin(PI * c / 0.16)
	elif c > 2.1 and c < 2.24 and int(_t) % 3 == 0:
		ferme = sin(PI * (c - 2.1) / 0.14)
	var vif := Vector2(_palier(_t * 0.9 + _graine) * 0.16, _palier(_t * 0.7 + 5.0) * 0.06)
	var bouge := parle or pose == "parle" or pose == "discute"
	var voix := 0.0
	if bouge:
		voix = maxf(0.0, sin(_t * 11.0) * 0.6 + sin(_t * 17.3) * 0.5) * (1.0 if sin(_t * 1.3) > -0.5 else 0.0)
	_os.set_bone_pose_position(_rang.levre, _os.get_bone_rest(_rang.levre).origin + Vector3(0, -0.0065 * voix, 0))
	for i in 2:
		var k: String = "g" if i == 0 else "d"
		var s := -1.0 if i == 0 else 1.0
		_os.set_bone_pose_rotation(_rang["oeil_" + k], Quaternion(Vector3.UP, vif.x) * Quaternion(Vector3.RIGHT, vif.y))
		_os.set_bone_pose_rotation(_rang["paupiere_" + k], Quaternion(Vector3.RIGHT, 0.1 + 0.78 * ferme + vif.y * 0.6 + 0.12 * maxf(0.0, -humeur)))
		_os.set_bone_pose_rotation(_rang["sourcil_" + k], Quaternion(Vector3.BACK, s * (0.28 * maxf(0.0, -humeur) - 0.05 * maxf(0.0, humeur))))
		_os.set_bone_pose_position(_rang["sourcil_" + k], _os.get_bone_rest(_rang["sourcil_" + k]).origin + Vector3(-s * 0.002 * maxf(0.0, -humeur), 0.003 * maxf(0.0, humeur) - 0.003 * maxf(0.0, -humeur) + 0.0015 * voix, 0))
		_os.set_bone_pose_position(_rang["coin_" + k], _os.get_bone_rest(_rang["coin_" + k]).origin + Vector3(s * 0.0028 * maxf(0.0, humeur), 0.0055 * humeur - 0.001 * voix, -0.0015 * maxf(0.0, humeur)))
