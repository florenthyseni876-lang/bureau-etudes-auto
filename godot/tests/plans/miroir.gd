extends "res://tests/plans/regions.gd"
## Rétroviseur intérieur dessiné (MiroirDessine) : la vue du conducteur en ville, et une planche de gros plans depuis ses yeux
## (rue avec bus, patrouille gyrophares allumés, nationale, autoroute, dépassement par la gauche, garage), de jour et de nuit.

const VIGNETTE := Vector2i(640, 360)

var _planche: Image
var _case := 0


func plans() -> Dictionary:
	return {
		"miroir_jour": [15.0 * 60, _miroir.bind("jour")],
		"miroir_nuit": [22.0 * 60, _miroir.bind("nuit")],
	}


## Gros plan de la glace depuis les yeux du conducteur, ajouté à la planche.
func _gros_plan() -> void:
	var h := jeu.voiture.carrosserie.interieur as Habitacle
	var k := Camera3D.new()
	add_child(k)
	k.near = 0.02
	k.fov = 19
	k.global_position = h.global_transform * h.oeil_conducteur
	k.look_at(h.global_transform * h.miroir)
	k.current = true
	jeu.hud.visible = false
	await _attendre(16)
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.resize(VIGNETTE.x, VIGNETTE.y, Image.INTERPOLATE_LANCZOS)
	_planche.blit_rect(im, Rect2i(Vector2i.ZERO, VIGNETTE), Vector2i(_case % 2, _case / 2) * VIGNETTE)
	_case += 1
	jeu.hud.visible = true
	jeu.camera.current = true
	k.queue_free()


## Au volant à cet endroit, seul, en vue intérieure.
func _au_volant(p: Vector3, cap: float) -> void:
	if absf(p.x) > 290.0 or absf(p.z) > 290.0:
		await Regions.instance.preparer_autour(p.x, p.z, true)
	if not jeu.voiture_conduite:
		jeu.monter(jeu.voiture)
	jeu.voiture.placer(p, cap)
	jeu.camera.changer_mode("interieur")
	await _attendre(10)


func _miroir(moment: String) -> void:
	Interface.fermer_tout()
	_planche = Image.create(VIGNETTE.x * 2, VIGNETTE.y * 3, false, Image.FORMAT_RGB8)
	_case = 0
	var police := jeu.get_node("Police") as Police
	police.active = false
	police.auto = false
	var c := jeu.get_node("Circulation") as Circulation
	c.corps.finir()
	c.auto = false
	c.bus.impose = 0
	c.vider()
	c.imposer_densite(0, 0)
	c.set_process(false)
	var t := jeu.get_node("TraficRegions") as TraficRegions
	t.set_process(false)
	t.vider()
	# route, autoroute, dépassement : [où, cap, [recul, modèle, écart à droite]…]
	var est := PI * 0.5
	for cas: Array in [[Vector3(-430, 0, 2), -est, [[14.0, 0, 0.0], [34.0, t._legers, 0.0]]], [Vector3(300, 0, 437.85), est, [[16.0, t._legers, 0.0], [45.0, 2, -3.5]]], [Vector3(300, 0, 437.85), est, [[11.0, 0, -3.5], [30.0, t._legers, 0.0]]]]:
		await _au_volant(cas[0], cas[1])
		for r: Array in cas[2]:
			var w: Vector3 = Transform3D(Basis(Vector3.UP, cas[1]), cas[0]) * Vector3(-r[2], 0, -r[0])
			var v := t.poser(0, 0.0, 0.0, r[1])
			v.x = w.x
			v.z = w.z
			v.ry = cas[1]
		await _gros_plan()
		t.vider()
	var g := jeu.garage
	var n := g.W(0, 1) - g.W(0, 0)
	await _au_volant(g.W(g.portes_u[0], 5.0), atan2(n.x, n.z))
	await _gros_plan()
	await _au_volant(Vector3(20, 0, 3.2), est)
	var u := police.nouvelle(Vector2(6.0, 3.2), est, "patrouille")
	u.lumieres = true
	await _gros_plan()
	police.retirer(u)
	c.bus.impose = 1
	c.bus.poser(1, c.bus.lignes[1].projeter(Vector2(-4, 3.2), 3.0))
	c.poser_voiture(0, 1, -1, -14.0, 0.0)
	await _gros_plan()
	_planche.save_png("res://captures/miroir_planche_%s.png" % moment)
	await _attendre(10)
