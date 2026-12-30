class_name SommeilADeux
extends RefCounted
## Dormir à deux (js/56 : MW.sleep, swCheck) : la nuit ne passe que si les deux joueurs vont se coucher. L'hôte décide quand
## les deux sont d'accord ; il passe la nuit chez lui, et l'heure de l'invité suit. Sans l'autre au bout de 90 s, on se relève.

const PATIENCE := 90.0

var session: PartieADeux
var moi := false                    ## je suis couché et j'attends
var ami := false                    ## l'autre attend
var _faire := Callable()            ## hôte : passer la nuit
var _t := 0.0


func commencer(s: PartieADeux) -> void:
	finir()
	session = s


func finir() -> void:
	moi = false
	ami = false
	_faire = Callable()
	session = null                  # les deux se tiennent l'un l'autre : on rompt le cycle


## Je me couche. `faire` (hôte) : ce qui passe la nuit, appelé quand l'autre dort aussi.
func vouloir(faire := Callable()) -> void:
	if not Immobilier.fait_nuit():
		Interface.notifier("Il est trop tôt pour dormir : revenez à partir de 19 h.", "attention")
		return
	if moi:
		Interface.notifier("Vous attendez déjà %s pour dormir." % session.ami, "info")
		return
	moi = true
	_faire = faire
	_t = PATIENCE
	session.envoyer("dodo", {"oui": true})
	if not ami:
		Interface.notifier("En attente de %s : la nuit ne passe que si vous dormez tous les deux." % session.ami, "info")
	_verifier()


func message(m: Dictionary) -> void:
	if m.m == "nuit":
		moi = false
		ami = false
		Partie.emettre("immobilier:nuit", {})
		var car := session.jeu.get_meta("carriere") as Carriere
		var bilan := BilanJournee.texte(car)
		BilanJournee.recommencer(car, true)
		PanneauxImmo.nuit_noire(car, func() -> void:
			Interface.notifier("Une bonne nuit de sommeil.", "bien")
			if bilan != "":
				Interface.notifier(bilan, "info"))
		return
	if m.oui and not ami and not moi:
		Interface.notifier("%s veut dormir. Allez dormir aussi (studio) : la nuit ne passe qu'à deux." % session.ami, "info")
	ami = m.oui
	_verifier()


func _verifier() -> void:
	if not (session.hote() and moi and ami and Immobilier.fait_nuit()):
		return
	var f := _faire
	moi = false
	ami = false
	_faire = Callable()
	session.envoyer("nuit")
	if f.is_valid():
		f.call()


func avancer(delta: float) -> void:
	if not moi:
		return
	_t -= delta
	if _t <= 0.0:
		moi = false
		_faire = Callable()
		session.envoyer("dodo", {"oui": false})
		Interface.notifier("%s ne dort pas : vous vous relevez." % session.ami, "info")
