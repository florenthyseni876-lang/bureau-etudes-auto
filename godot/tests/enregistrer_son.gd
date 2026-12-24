extends SceneTree
## Enregistre les sons synthétisés dans godot/captures/, sans carte son, pour les écouter :
##   son_moteur.wav        compacte essence : ralenti, coup d'accélérateur, pied au plancher sur les rapports, klaxon ;
##   son_diesel.wav        même scénario, Noroît VII 1.6 diesel du catalogue (claquement, filtre fermé) ;
##   son_electrique.wav    Éva (sifflement de l'onduleur qui suit la vitesse) ;
##   son_pannes.wav        compacte en mode dégradé : huile (ratés), surchauffe (vapeur), crevaison (pneu qui bat).
##   godot --headless --path godot --script res://tests/enregistrer_son.gd

const FICHE := preload("res://scripts/vehicule/fiche_compacte.gd")
## Copie de Voiture.PANNES (le script Voiture dépend des autoloads, absents en mode --script).
const PANNES := {"huile": {"eng": 0.4, "vm": 50.0}, "surchauffe": {"eng": 0.5, "vm": 60.0}, "crevaison": {"eng": 1.0, "vm": 40.0, "grip": 0.8}}


func _init() -> void:
	var cat = load("res://scripts/noyau/catalogues.gd").new()
	_enregistrer("son_moteur", FICHE.FICHE, "")
	_enregistrer("son_diesel", cat.fiche_physique("golf7"), "")
	_enregistrer("son_electrique", cat.fiche_physique("zoe"), "")
	var pannes := PackedVector2Array()
	for cause: String in ["huile", "surchauffe", "crevaison"]:
		pannes.append_array(_scenario(FICHE.FICHE, cause, 7.0))
	_ecrire("son_pannes", pannes)
	cat.free()
	quit(0)


func _enregistrer(nom: String, fiche: Dictionary, panne: String) -> void:
	_ecrire(nom, _scenario(fiche, panne, 16.0))


func _scenario(fiche: Dictionary, panne: String, duree: float) -> PackedVector2Array:
	var son := SonMoteur.new()
	var r := {}
	if panne != "":
		var d: Dictionary = PANNES[panne].duplicate()
		d.vm = float(d.vm) / 3.6
		r.degrade = d
	var p := PhysiqueVoiture.creer(fiche, r)
	son.regler_moteur(p.gmp, fiche)
	son.panne = panne
	p.placer(0, 0, 0)
	var echantillons := PackedVector2Array()
	var pas_t := 1.0 / 60.0
	var t := 0.0
	son.actif = true
	var fin := duree - 3.0
	while t < duree:
		var gaz := 0.0
		if t > 1.5 and t < 2.0:
			gaz = 0.8                     # coup d'accélérateur à l'arrêt
		elif t >= 3.0 and t < fin:
			gaz = 1.0                     # accélération pied au plancher
		elif t >= fin:
			gaz = -0.6                    # freinage
		p.pas({"gaz": gaz, "volant": 0.0}, pas_t)
		son.rpm = p.gmp.rpm
		son.charge = clampf(gaz, 0.0, 1.0)
		son.vitesse = absf(p.u)
		son.limiteur = not p.gmp.ev and p.gmp.rpm > p.gmp.rouge * 0.985 and gaz > 0.5
		son.passage = p.gmp.en_passage > 0.0
		son.klaxon = panne == "" and t > duree - 1.2 and t < duree - 0.6
		echantillons.append_array(son.generer(int(SonMoteur.FREQ * pas_t)))
		t += pas_t
	son.free()
	return echantillons


func _ecrire(nom: String, echantillons: PackedVector2Array) -> void:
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
	wav.save_to_wav(ProjectSettings.globalize_path("res://captures/%s.wav" % nom))
	print("Son enregistré : captures/%s.wav (%.0f s)" % [nom, echantillons.size() / SonMoteur.FREQ])
