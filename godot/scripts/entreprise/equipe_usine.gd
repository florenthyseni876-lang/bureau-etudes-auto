class_name EquipeUsine
extends Node3D
## L'équipe au travail d'une usine : monteurs le long de la chaîne, tourneur, conducteur de ligne, dessinateurs, cariste. Une personne
## est posée à la fois, pour ne pas alourdir l'entrée ; la nuit, une équipe réduite reste. Décor : aucune collision. Le nœud est un
## enfant de la salle et disparaît avec elle.
##
## `gens` : {perso, ici, vers, poses, porteur}, repère de la salle ; `porteur` : nœud mobile qui emmène la personne (chariot élévateur).

const PRES := 2.4                ## on regarde le visiteur à moins de cette distance (m)

var jeu: Jeu
var gens: Array[Dictionary] = []
var _a_poser: Array[Dictionary] = []
var _t := 0.0


## `postes` : [x, z, regard x, regard z, poses, tenue, (hauteur, porteur)].
func employer(id: String, postes: Array) -> void:
	var jour := Partie.minute >= 6 * 60 and Partie.minute < 21 * 60
	for i in postes.size():
		if not jour and i % 3 != 0:
			continue
		var p: Array = postes[i]
		_a_poser.append({"cle": "usine|%s|%d" % [id, i], "ici": Vector3(p[0], p[6] if p.size() > 6 else 0.0, p[1]), "vers": Vector3(p[2], 0, p[3]), "poses": p[4], "tenue": p[5],
			"porteur": p[7] if p.size() > 7 else null, "maison": 0xc86a1a if id == "usine1" else 0x1a4a8a, "phase": i * 3.7})


func complet() -> bool:
	return _a_poser.is_empty()


func _poser_un() -> void:
	var d: Dictionary = _a_poser.pop_front()
	var p := Personnage.new()
	var ap := ApparencePersonnage.de(d.cle)
	ap.work = d.maison
	if d.tenue == "ville":
		ap.habit = "chemise"
	p.habiller(ap, d.tenue)
	(d.porteur if d.porteur else self as Node3D).add_child(p)
	p.position = d.ici
	p.pose = d.poses[0]
	var v: Vector3 = (d.vers - d.ici) * Vector3(1, 0, 1)
	p.rotation.y = atan2(v.x, v.z)
	d.perso = p
	gens.append(d)


func _process(delta: float) -> void:
	_t += delta
	if not _a_poser.is_empty() and Engine.get_process_frames() % 3 == 0:
		_poser_un()
	var q := jeu.pieton.global_position
	for d in gens:
		var p: Personnage = d.perso
		if d.porteur:
			p.regard = p.global_position + (d.porteur as Node3D).global_basis.z * 5.0
			continue
		var pres: bool = p.global_position.distance_to(q) < PRES and not "assis" in d.poses
		p.regard = q if pres else to_global(d.vers)
		p.pose = "discute" if pres else str(d.poses[int((_t + float(d.phase)) / 7.0) % (d.poses as Array).size()])
