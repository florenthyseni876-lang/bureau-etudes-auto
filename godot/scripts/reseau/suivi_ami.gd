class_name SuiviAmi
extends RefCounted
## Lisse les positions reçues de l'autre joueur : on le montre avec un petit retard (RETARD), entre deux positions connues, donc
## sans à-coups même si les messages arrivent en paquets ou si l'un se perd. S'il en manque, on prolonge sa trajectoire un
## court instant, puis il s'arrête. Aucun nœud : testable seul.

const RETARD := 0.12                ## s, un peu plus de deux envois
const PROLONGE := 0.25              ## s
const SAUT := 30.0                  ## m : au-delà, il s'est téléporté, on ne le fait pas glisser (js/56)
const VITE_A_PIED := 15.0           ## m/s : plus vite que ça, il a été replacé d'un coup ; on n'en déduit pas une vitesse
const VITE_AU_VOLANT := 130.0
const ANGLES := ["c", "vc"]
const PIETON := ["x", "y", "z"]
const VOITURE := ["vx", "vz"]
const AUTRES := ["vu", "vb", "vg", "vr"]

var _etats: Array[Dictionary] = []
var _decalage := INF                ## notre horloge − la sienne, au plus juste


## `e` : message « pos » ; `maintenant` : notre horloge (s).
func ajouter(e: Dictionary, maintenant: float) -> void:
	var t := float(e.t) / 1000.0
	if not _etats.is_empty():
		if absf(t - float(_etats[-1].ts)) > 5.0:
			_etats.clear()              # longue coupure : on repart de zéro
			_decalage = INF
		elif t <= float(_etats[-1].ts):
			return                      # arrivé en retard, déjà dépassé
	e = e.duplicate()
	e.ts = t
	# le message le plus rapide donne le vrai décalage ; il remonte doucement si le trajet s'allonge
	_decalage = minf(_decalage + 0.0005, maintenant - t)
	_etats.append(e)
	if _etats.size() > 20:
		_etats.pop_front()


## État à montrer à l'instant `maintenant` ({} si rien n'est encore arrivé).
func a(maintenant: float) -> Dictionary:
	if _etats.is_empty():
		return {}
	var t := maintenant - _decalage - RETARD
	var n := _etats.size()
	if n == 1 or t <= float(_etats[0].ts):
		return _etats[0]
	for i in range(n - 1, 0, -1):
		var p := _etats[i - 1]
		if t >= float(p.ts):
			var s := _etats[i]
			var k := (minf(t, float(s.ts) + PROLONGE) - float(p.ts)) / (float(s.ts) - float(p.ts))
			return _entre(p, s, k)
	return _etats[0]


static func _entre(p: Dictionary, s: Dictionary, k: float) -> Dictionary:
	var e := s.duplicate()
	var k1 := minf(k, 1.0)
	for groupe: Array in [PIETON, VOITURE]:
		var d := 0.0
		for c: String in groupe:
			d = maxf(d, absf(float(s[c]) - float(p[c])))
		var vite := VITE_AU_VOLANT if s.vo and p.vo else VITE_A_PIED
		if d < SAUT and d <= vite * (float(s.ts) - float(p.ts)):
			for c: String in groupe:
				e[c] = lerpf(p[c], s[c], k)
	for c: String in ANGLES:
		e[c] = lerp_angle(p[c], s[c], k1)
	for c: String in AUTRES:
		e[c] = lerpf(p[c], s[c], k1)
	return e
