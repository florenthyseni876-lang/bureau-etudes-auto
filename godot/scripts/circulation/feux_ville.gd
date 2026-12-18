class_name FeuxVille
extends RefCounted
## Feux tricolores de la ville (js/53 : readSig), tous synchronisés sur un cycle de 48 s :
##   rues est-ouest (o = 0) : vert 0-20 s, orange 20-23 s, rouge 23-48 s ;
##   rues nord-sud  (o = 1) : rouge 0-26 s, vert 26-44 s, orange 44-48 s (3 s de rouge intégral à chaque changement).
## Un piéton traverse une rue quand ses voitures ont le rouge, dans les 9 s qui suivent le passage au rouge.

const VERT := 0
const ORANGE := 1
const ROUGE := 2
const CYCLE := 48.0

var horloge := 0.0
var etats: Array[int] = [VERT, ROUGE]
var _rouge_depuis: Array[float] = [0.0, 0.0]
var _temps := 0.0


func avancer(dt: float) -> void:
	_temps += dt
	horloge = fmod(horloge + dt, CYCLE)
	var c := horloge
	var a := VERT if c < 20.0 else (ORANGE if c < 23.0 else ROUGE)
	var b := ROUGE if c < 26.0 else (VERT if c < 44.0 else ORANGE)
	for k in 2:
		var e := a if k == 0 else b
		if e == ROUGE and etats[k] != ROUGE:
			_rouge_depuis[k] = _temps
		etats[k] = e


## État du feu pour les voitures d'une rue (o = 0 est-ouest, 1 nord-sud).
func etat(o: int) -> int:
	return etats[o]


## Un piéton peut-il traverser une rue d'orientation o (ses voitures ont le rouge depuis moins de 9 s) ?
func traversee_ok(o: int) -> bool:
	return etats[o] == ROUGE and _temps - _rouge_depuis[o] < 9.0
