extends Node
## Les images longues d'une vraie conduite, et qui les cause (outils : voir en bas) :
##   ville [secondes]            la ville à 48 km/h, de rue en rue, partie neuve, dès la première image
##   atelier [secondes]         à pied au garage, clients et salariés compris, enregistrements, puis trois nuits
##   pins | port | valcombe | montagne   de la ville à la région, à 100 km/h, puis tour sur place
## --qualite=0…3 ; --seuil=ms : images détaillées ; --dessin : dessine vraiment (très lent sans carte graphique).
## Avec une fenêtre, l'envoi des objets à la carte graphique s'y ajoute ; le dessin lui-même (de pre_draw à post_draw) est retiré.
## Une sonde est posée après chaque élément du jeu : le temps entre deux sondes est celui de l'élément.

const DESSIN := "dessin"
const HORLOGE := "/proc/thread-self/schedstat"      ## temps de calcul du fil (ns), attente, passages
const TRAJETS := {
	"pins": [Vector2(1.7, 200), Vector2(1.7, 420), Vector2(4.35, 700), Vector2(4.35, 1290), Vector2(-120, 1440)],
	"port": [Vector2(200, 1.7), Vector2(420, 1.7), Vector2(700, 430), Vector2(1500, 434), Vector2(1740, 430)],
	"valcombe": [Vector2(-200, -1.7), Vector2(-420, -1.7), Vector2(-800, 430), Vector2(-1420, 430)],
	"montagne": [Vector2(0, -200), Vector2(0, -420), Vector2(850, -350), Vector2(776, -900), Vector2(790, -1290)],
}


class Sonde extends Node:
	var nom := ""
	var banc: Node
	var physique := false

	func _process(_d: float) -> void:
		if not physique:
			banc.top(nom)

	func _physics_process(_d: float) -> void:
		if physique:
			banc.top("physique " + nom)


var jeu: Jeu
var parts := {}
var _dernier := 0
var _image := 0
var _calcul := false
var temps: Array[float] = []
var causes := {}               ## élément → [nombre d'images longues dont il est la plus grosse part, pire part (ms)]
var seuil := 25.0
var dessiner := false
var _notes: Array[String] = []


## Instant présent (µs). Avec une fenêtre et sans carte graphique, le dessin occupe tous les cœurs : on lit alors le temps de calcul du
## fil principal (Linux), que les autres fils ne gonflent pas ; précis à 4 ms près.
func _maintenant() -> int:
	if _calcul:                                  # rouvert à chaque lecture : sinon Godot rend la première valeur
		return FileAccess.open(HORLOGE, FileAccess.READ).get_line().get_slice(" ", 0).to_int() / 1000
	return Time.get_ticks_usec()


func top(nom: String) -> void:
	var t := _maintenant()
	parts[nom] = float(parts.get(nom, 0.0)) + (t - _dernier) / 1000.0
	_dernier = t


func _ready() -> void:
	_derouler.call_deferred()


func _derouler() -> void:
	var quoi := "ville"
	var duree := 300.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qualite="):
			Reglages.qualite = int(a.get_slice("=", 1))
		elif a == "--dessin":
			dessiner = true
		elif a.begins_with("--seuil="):
			seuil = float(a.get_slice("=", 1))
		elif a.is_valid_float():
			duree = float(a)
		elif not a.begins_with("--"):
			quoi = a
	Sauvegarde.fichier = "user://conduite_longue.json"
	seed(7)
	jeu = (load("res://scenes/jeu.tscn") as PackedScene).instantiate()
	jeu.reprendre_sauvegarde = false
	add_child(jeu)
	Interface.detournees = []               # aucun panneau n'arrête la conduite
	_poser_les_sondes()
	Partie.evenement.connect(func(nom: String, _d: Dictionary) -> void: _notes.append(nom))
	get_tree().process_frame.connect(_debut_image)
	RenderingServer.frame_pre_draw.connect(top.bind("appels différés"))
	RenderingServer.frame_post_draw.connect(top.bind(DESSIN))
	get_viewport().disable_3d = not dessiner
	_calcul = dessiner and DisplayServer.get_name() != "headless" and FileAccess.file_exists(HORLOGE)
	_dernier = _maintenant()
	if quoi == "atelier":
		await _atelier(duree)
	elif quoi == "ville":
		var x := [Monde.RX[0], Monde.RX[-1]]
		var z := [Monde.RZ[0], Monde.RZ[-1]]
		var pts: Array[Vector2] = []
		for tour in 12:                       # un rectangle différent à chaque tour
			var a: float = Monde.RX[tour % Monde.RX.size()]
			var b: float = Monde.RX[(tour + 1 + tour / 4) % Monde.RX.size()]
			var c: float = Monde.RZ[tour % Monde.RZ.size()]
			var d: float = Monde.RZ[(tour + 1) % Monde.RZ.size()]
			pts.append_array([Vector2(a, c), Vector2(b, c), Vector2(b, d), Vector2(a, d)] as Array[Vector2])
		await _rouler(pts, 48.0 / 3.6, duree)
	else:
		var pts: Array[Vector2] = []
		pts.assign(TRAJETS[quoi])
		await _rouler(pts, 100.0 / 3.6, 1e9)
		for i in 600:
			await get_tree().process_frame
	_bilan(quoi)
	Fermeture.quitter(get_tree(), 0)


func _poser_les_sondes() -> void:
	for ph: bool in [true, false]:
		var premiere := Sonde.new()
		premiere.nom = "avant (nœuds libérés à la fin de l'image précédente)" if ph else "suites d'attente"
		premiere.banc = self
		premiere.physique = ph
		jeu.add_child(premiere)
		jeu.move_child(premiere, 0)
	for ph: bool in [false, true]:
		for n: Node in jeu.get_children():
			if n is Sonde:
				continue
			var s := Sonde.new()
			s.nom = String(n.name)
			s.banc = self
			s.physique = ph
			jeu.add_child(s)
			jeu.move_child(s, n.get_index() + 1)


## Première chose de l'image : ferme le compte de la précédente.
func _debut_image() -> void:
	top("constructions par tranches")
	parts.erase(DESSIN)
	var total := 0.0
	for k: String in parts:
		total += parts[k]
	if _image > 3:
		temps.append(total)
		if total > seuil:
			var noms := parts.keys()
			noms.sort_custom(func(a: String, b: String) -> bool: return parts[a] > parts[b])
			var p: Array = causes.get_or_add(noms[0], [0, 0.0])
			p[0] += 1
			p[1] = maxf(p[1], parts[noms[0]])
			var reg := Regions.instance
			print("LONGUE %d (%.0f s) : %.0f ms : %s · %s · région en cours : %s · %s" % [_image, _image / 60.0, total, ", ".join(noms.slice(0, 3).map(func(k: String) -> String: return "%s %.0f" % [k, parts[k]])),
				Partie.heure_texte() if Partie.has_method("heure_texte") else "%.0f min" % Partie.minute, reg._en_cours.get("id", "aucune"), _notes])
	_notes.clear()
	parts.clear()
	_image += 1


func _rouler(pts: Array[Vector2], v: float, duree: float) -> void:
	var p := pts[0]
	var i := 1
	var cap := 0.0
	var pas := v / 60.0
	for k in int(minf(duree, 1e6) * 60.0):
		var reste := pas
		while i < pts.size() and p.distance_to(pts[i]) <= reste:
			reste -= p.distance_to(pts[i])
			p = pts[i]
			i += 1
		if i >= pts.size():
			return
		var d := (pts[i] - p).normalized()
		p += d * reste
		cap = lerp_angle(cap, atan2(d.x, d.y), 0.08)
		var droite := Vector2(-d.y, d.x) * 1.7
		var ph := jeu.voiture.physique
		ph.placer(p.x + droite.x, p.y + droite.y, cap)
		ph.u = v
		await get_tree().process_frame


func _atelier(duree: float) -> void:
	var a := jeu.atelier
	a.arrivees_automatiques = true
	jeu.descendre()
	var car := jeu.get_meta("carriere") as Carriere
	car.embaucher("ventoux")
	var c := (a.garages["garage1"] as GarageAtelier).comptoir.global_position
	for k in int(duree * 60.0):
		var t := k / 60.0
		jeu.pieton.placer(c + Vector3(sin(t * 0.5) * 6.0, 0, 2.0 + sin(t * 0.31) * 5.0), t * 0.4)
		if k % 1200 == 1199:
			_notes.append("ENREGISTREMENT")
			Sauvegarde.enregistrer_en_fond()
		if k % 1500 == 600 and PrechauffageVoitures.pret(jeu):      # comme en jeu : personne n'arrive avant que les modèles soient prêts
			_notes.append("CLIENT")
			a.deposer("garage1")
		await get_tree().process_frame
	for nuit in 3:
		while Partie.minute < 1380.0:
			_notes.append("HEURE SAUTÉE")
			Partie.minute += 60.0
			for i in 20:
				await get_tree().process_frame
		_notes.append("COUCHER")
		car.immo.dormir("appart")
		for i in 240:
			await get_tree().process_frame


func _bilan(quoi: String) -> void:
	var t := temps.duplicate()
	t.sort()
	print("BILAN %s qualité %d : %d images ; médiane %.1f ms, 99 %% sous %.1f, 99,9 %% sous %.1f, pire %.0f ; plus de 25 ms : %d, plus de 50 ms : %d" % [quoi, Reglages.qualite, t.size(), t[t.size() / 2], t[int(t.size() * 0.99)], t[int(t.size() * 0.999)], t[-1],
		t.filter(func(x: float) -> bool: return x > 25.0).size(), t.filter(func(x: float) -> bool: return x > 50.0).size()])
	var noms := causes.keys()
	noms.sort_custom(func(a: String, b: String) -> bool: return causes[a][0] > causes[b][0])
	for k: String in noms:
		print("  CAUSE %s : %d image(s), pire part %.0f ms" % [k, causes[k][0], causes[k][1]])
