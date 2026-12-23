class_name SonEssaiBE
extends AudioStreamPlayer
## Son du moteur en conception, calculé en direct, au banc comme sur la piste d'essai. `regler` à chaque image ; se tait tout seul quand
## l'écran se ferme.

const DEBIT := 22050.0

var muet := false
var _synthe: SonMoteur            ## fabrique le son sans être dans la scène
var _lecture: AudioStreamGeneratorPlayback


func _init(moteur: MoteurBE) -> void:
	_synthe = SonMoteur.new()
	_synthe.actif = false
	_synthe.carburant = "diesel" if moteur.dz else "essence"
	_synthe.cylindres = int(maxf(2.0, moteur.rot * 2.0 if moteur.rot > 0.0 else moteur.n))
	_synthe.sport = {"free": 1.0, "sport": 0.7, "valve": 0.6}.get(moteur.S.muffler, 0.0)
	stream = FluxGenere.obtenir(DEBIT, 0.12)
	volume_db = -8.0


func _exit_tree() -> void:
	_lecture = null


func _notification(quoi: int) -> void:
	if quoi == NOTIFICATION_PREDELETE and is_instance_valid(_synthe):
		_synthe.free()


func regler(tourne: bool, rpm: float, charge: float, limiteur := false, rate := false) -> void:
	if not is_inside_tree():
		return
	if _lecture == null:
		play()
		_lecture = get_stream_playback()
	if _lecture == null:
		return
	_synthe.actif = tourne and not muet
	_synthe.rpm = rpm
	_synthe.charge = charge
	_synthe.limiteur = limiteur
	_synthe.panne = "batterie" if rate else ""
	var k := _lecture.get_frames_available()
	if k > 0:
		_lecture.push_buffer(_synthe.generer(k))
