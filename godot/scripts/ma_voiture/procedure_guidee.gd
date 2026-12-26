class_name ProcedureGuidee
extends RefCounted
## Procédure de dépannage (js/63, PROCS) : une liste de gestes mélangés à faire dans le bon ordre. Se tromper ne casse rien :
## le jeu explique pourquoi l'ordre compte.

## `ordre` : ordre d'affichage (fixe) ; `etapes` : [geste, minutes] dans l'ordre à respecter.
const PROCS := {
	"cables": {"nom": "Démarrage aux câbles", "besoin": ["cables"], "ordre": [5, 2, 0, 6, 3, 1, 7, 4], "etapes": [
		["Rapprocher les voitures et ouvrir les deux capots", 3], ["Pince rouge sur la borne + de la batterie à plat", 1],
		["Pince rouge sur la borne + de votre batterie", 1], ["Pince noire sur la borne − de votre batterie", 1],
		["Pince noire sur une masse (métal nu) de la voiture en panne, loin de la batterie", 1], ["Démarrer votre moteur et le laisser charger deux minutes", 3],
		["Faire démarrer la voiture en panne", 1], ["Débrancher les pinces dans l’ordre inverse, puis refermer les capots", 2]],
		"faux": "Pas dans cet ordre ! Règle de sécurité : rouge sur le + de la voiture à plat, rouge sur le + de la bonne, noir sur le − de la bonne, et la dernière pince noire sur une masse (métal nu) loin de la batterie (une étincelle près d’une batterie est dangereuse)."},
	"roue": {"nom": "Changer une roue", "besoin": ["roue", "cric"], "ordre": [3, 0, 5, 2, 4, 1], "etapes": [
		["Desserrer les écrous d’un demi-tour, roue encore au sol", 2], ["Lever la voiture avec le cric", 3], ["Dévisser les écrous et déposer la roue crevée", 3],
		["Poser la roue de secours et visser les écrous à la main", 3], ["Redescendre la voiture et retirer le cric", 2], ["Serrer les écrous en croix", 2]],
		"faux": "Pas dans cet ordre ! On desserre les écrous AVANT de lever (sinon la roue tourne), on ne serre à fond qu’une fois la voiture au sol, en croix."},
	"bidon": {"nom": "Remettre du carburant", "besoin": ["bidon"], "ordre": [2, 0, 3, 1], "etapes": [
		["Ouvrir la trappe à carburant", 1], ["Verser les 5 L du bidon avec l’entonnoir", 2], ["Refermer la trappe et le bidon", 1],
		["Tourner la clé deux fois pour amorcer la pompe (faire venir l’essence), puis démarrer", 2]],
		"faux": "Pas dans cet ordre : trappe ouverte, on verse, on referme, puis on amorce la pompe avant de démarrer."},
}

var id := ""
var faits := 0
var fautes := 0
var fin: Callable
var effet: Callable        ## Callable(i) : le geste i vient d'être fait (visuels)
var refus: Callable        ## Callable() → raison qui empêche de commencer (voiture trop loin), ou ""
var arret: Callable        ## Callable() : le joueur s'arrête avant la fin
var ma: MaVoiture


static func lancer(p_ma: MaVoiture, p_id: String, p_fin: Callable) -> ProcedureGuidee:
	var q := ProcedureGuidee.new()
	q.ma = p_ma
	q.id = p_id
	q.fin = p_fin
	q.montrer()
	return q


func manque() -> Array:
	return (PROCS[id].besoin as Array).filter(func(o: String) -> bool: return ma.outil(o) < 1 or (o == "bidon" and faits < 2 and ma.conso("carb") < 1))


## Fait le geste numéro i ; {ok, msg, fini}.
func geste(i: int) -> Dictionary:
	var pr: Dictionary = PROCS[id]
	if not manque().is_empty():
		return {"ok": false, "msg": "Il manque du matériel dans le coffre.", "fini": false}
	if i < faits:
		return {"ok": false, "msg": "C’est déjà fait.", "fini": false}
	if faits == 0 and refus.is_valid() and str(refus.call()) != "":
		return {"ok": false, "msg": str(refus.call()), "fini": false}
	if i != faits:
		fautes += 1
		ma.jeu.atelier.avancer_minutes(3)
		return {"ok": false, "msg": pr.faux, "fini": false}
	faits += 1
	ma.jeu.atelier.avancer_minutes(int(pr.etapes[i][1]))
	if id == "bidon" and i == 1:
		ma.prendre("conso", "carb")
	if effet.is_valid():
		effet.call(i)
	var fini := faits >= (pr.etapes as Array).size()
	if fini:
		fin.call()
	return {"ok": true, "msg": "Bien.", "fini": fini}


func montrer(message: String = "") -> void:
	var pr: Dictionary = PROCS[id]
	var p := Panneau.creer(pr.nom, "%d geste%s sur %d · dans le bon ordre" % [faits, "s" if faits > 1 else "", pr.etapes.size()], 760.0)
	var c := p.corps()
	if message != "":
		p.texte(c, "[color=#ffd466]%s[/color]" % message)
	var m := manque()
	if not m.is_empty():
		p.texte(c, "[color=#ff8a4a]Il vous manque dans le coffre : %s.[/color]" % ", ".join(m.map(func(o: String) -> String: return "un bidon plein" if o == "bidon" else str(MaVoiture.OUTILS[o].nom))))
	elif faits == 0 and refus.is_valid() and str(refus.call()) != "":
		p.texte(c, "[color=#ff8a4a]%s[/color]" % refus.call())
	for i: int in pr.ordre:
		var b := Button.new()
		b.text = ("✓ " if i < faits else "") + str(pr.etapes[i][0])
		b.disabled = i < faits or not m.is_empty()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 42
		b.pressed.connect(func() -> void:
			var r := geste(i)
			p.fermer()
			if not r.fini:
				montrer(r.msg))
		c.add_child(b)
	p.bouton_pied("Arrêter", func() -> void:
		p.fermer()
		if arret.is_valid():
			arret.call())
	Interface.ouvrir(p)
