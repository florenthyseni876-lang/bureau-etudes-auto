class_name EssaiRoute
extends Node
## Essai sur route (lot 4c ; js/41 essaiStart, essaiTick, essaiEnd). Dans la version web, la voiture du client remplace
## un instant celle du joueur ; ici elle est une vraie voiture de la ville : l'essai commence quand le joueur prend le
## volant d'une voiture confiée et entièrement remontée (capot fermé, pont bas, roues posées, rien de démonté) et sort
## du garage (à plus de 25 m du pont), et se termine quand il en descend. Pendant l'essai, chaque situation rencontrée donne ses indices (Diagnostic.indices) :
##   démarrage et ralenti (au volant) · à froid (roule dans les 25 premières secondes) · accélération (> 10 m/s) ·
##   vitesse stabilisée (> 12 m/s pendant 3 s) · moteur chaud (après 22 s) · bosses (> 6 m/s pendant 4 s) ·
##   virage (lacet > 0,45 rad/s au-dessus de 5 m/s) · freinage (perte de 6 m/s en moins de 4 s après un pic > 8 m/s).
## Une voiture sans panne à trouver, à peine déplacée (rue → pont, pont → cour), n'a pas fait d'essai : ni bilan ni expérience.
## À la fin : kilomètres ajoutés, expérience de diagnostic (+5 au premier essai), panneau « Essai terminé ».
## Événement : « pannes:essai » {ordre, indices, metres}.

const DEPLACEMENT := 300.0      ## m
const DISTANCE_SORTIE := 25.0   ## m du pont principal : au-delà, la voiture est sur la route

var atelier: Atelier
## Jeu à deux : l'essai de l'autre joueur est suivi par l'hôte. `conducteur.call()` → la voiture qu'il conduit (ou null),
## `vitesse_ami` sa vitesse (m/s) ; pas de panneau ici, le bilan lui est envoyé.
var conducteur: Callable
var vitesse_ami := 0.0
## Essai en cours : {o, v, t, seen, peak, pt, run, fast, m, lry, ou, lines} ; vide sinon.
var ess := {}
var _refus := ""          ## id de l'ordre dont on a déjà signalé qu'il n'était pas remonté


func _physics_process(dt: float) -> void:
	var jeu := atelier.jeu
	var v: Voiture = conducteur.call() if conducteur.is_valid() else (jeu.voiture_conduite if jeu.mode == "volant" else null)
	if not ess.is_empty() and (v == null or v != ess.v or not is_instance_valid(ess.v)):
		terminer()
		return
	if v == null:
		_refus = ""
		return
	if ess.is_empty():
		var o := atelier.ordre_de_voiture(v)
		if o.is_empty() or o.get("etat", "") != "travail" or not hors_du_garage(o, v):
			return
		var b := atelier.blocage(o)
		if not b.is_empty():
			if _refus != str(o.id):
				_refus = str(o.id)
				Interface.notifier("Pas d'essai sur route : la voiture doit être entièrement remontée (%s)." % ", ".join(b), "attention")
			return
		commencer(o, v)
		return
	_pas(dt)


## Sortie du garage : l'essai commence sur la route, pas en déplaçant la voiture vers le pont ou la cour.
func hors_du_garage(o: Dictionary, v: Voiture) -> bool:
	var g := atelier.garage_de(o)
	if g.ponts.is_empty():
		return not g.dans_la_cour(v.global_position)
	return v.global_position.distance_to(g.ponts[0].global_position) > DISTANCE_SORTIE and not g.dans_la_cour(v.global_position)


func commencer(o: Dictionary, v: Voiture) -> void:
	ess = {"o": o, "v": v, "t": 0.0, "seen": {}, "peak": 0.0, "pt": 0.0, "run": 0.0, "fast": 0.0, "m": 0.0, "lry": v.physique.ry, "ou": v.position, "lines": []}
	Interface.notifier("Essai sur route : écoutez la voiture. Accélérez, freinez franchement, prenez un virage, roulez assez longtemps pour que le moteur chauffe.", "info")
	indice("demarrage")
	indice("ralenti")


## Note l'indice d'une situation (une seule fois par essai).
func indice(situation: String) -> void:
	if ess.is_empty() or ess.seen.has(situation):
		return
	ess.seen[situation] = true
	var o: Dictionary = ess.o
	var l := Diagnostic.indices(o, situation)
	if l.is_empty():
		return
	# les textes propres au symptôme commencent souvent par la situation (« Au freinage : … ») : on ne la répète pas
	# (la version web affiche « Au freinage : Au freinage : … »)
	var libelle := str(Diagnostic.situations().get(situation, situation))
	var texte := " ".join(l)
	var t := texte if texte.begins_with(libelle) else "%s : %s" % [libelle, texte]
	if not (o.clues as Array).has(t):
		(o.clues as Array).append(t)
	(ess.lines as Array).append(t)
	Interface.notifier(t, "attention")


func _pas(dt: float) -> void:
	var v: Voiture = ess.v
	ess.t = float(ess.t) + dt
	var s := absf(vitesse_ami) if conducteur.is_valid() else absf(v.vitesse_kmh()) / 3.6
	# l'ami : le chemin que sa voiture a vraiment fait ici (si son ordinateur rame, sa vitesse annoncée compterait trop)
	ess.m = float(ess.m) + (v.position.distance_to(ess.ou) if conducteur.is_valid() else s * dt)
	ess.ou = v.position
	var t := float(ess.t)
	if s > 3.0 and t < 25.0:
		indice("froid")
	if s > 10.0:
		indice("accel")
	if s > 12.0:
		ess.fast = float(ess.fast) + dt
		if float(ess.fast) > 3.0:
			indice("vitesse")
	else:
		ess.fast = 0.0
	if t > 22.0 and s > 3.0:
		indice("chaud")
	if s > 6.0:
		ess.run = float(ess.run) + dt
		if float(ess.run) > 4.0:
			indice("bosses")
	var lacet := absf(wrapf(v.physique.ry - float(ess.lry), -PI, PI)) / maxf(dt, 0.001)
	ess.lry = v.physique.ry
	if s > 5.0 and lacet > 0.45:
		indice("virage")
	if s > float(ess.peak):
		ess.peak = s
		ess.pt = t
	if float(ess.peak) > 8.0 and s < float(ess.peak) - 6.0 and t - float(ess.pt) < 4.0:
		indice("frein")
		ess.peak = 0.0
	if t - float(ess.pt) > 4.0:
		ess.peak = s


## Fin de l'essai (le joueur descend) : bilan et panneau.
func terminer() -> Dictionary:
	if ess.is_empty():
		return {}
	var e := ess
	ess = {}
	var o: Dictionary = e.o
	if not atelier.ordres.has(o):
		return {}
	if Diagnostic.trouvee(o) and float(e.m) < DEPLACEMENT:      # rien à chercher : on l'a seulement amenée au pont ou dans la cour
		return {}
	o.km = float(o.km) + roundf(float(e.m) / 1000.0)
	o.essai = 1
	if not o.get("essaiXp", false):
		o.comp["diagnostic"] = float(o.comp.get("diagnostic", 0.0)) + 5.0
		o.essaiXp = 1
	Partie.emettre("pannes:essai", {"ordre": o, "indices": (e.lines as Array).duplicate(), "metres": float(e.m)})
	var restes := []
	for k: String in Diagnostic.situations():
		if not e.seen.has(k):
			restes.append(str(Diagnostic.situations()[k]).to_lower())
	if conducteur.is_valid():
		Interface.notifier("Essai terminé : %d m parcourus, %d indice(s)." % [int(e.m), (e.lines as Array).size()], "bien")
	else:
		_panneau(o, e, restes)
	return e


func _panneau(o: Dictionary, e: Dictionary, restes: Array) -> void:
	var p := Panneau.creer("Essai terminé", "%s · %d m parcourus" % [atelier.nom_voiture(o), int(e.m)], 680.0, 480.0)
	var c := p.corps()
	if (e.lines as Array).is_empty():
		p.texte(c, "Rien d'anormal à signaler sur ce parcours. Essayez aussi de freiner franchement, de prendre un virage, de rouler quelques secondes à vitesse stable et assez longtemps pour que le moteur soit chaud.")
	else:
		p.texte(c, "[b]Ce que vous avez remarqué :[/b]\n• " + "\n• ".join(e.lines))
	if not restes.is_empty():
		p.texte(c, "[color=#9aa0a8]Situations pas encore essayées : %s.[/color]" % ", ".join(restes))
	p.bouton_pied("Retour à la voiture", p.fermer, true)
	Interface.ouvrir(p)
