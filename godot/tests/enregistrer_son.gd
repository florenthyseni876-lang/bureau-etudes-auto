extends SceneTree
## Enregistre le son moteur synthétisé dans godot/captures/son_moteur.wav, sans carte son, pour l'écouter :
## ralenti, coup d'accélérateur, accélération pied au plancher sur les rapports (régimes de la vraie boîte), klaxon.
##   godot --headless --path godot --script res://tests/enregistrer_son.gd

const FICHE := preload("res://scripts/vehicule/fiche_compacte.gd")


func _init() -> void:
	var son := SonMoteur.new()
	var p := PhysiqueVoiture.creer(FICHE.FICHE)
	p.placer(0, 0, 0)
	var echantillons := PackedVector2Array()
	var pas_t := 1.0 / 60.0
	var t := 0.0
	son.actif = true
	while t < 16.0:
		var gaz := 0.0
		if t > 1.5 and t < 2.0:
			gaz = 0.8                     # coup d'accélérateur à l'arrêt
		elif t >= 3.0 and t < 13.0:
			gaz = 1.0                     # accélération pied au plancher
		elif t >= 13.0:
			gaz = -0.6                    # freinage
		p.pas({"gaz": gaz, "volant": 0.0}, pas_t)
		son.rpm = p.gmp.rpm
		son.charge = clampf(gaz, 0.0, 1.0)
		son.vitesse = absf(p.u)
		son.limiteur = p.gmp.rpm > p.gmp.rouge * 0.995
		son.klaxon = t > 14.8 and t < 15.4
		echantillons.append_array(son.generer(int(SonMoteur.FREQ * pas_t)))
		t += pas_t
	var octets := PackedByteArray()
	octets.resize(echantillons.size() * 2)
	for i in echantillons.size():
		octets.encode_s16(i * 2, int(clampf(echantillons[i].x, -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SonMoteur.FREQ)
	wav.stereo = false
	wav.data = octets
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://captures"))
	wav.save_to_wav(ProjectSettings.globalize_path("res://captures/son_moteur.wav"))
	print("Son enregistré : captures/son_moteur.wav (%.0f s)" % t)
	son.free()
	quit(0)
