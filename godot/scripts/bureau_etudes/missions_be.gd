class_name MissionsBE
extends RefCounted
## Missions d'ingénieur du Centre technique (portage de js/42, MIS, CRIT, missionEval, submitMission) : un cahier des charges chiffré selon
## le grade, une note sur 20, une prime, des promotions. État dans `car.c` : mission, grade, qual, missions, notes.

const LISTE := [
	[0, "Moteur compact 4 cylindres", [{"k": "cyl", "n": 4}, {"k": "P", "lo": 150, "hi": 180}, {"k": "mix", "max": 7.5}, {"k": "cost", "max": 38000}]],
	[0, "Moteur de berline 6 cylindres", [{"k": "cyl", "n": 6}, {"k": "P", "lo": 210, "hi": 260}, {"k": "mix", "max": 10.5}, {"k": "cost", "max": 40000}]],
	[0, "Moteur urbain 3 cylindres", [{"k": "cyl", "n": 3}, {"k": "P", "lo": 70, "hi": 100}, {"k": "mix", "max": 6}, {"k": "cost", "max": 24000}]],
	[1, "Compacte sportive", [{"k": "cyl", "n": 4}, {"k": "P", "lo": 180, "hi": 230}, {"k": "t100", "max": 7.5}, {"k": "mass", "max": 1350}, {"k": "cost", "max": 45000}]],
	[1, "Berline familiale", [{"k": "P", "lo": 130, "hi": 170}, {"k": "mix", "max": 7}, {"k": "mass", "max": 1500}, {"k": "comf", "min": 60}, {"k": "cost", "max": 30000}]],
	[2, "Grand tourisme", [{"k": "cyl", "n": 6}, {"k": "P", "lo": 280, "hi": 340}, {"k": "v", "min": 250}, {"k": "t100", "max": 5.8}, {"k": "rel", "min": 80}, {"k": "cost", "max": 60000}]],
	[2, "Routière économique", [{"k": "P", "lo": 110, "hi": 140}, {"k": "mix", "max": 6}, {"k": "rel", "min": 85}, {"k": "comf", "min": 65}, {"k": "saf", "min": 85}, {"k": "cost", "max": 24000}]],
	[3, "Sportive haut de gamme", [{"k": "P", "lo": 450, "hi": 600}, {"k": "v", "min": 300}, {"k": "t100", "max": 4.2}, {"k": "hand", "min": 70}, {"k": "saf", "min": 85}, {"k": "rel", "min": 80}, {"k": "cost", "max": 150000}]],
	[3, "Berline de prestige", [{"k": "P", "lo": 250, "hi": 320}, {"k": "comf", "min": 80}, {"k": "mix", "max": 10}, {"k": "saf", "min": 90}, {"k": "rel", "min": 88}, {"k": "cost", "max": 60000}]]]

# Écarts voulus avec js/42, décidés par le joueur (PARITE.md) : la carrière d'ingénieur s'y bouclait en quelques jours.
const NOTE_GRADE := 15            ## note qui compte pour la promotion, au premier grade (12 dans le web) ; un point de plus à chaque grade
const JOURS_GRADE := 10           ## jours à passer à un grade avant le suivant


static func grade(car: Carriere) -> Dictionary:
	return (ReglesCarriere.donnees().grades_ingenieur as Array)[clampi(int(car.c.get("grade", 0)), 0, 3)]


## Embauche au Centre technique (js/42 bureau « apply »).
static func postuler(car: Carriere) -> bool:
	if not ReglesCarriere.tout_ok(ReglesCarriere.donnees().ingenieur_requis, car.profil()):
		return false
	car.c.grade = 0
	car.c.qual = 0
	car.c.grade_jour = Partie.jour
	return car.embaucher("ing")


## Une mission par jour : le Centre en a-t-il une à donner aujourd'hui ? Une mission abandonnée compte.
static func mission_possible(car: Carriere) -> bool:
	return int(car.c.get("mission_jour", -1)) != Partie.jour


## Note à atteindre pour que la mission compte dans la promotion.
static func note_voulue(car: Carriere) -> int:
	return NOTE_GRADE + int(car.c.get("grade", 0))


## Jours qui restent à passer à ce grade. Une partie enregistrée avant cette règle n'a pas la date : rien à attendre.
static func jours_restants(car: Carriere) -> int:
	return maxi(0, int(car.c.get("grade_jour", -JOURS_GRADE)) + JOURS_GRADE - Partie.jour)


## Ce qui manque pour la prochaine promotion, une phrase par condition ; vide au dernier grade, ou si tout y est.
static func manque_promotion(car: Carriere) -> Array[String]:
	var l: Array[String] = []
	if int(car.c.get("grade", 0)) >= 3:
		return l
	var reste := maxi(0, int(grade(car).need) - int(car.c.get("qual", 0)))
	if reste > 0:
		l.append("Valider %d mission%s avec une note d'au moins %d/20" % [reste, "s" if reste > 1 else "", note_voulue(car)])
	var j := jours_restants(car)
	if j > 0:
		l.append("Passer encore %d jour%s à ce grade" % [j, "s" if j > 1 else ""])
	return l


## Passe au grade suivant si tout y est : à la remise d'une mission, ou en revenant au Centre une fois les jours passés.
static func promouvoir(car: Carriere) -> bool:
	if car.c.emp != "ing" or int(car.c.get("grade", 0)) >= 3 or not manque_promotion(car).is_empty():
		return false
	car.c.grade = int(car.c.get("grade", 0)) + 1
	car.c.qual = 0
	car.c.grade_jour = Partie.jour
	Partie.emettre("carriere:emploi", {"id": "ing"})
	return true


static func nouvelle(car: Carriere) -> Dictionary:
	var l := LISTE.filter(func(x: Array) -> bool: return x[0] == int(car.c.get("grade", 0)))
	var t: Array = l[randi() % l.size()]
	car.c.mission = {"titre": t[1], "grade": t[0], "cahier": (t[2] as Array).duplicate(true), "essais": 0}
	car.c.mission_jour = Partie.jour
	return car.c.mission


static func texte(x: Dictionary) -> String:
	var nb := func(v: Variant, d := 0) -> String: return OutilsBE.nombre(float(v), d)
	match str(x.k):
		"cyl":
			return "%d cylindres" % int(x.n)
		"P":
			return "puissance de %d à %d ch" % [int(x.lo), int(x.hi)]
		"mix":
			return "consommation mixte sous %s l/100 km" % nb.call(x.max, 1)
		"cost":
			return "coût de revient sous %s €" % nb.call(x.max)
		"mass":
			return "masse sous %s kg" % nb.call(x.max)
		"t100":
			return "0 à 100 km/h en moins de %s s" % nb.call(x.max, 1)
		"v":
			return "vitesse maximale d'au moins %s km/h" % nb.call(x.min)
	return "%s d'au moins %d" % [{"rel": "fiabilité", "comf": "confort", "saf": "sécurité", "hand": "tenue de route"}[x.k], int(x.min)]


## Une exigence face au projet (js/42 critEval) : {v, s (0 à 1), ok, texte, valeur}.
static func _critere(x: Dictionary, met: Dictionary, E: MoteurBE) -> Dictionary:
	var brut: Variant = float(E.c.n) if x.k == "cyl" else met.get(x.k)
	if brut == null or not is_finite(float(brut)):
		return {"k": x.k, "v": null, "s": 0.0, "ok": false, "texte": texte(x), "valeur": "non atteint"}
	var v := float(brut)
	var ok := false
	var s := 0.0
	if x.k == "cyl":
		ok = int(v) == int(x.n)
		s = 1.0 if ok else 0.0
	elif x.has("lo"):
		var dev := maxf(0.0, maxf(float(x.lo) - v, v - float(x.hi)))
		ok = dev == 0.0
		s = clampf(1.0 - dev / (0.2 * (float(x.lo) + float(x.hi)) / 2.0), 0.0, 1.0)
	elif x.has("max"):
		ok = v <= float(x.max)
		s = 1.0 if ok else clampf(1.0 - (v / float(x.max) - 1.0) / 0.2, 0.0, 1.0)
	else:
		ok = v >= float(x.min)
		s = 1.0 if ok else clampf(1.0 - (1.0 - v / float(x.min)) / 0.2, 0.0, 1.0)
	return {"k": x.k, "v": v, "s": s, "ok": ok, "texte": texte(x), "valeur": OutilsBE.nombre(v, 1 if x.k == "mix" or x.k == "t100" else 0) + str({"P": " ch", "mix": " l/100", "cost": " €", "mass": " kg", "t100": " s", "v": " km/h"}.get(x.k, ""))}


## Note du projet `e` pour cette mission (js/42 missionEval) : {lignes, note sur 20 au demi-point, brut : la note sans arrondi, loge}.
static func evaluer(mission: Dictionary, e: EntrepriseBE) -> Dictionary:
	var met := e.mesurer(e.moteur, e.vehicule)
	var l := (mission.cahier as Array).map(func(x: Dictionary) -> Dictionary: return _critere(x, met, e.moteur))
	var total := 0.0
	for x: Dictionary in l:
		total += float(x.s)
	var note := 20.0 * total / l.size()
	if not met.fit:
		note = minf(note, 4.0)          # le moteur ne rentre pas dans la voiture
	return {"lignes": l, "note": OutilsBE.rond(note * 2.0) / 2.0, "brut": note, "loge": met.fit}


## Remet le projet au chef de projet (js/42 submitMission) : {note, lignes, valide, prime, promotion}.
static func soumettre(car: Carriere, e: EntrepriseBE) -> Dictionary:
	var c := car.c
	var m: Dictionary = c.mission
	var r := evaluer(m, e)
	var g := grade(car)
	var rang := int(c.get("grade", 0))
	m.essais = int(m.get("essais", 0)) + 1
	r.valide = float(r.note) >= 10.0
	r.prime = 0.0
	r.promotion = false
	if not r.valide:
		car.changer_reputation(-1.0)
		return r
	r.prime = OutilsBE.rond(float(g.sem) * 0.05 * (float(r.note) - 10.0) / 10.0 / 10.0) * 10.0
	c.missions = int(c.get("missions", 0)) + 1
	c.notes = ((c.get("notes", []) as Array) + [r.note]).slice(-20)
	r.voulue = note_voulue(car)
	r.compte = float(r.note) >= r.voulue
	if r.compte and rang < 3:
		c.qual = int(c.get("qual", 0)) + 1
	if float(r.prime) > 0.0:
		Partie.gagner(r.prime, "Prime de mission")
	car.changer_reputation(3.0 if float(r.note) >= 15.0 else (2.0 if float(r.note) >= 12.0 else 1.0))
	c.mission = null
	r.promotion = promouvoir(car)
	Partie.emettre("carriere:mission", {"titre": m.titre, "note": r.note})
	return r


# ═══════════ Fenêtres ═══════════

static func _cahier(mission: Dictionary) -> String:
	return "\n".join((mission.cahier as Array).map(func(x: Dictionary) -> String: return "• " + texte(x)))


static func _lignes(r: Dictionary) -> String:
	return "\n".join((r.lignes as Array).map(func(x: Dictionary) -> String:
		return "[color=%s]%s %s[/color] [color=#9aa0a8](votre projet : %s)[/color]" % ["#7fe08a" if x.ok else "#f07a6a", "✓" if x.ok else "✗", x.texte, x.valeur]))


## La porte du Centre technique (js/42 bureau).
static func centre(car: Carriere) -> Panneau:
	var c := car.c
	var p := Panneau.creer("Centre technique", "", 900.0, 620.0)
	var o := p.corps()
	var refaire := func() -> void:
		p.fermer()
		centre(car)
	if c.emp == "fondateur":
		p.texte(o, "Vous avez fondé votre propre marque : ce centre technique n'a plus besoin de vous.")
	elif c.emp != "ing":
		var req: Dictionary = ReglesCarriere.donnees().ingenieur_requis
		p.texte(o, "Le centre technique conçoit les moteurs et les voitures de la marque. On y recrute des ingénieurs diplômés, qui reçoivent des missions chiffrées et une paie à la semaine (%s pour débuter)." % Partie.euros(float(ReglesCarriere.donnees().grades_ingenieur[0].sem)))
		p.texte(o, PanneauxCarriere._conditions(car, req))
		var b := p.bouton_pied("Postuler comme ingénieur", func() -> void:
			if postuler(car):
				Interface.notifier("Bienvenue au centre technique, ingénieur !", "bien")
				refaire.call(), true)
		b.disabled = not ReglesCarriere.tout_ok(req, car.profil())
	else:
		var promu := promouvoir(car)
		var g := grade(car)
		var rang := int(c.get("grade", 0))
		if promu:
			p.texte(o, "[color=#f9bb4a]Promotion : vous êtes maintenant [b]%s[/b].[/color]" % str(g.n).to_lower())
		p.texte(o, "[b]%s[/b] · %s de paie à la semaine (versée tous les %d jours de jeu). Missions réussies : %d." % [g.n, Partie.euros(float(g.sem)), ReglesCarriere.PAYDAYS, int(c.get("missions", 0))])
		if rang < 3:
			p.texte(o, "[color=#9aa0a8]Prochaine promotion (%s) :\n%s[/color]" % [str(ReglesCarriere.donnees().grades_ingenieur[rang + 1].n).to_lower(), "\n".join(manque_promotion(car).map(func(x: String) -> String: return "• " + x))])
		if c.get("mission") is Dictionary:
			var m: Dictionary = c.mission
			var n := int(m.essais)
			p.carte(o, "Mission en cours : %s" % m.titre, "Le chef de projet attend un projet qui respecte ce cahier des charges :\n%s\nNote minimale : 10/20%s." % [_cahier(m), " · %d soumission%s déjà faite%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""] if n > 0 else ""], [], [], PanneauxCarriere.ORANGE)
			p.bouton_pied("Ouvrir le bureau d'études", func() -> void:
				p.fermer()
				EcranConception.ouvrir_libre(car), true)
			p.bouton_pied("Abandonner la mission", func() -> void:
				c.mission = null
				car.changer_reputation(-1.0)
				refaire.call())
		else:
			p.texte(o, "Aucune mission en cours." if mission_possible(car) else "Vous avez déjà eu votre mission du jour. Le chef de projet en prépare une autre pour demain.")
			var demander := p.bouton_pied("Demander une mission", func() -> void:
				nouvelle(car)
				refaire.call(), true)
			demander.disabled = not mission_possible(car)
			if FinDeJournee.proposee(car):
				p.texte(o, "Vous pouvez aussi finir la journée : il sera aussitôt %s. Vos garages travaillent jusque-là comme d'habitude." % Immobilier.heure(FinDeJournee.SOIR) if not car.garages_possedes().is_empty() else "Vous pouvez aussi finir la journée : il sera aussitôt %s." % Immobilier.heure(FinDeJournee.SOIR))
				p.bouton_pied("Finir la journée", func() -> void:
					p.fermer()
					FinDeJournee.finir(car))
		p.bouton_pied("Démissionner", func() -> void:
			car.demissionner()
			Interface.notifier("Vous avez quitté le centre technique.", "alerte")
			p.fermer())
	if not c.get("mission") is Dictionary:
		p.texte(o, "[color=#9aa0a8]Le bureau d'études est aussi ouvert à tous : concevez la voiture de votre choix, sans limite d'époque ni de budget, essayez-la, et gardez-la.[/color]")
		p.bouton_pied("Bureau d'études libre", func() -> void:
			p.fermer()
			EcranConception.ouvrir_libre(car))
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	return p


## Réponse du chef de projet.
static func reponse(car: Carriere, r: Dictionary) -> Panneau:
	var p := Panneau.creer("Mission validée" if r.valide else "Projet refusé", "", 820.0, 520.0)
	var o := p.corps()
	var note := OutilsBE.nombre(float(r.note), 1)
	if r.valide:
		p.texte(o, "Le chef de projet valide votre projet : [b]%s / 20[/b].%s" % [note, " Prime : %s." % Partie.euros(float(r.prime)) if float(r.prime) > 0.0 else ""])
	else:
		p.texte(o, "Le chef de projet renvoie votre dossier : [b]%s / 20[/b], il en faut au moins 10. La mission reste ouverte. Au bureau d'études, « Demander un conseil » dit quel réglage changer." % note)
	# la première ligne du cahier est ce que la mission demande avant tout (« Moteur 6 cylindres ») : manquée, elle se dit, même si la note passe
	var but: Dictionary = r.lignes[0]
	if not but.ok:
		p.texte(o, "[color=#f0a050]La demande principale n'est pas respectée : %s, et votre projet est à %s. Elle vous coûte %s point%s sur 20.[/color]" % [but.texte, but.valeur,
			OutilsBE.nombre(20.0 / r.lignes.size() * (1.0 - float(but.s)), 1), "s" if 20.0 / r.lignes.size() * (1.0 - float(but.s)) >= 2.0 else ""])
	if r.valide and not r.promotion and not r.compte and int(car.c.get("grade", 0)) < 3:
		p.texte(o, "[color=#9aa0a8]La mission est payée, mais elle ne compte pas pour la promotion : il faut au moins %s sur 20.[/color]" % OutilsBE.nombre(float(r.voulue), 0))
	p.texte(o, _lignes(r))
	if not r.loge:
		p.texte(o, "[color=#f07a6a]Le moteur ne rentre pas dans la voiture : la note est limitée à 4.[/color]")
	if r.promotion:
		var g := grade(car)
		p.texte(o, "[color=#f9bb4a]Promotion : vous êtes maintenant [b]%s[/b] (%s de paie à la semaine).[/color]" % [str(g.n).to_lower(), Partie.euros(float(g.sem))])
	if not r.valide:
		p.bouton_pied("Retourner au bureau d'études", func() -> void:
			p.fermer()
			EcranConception.ouvrir_libre(car), true)
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	return p
