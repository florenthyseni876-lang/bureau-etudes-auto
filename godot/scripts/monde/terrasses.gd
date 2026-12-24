class_name TerrassesVille
extends RefCounted
## Terrasses des cafés et des restaurants : tables, chaises, jardinières et ardoise le long de la vitrine, entre la façade et
## le passage des piétons. Les objets rejoignent les détails fixes du mobilier (fusionnés : aucun appel de rendu de plus).
## Les places assises sont notées dans Mobilier.places, que Circulation remplit de gens (Habitues).

const RECUL := 1.45            ## axe des tables, depuis la façade (les piétons marchent à plus de 2,8 m)
const PAS_TABLES := 2.05
const ASSISE := 0.45

var _mob: Mobilier
var nombre := 0


func poser(mob: Mobilier) -> void:
	_mob = mob
	for c: Dictionary in mob.ville.batiments.devantures.poses:
		if String(c.nom) in Devantures.CAFES and _sur_rue(c.pos, c.n):
			_terrasse(c)


## La façade donne-t-elle sur un trottoir (et non sur le cœur d'un îlot) ?
func _sur_rue(p: Vector3, n: Vector3) -> bool:
	var v := p.z if absf(n.z) > 0.5 else p.x
	var axes: Array[float] = Monde.RZ if absf(n.z) > 0.5 else Monde.RX
	return _mob._pres(v, axes, 14.0)


func _terrasse(c: Dictionary) -> void:
	var n: Vector3 = c.n
	var droite := Vector3.UP.cross(n)
	var peinture := Monde.couleur(_info(String(c.nom))[1])
	var bois := Outils3D.materiau(Color(0.5, 0.33, 0.2), 0.7)
	var metal := Outils3D.materiau(Color(0.16, 0.17, 0.18), 0.5, 0.5)
	var toile := Outils3D.materiau(peinture.lightened(0.12), 0.75)
	var demi := float(c.l) * 0.5 - 1.0
	var u := -demi
	var posees := 0
	while u <= demi + 0.01:
		var centre: Vector3 = c.pos + droite * u + n * RECUL
		if absf(u - float(c.porte)) < 1.5 or not _mob._libre(centre.x, centre.z, 0.75):
			u += 0.35
			continue
		_table(centre, n, bois, metal, toile)
		posees += 1
		u += PAS_TABLES
	if posees == 0:
		return
	nombre += 1
	# jardinières aux deux bouts, ardoise du menu près de la porte
	var terre := Outils3D.materiau(peinture.darkened(0.25), 0.8)
	var buis := Outils3D.materiau(Color(0.16, 0.34, 0.14), 0.9)
	for s: float in [-1.0, 1.0]:
		var j: Vector3 = c.pos + droite * s * (float(c.l) * 0.5 - 0.12) + n * RECUL
		if absf(s * float(c.l) * 0.5 - float(c.porte)) < 1.2 or not _mob._libre(j.x, j.z, 0.5):
			continue
		var b := Node3D.new()
		b.position = j + Vector3(0, Ville.HAUTEUR_TROTTOIR, 0)
		b.rotation.y = atan2(n.x, n.z)
		_mob._fixe.add_child(b)
		Outils3D.boite(b, Vector3(0.32, 0.46, 1.5), Vector3(0, 0.23, 0), terre)
		for k in 5:
			Outils3D.boite(b, Vector3(0.36, 0.34 + 0.07 * (k % 2), 0.33), Vector3(0.02 * (k % 3 - 1), 0.62, (k - 2) * 0.29), buis)
		Outils3D.poteau(_mob._murs, 0.22, 1.0, b.position + Vector3(0, 0.5, 0))
	var a := Node3D.new()
	a.position = c.pos + droite * (float(c.porte) + (0.95 if float(c.porte) <= 0.0 else -0.95)) + n * 0.75 + Vector3(0, Ville.HAUTEUR_TROTTOIR, 0)
	a.rotation.y = atan2(n.x, n.z)
	_mob._fixe.add_child(a)
	for s: float in [-1.0, 1.0]:
		var volet := Node3D.new()
		volet.position = Vector3(0, 0.46, s * 0.13)
		volet.rotation.x = -s * 0.22
		a.add_child(volet)
		Outils3D.boite(volet, Vector3(0.56, 0.95, 0.03), Vector3.ZERO, bois)
		Outils3D.boite(volet, Vector3(0.46, 0.76, 0.03), Vector3(0, 0.04, s * 0.012), Outils3D.materiau(Color(0.07, 0.09, 0.09), 0.9))
		for k in 4:         # lignes à la craie
			Outils3D.boite(volet, Vector3(0.3 - 0.05 * (k % 3), 0.025, 0.004), Vector3(0, 0.28 - k * 0.14, s * 0.028), Outils3D.materiau(Color(0.85, 0.85, 0.8), 0.9))


func _table(centre: Vector3, n: Vector3, bois: Material, metal: Material, toile: Material) -> void:
	var t := Node3D.new()
	t.position = centre + Vector3(0, Ville.HAUTEUR_TROTTOIR, 0)
	t.rotation.y = atan2(n.x, n.z)
	_mob._fixe.add_child(t)
	Outils3D.cylindre(t, 0.31, 0.035, Vector3(0, 0.73, 0), bois, 12)
	Outils3D.cylindre(t, 0.025, 0.7, Vector3(0, 0.36, 0), metal, 6)
	Outils3D.cylindre(t, 0.2, 0.025, Vector3(0, 0.02, 0), metal, 10)
	# tasses et verre
	var blanc := Outils3D.materiau(Color(0.92, 0.91, 0.88), 0.35)
	for s: float in [-1.0, 1.0]:
		Outils3D.cylindre(t, 0.055, 0.008, Vector3(s * 0.17, 0.752, 0.05), blanc, 8)
		Outils3D.cylindre(t, 0.032, 0.06, Vector3(s * 0.17, 0.785, 0.05), blanc, 8)
		# chaise tournée vers la table
		var ch := Node3D.new()
		ch.position = Vector3(s * 0.66, 0, 0)
		ch.rotation.y = -s * PI * 0.5
		t.add_child(ch)
		Outils3D.boite(ch, Vector3(0.42, 0.035, 0.42), Vector3(0, ASSISE, 0), toile)
		Outils3D.boite(ch, Vector3(0.42, 0.3, 0.03), Vector3(0, 0.75, -0.21), toile)
		for x: float in [-0.19, 0.19]:
			Outils3D.boite(ch, Vector3(0.025, 0.9, 0.025), Vector3(x, 0.45, -0.2), metal)
			Outils3D.boite(ch, Vector3(0.025, 0.45, 0.025), Vector3(x, 0.225, 0.19), metal)
		_mob.ajouter_place(ch.global_transform * Vector3(0, 0, -0.02), ch.global_rotation.y, "terrasse", ASSISE + 0.02)
	Outils3D.poteau(_mob._murs, 0.75, 0.9, t.position + Vector3(0, 0.45, 0))


func _info(nom: String) -> Array:
	for i: Array in Devantures.COMMERCES:
		if i[0] == nom:
			return i
	return Devantures.COMMERCES[0]
