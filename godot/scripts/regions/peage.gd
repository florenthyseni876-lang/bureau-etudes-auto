class_name Peage
extends Node3D
## Péage de l'A1 (js/45ra) : auvent, cabines, une barrière par file qui se lève à l'approche ; 3,40 € au passage en voiture.
## L'itinéraire gratuit est la RN4. Sans assez d'argent, on passe quand même : le ticket n'est pas prélevé.

const PRIX := 3.4
## Files : [x, sens de marche en z (1 : vers le sud), x de l'axe de la barrière, longueur du bras (signée)]
const FILES: Array = [[-4.35, 1.0, -5.5, 2.9], [-7.85, 1.0, -10.4, 3.7], [4.35, -1.0, 5.5, -2.9], [7.85, -1.0, 10.4, -3.7]]

var bras: Array[Node3D] = []
var _dernier := NAN


func _ready() -> void:
	var decor := Node3D.new()
	add_child(decor)
	var blanc := Outils3D.materiau(Color("dadad2"), 0.6)
	var gris := Outils3D.materiau(Color("9a9fa6"), 0.5, 0.4)
	var beton := Outils3D.materiau(Color("c8c8c0"), 0.9)
	var bleu := Outils3D.materiau(Color("1d3f7a"), 0.5)
	var verre := Outils3D.materiau(Color(0.12, 0.17, 0.21), 0.15, 0.3)
	Outils3D.boite(decor, Vector3(30, 0.6, 12), Vector3(0, 6.2, 0), blanc)
	Outils3D.boite(decor, Vector3(30.2, 0.35, 12.2), Vector3(0, 6.05, 0), bleu)
	var murs := Node3D.new()
	add_child(murs)
	for x: float in [-14.0, -6.1, 0.0, 6.1, 14.0]:
		Outils3D.boite(decor, Vector3(0.6, 6, 0.6), Vector3(x, 3, 0), gris)
	for x: float in [-14.0, 14.0]:
		Outils3D.poteau(murs, 0.7, 6.0, Vector3(x, 3, 0))
	for x: float in [-11.0, -6.1, 6.1, 11.0]:
		Outils3D.boite(decor, Vector3(1.3, 0.25, 8), Vector3(x, 0.125, 0), beton)
		Outils3D.boite(decor, Vector3(1.0, 1.1, 3), Vector3(x, 0.8, 0), blanc)
		Outils3D.boite(decor, Vector3(0.96, 1.0, 2.96), Vector3(x, 1.85, 0), verre)
		Outils3D.boite(decor, Vector3(1.1, 0.2, 3.2), Vector3(x, 2.45, 0), bleu)
		for s: float in [-1.0, 1.0]:
			Outils3D.boite(decor, Vector3(1.0, 0.9, 0.3), Vector3(x, 0.7, s * 3.7), Outils3D.materiau(Color(0.95, 0.75, 0.1), 0.6))
		Outils3D.mur(murs, Vector3(1.1, 2.4, 3.2), Vector3(x, 1.2, 0))
	var rouge := Outils3D.materiau(Color("c02a2a"), 0.5)
	var vert := Outils3D.materiau(Color(0.15, 0.9, 0.3), 0.4, 0.0, 2.0)
	for f: Array in FILES:
		var z := -float(f[1]) * 4.2
		var pivot := Node3D.new()
		pivot.position = Vector3(f[2], 1.0, z)
		add_child(pivot)
		Outils3D.boite(decor, Vector3(0.3, 1.1, 0.3), Vector3(f[2], 0.55, z), gris)
		var n := 6
		for i in n:
			Outils3D.boite(pivot, Vector3(absf(f[3]) / n, 0.1, 0.06), Vector3(float(f[3]) * (i + 0.5) / n, 0, 0), rouge if i % 2 == 0 else blanc)
		Outils3D.fusionner(pivot)
		bras.append(pivot)
		# flèche verte au-dessus de la file, du côté d'où l'on arrive
		Outils3D.boite(decor, Vector3(0.7, 0.7, 0.08), Vector3(f[0], 5.5, -float(f[1]) * 6.05), vert)
	Outils3D.fusionner(decor)
	for s: float in [-1.0, 1.0]:
		var e := Enseigne.creer(self, "PÉAGE", Partie.euros(PRIX), Color("1d3f7a"), Color.WHITE, 6.0, 1.7, true, 300.0)
		e.position = Vector3(0, 7.4, s * 6.1)
		e.rotation.y = 0.0 if s > 0.0 else PI
		var l := OmniLight3D.new()
		l.position = Vector3(s * 6.5, 5.4, 0)
		l.omni_range = 13.0
		l.light_energy = 1.1
		l.distance_fade_enabled = true
		l.distance_fade_begin = 90.0
		l.distance_fade_length = 20.0
		add_child(l)


func _process(delta: float) -> void:
	var jeu := Regions.instance.get_parent() as Jeu
	var v: Voiture = jeu.voiture_conduite if jeu and jeu.mode == "volant" else null
	var p := v.global_position - global_position if v else Vector3(INF, 0, INF)
	for i in FILES.size():
		var f: Array = FILES[i]
		var avance := p.z * float(f[1])   # < 0 : avant le péage dans le sens de la file
		var ouvre := v != null and absf(p.x - float(f[0])) < 2.4 and avance > -22.0 and avance < 6.0
		var cible := signf(f[3]) * PI * 0.47 if ouvre else 0.0
		bras[i].rotation.z = move_toward(bras[i].rotation.z, cible, delta * 2.6)
	if v == null or absf(p.x) > 14.0 or absf(p.z) > 60.0:
		_dernier = NAN
		return
	if not is_nan(_dernier) and _dernier * p.z < 0.0:
		payer()
	if p.z != 0.0:
		_dernier = p.z


func payer() -> void:
	if Partie.depenser(PRIX):
		Interface.notifier("Péage de l'A1 : %s. Pour ne rien payer : la route nationale, RN4." % Partie.euros(PRIX), "info")
		Partie.emettre("regions:peage", {"montant": PRIX})
	else:
		Interface.notifier("Pas assez d'argent pour le péage : on vous laisse passer cette fois. La RN4 est gratuite.", "attention")
