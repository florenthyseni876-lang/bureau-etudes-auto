class_name LigneTouches
extends RefCounted
## La ligne des touches, en bas de l'écran (clavier). Entière au début ; quand le joueur s'est servi des touches essentielles, trois au plus :
## celles qui servent à l'instant, puis celles qu'il n'a jamais essayées, et toujours le menu. Ce qu'il sait est gardé avec les réglages
## (`Reglages.touches_sues`) ; `Reglages.touches_toutes` : la ligne reste entière. La manette garde la sienne (Jeu).

const LOIN := 60.0                 ## m : au-delà, courir et la carte servent
const TOUCHES := {
	"pieton": [["marcher", ["avancer", "gauche", "reculer", "droite"]], ["courir", ["courir"]], ["se baisser", ["accroupir"]], ["regarder", []], ["agir", ["interagir"]],
		["monter", ["voiture"]], ["carte", ["carte"]], ["carnet", ["carnet"]]],
	"volant": [["conduire", ["avancer", "gauche", "reculer", "droite"]], ["rapports", ["rapport_plus", "rapport_moins"]], ["frein à main", ["frein_main"]], ["vue", ["vue"]],
		["descendre", ["voiture"]], ["klaxon", ["klaxon"]], ["pleins phares", ["pleins_phares"]], ["carte", ["carte"]], ["carnet", ["carnet"]]]}
const ESSENTIELLES := {"pieton": ["marcher", "agir", "monter"], "volant": ["conduire", "descendre"]}


static func _sue(mode: String, nom: String) -> bool:
	return Reglages.touches_sues.has(mode + ":" + nom)


static func apprendre(mode: String, nom: String) -> void:
	if not _sue(mode, nom):
		Reglages.modifier("touches_sues", Reglages.touches_sues + PackedStringArray([mode + ":" + nom]))


static var _avant := ""


## À chaque image de jeu : les touches dont le joueur vient de se servir. Monter et descendre comptent quand le mode a changé.
static func noter(mode: String) -> void:
	if mode != _avant:
		if Input.is_action_just_pressed("voiture") and _avant != "":
			apprendre(_avant, "monter" if _avant == "pieton" else "descendre")
		_avant = mode
	for t: Array in TOUCHES.get(mode, []):
		if t[1] != ["voiture"] and (t[1] as Array).any(func(a: String) -> bool: return Input.is_action_just_pressed(a)):
			apprendre(mode, t[0])


static func _dire(t: Array) -> String:
	if t[0] == "regarder":
		return "souris : regarder"
	return "%s : %s" % [(" / " if t[0] == "rapports" else " ").join((t[1] as Array).map(Reglages.nom_touche)), t[0]]


static func texte(jeu: Jeu) -> String:
	var mode := "volant" if jeu.mode == "volant" else "pieton"
	var l: Array = (TOUCHES[mode] as Array).filter(func(t: Array) -> bool: 
		return (t[0] != "rapports" or Reglages.boite_manuelle) and (t[0] != "pleins phares" or jeu.voiture_conduite and jeu.voiture_conduite.phares_allumes))
	if not Reglages.touches_toutes and (ESSENTIELLES[mode] as Array).all(func(n: String) -> bool: return _sue(mode, n)):
		var ici := _utiles(jeu, mode)
		var tri := l.filter(func(t: Array) -> bool: return t[0] in ici)
		tri.append_array(l.filter(func(t: Array) -> bool: return not t[0] in ici and t[0] != "regarder" and not _sue(mode, t[0])))
		l = tri.slice(0, 2)
	return " · ".join(l.map(_dire) + ["Échap : menu"])


## Les touches qui servent à cet instant ; agir, monter et descendre sont déjà dits au milieu de l'écran quand ils servent.
static func _utiles(jeu: Jeu, mode: String) -> Array[String]:
	var l: Array[String] = []
	var ou := jeu.voiture_conduite.global_position if mode == "volant" and jeu.voiture_conduite else jeu.pieton.global_position
	if mode == "volant":
		if Reglages.boite_manuelle:
			l.append("rapports")
		if jeu.voiture_conduite and jeu.voiture_conduite.phares_allumes and not jeu.voiture_conduite.pleins_phares and not _sue(mode, "pleins phares"):
			l.append("pleins phares")
		if jeu.voiture_conduite and jeu.voiture_conduite.vitesse_kmh() < 6.0:
			l.append("descendre")
	elif jeu.atelier and jeu.atelier.ordres.any(func(o: Dictionary) -> bool:
		var v := jeu.atelier.voiture_de(o)
		return v != null and v.global_position.distance_to(ou) < 5.0 and jeu.atelier.leve(o)):
		l.append("se baisser")
	if is_instance_valid(Carte.instance) and Carte.instance.guide.visible and Carte.instance.mini.repere.distance_to(Vector2(ou.x, ou.z)) > LOIN:
		l.append("carte")
		if mode == "pieton":
			l.append("courir")
	return l
