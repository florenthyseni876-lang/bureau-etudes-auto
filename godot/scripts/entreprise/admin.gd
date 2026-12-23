class_name Admin
extends RefCounted
## Mode administrateur (portage de js/54-meca-admin.js, MWADM), pour essayer librement : argent illimité, compétences au niveau
## 10, réputation 100, outils et diplômes ; faire venir un travail ou une panne, prendre les pièces de l'ordre, finir le travail,
## changer d'emploi, d'heure ou de lieu. Menu Échap → « Mode administrateur… ». État : `c.admin` de la carrière.

const ARGENT := 9999999.0
const XP := 5000.0
const EMPLOIS := [["apprenti", "Apprenti"], ["meca", "Mécanicien"], ["patron", "Patron du Garage du Coin"], ["ventoux", "Ventoux"], ["aurele", "Maison Aurèle"], ["brivio", "Scuderia Brivio"], ["ing", "Ingénieur"], ["aucun", "Sans emploi"]]


static func actif(car: Carriere) -> bool:
	return bool(car.c.get("admin", false))


static func regler(car: Carriere, oui: bool) -> void:
	if not oui:
		regler_gestes(car, true)
	car.c.admin = oui
	appliquer(car)
	Interface.notifier("Mode administrateur activé : argent illimité et tous les niveaux au maximum." if oui else "Mode administrateur désactivé (l'argent et les niveaux acquis restent).", "bien" if oui else "info")


## Remet l'argent (dès qu'il passe sous la moitié), les niveaux, la réputation, les outils et les diplômes au maximum.
static func appliquer(car: Carriere) -> void:
	if not actif(car):
		return
	var a := car.jeu.atelier
	if car.c.get("admin_menus", false):
		a.gestes_detailles = false
	if Partie.argent < ARGENT * 0.5:
		Partie.argent = ARGENT
		Partie.argent_change.emit(Partie.argent)
	for k: Array in ReglesCarriere.competences():
		a.xp[k[0]] = maxf(float(a.xp.get(k[0], 0.0)), XP)
	a.reputation = 100.0
	for k: String in ReglesAtelier.outils_catalogue():
		a.inventaire.outils[k] = 1
	for k: String in ReglesCarriere.donnees().get("diplomes", {}):
		if not (car.c.dipl as Dictionary).has(k):
			car.c.dipl[k] = Partie.jour


static func voiture(car: Carriere) -> Dictionary:
	for o: Dictionary in car.jeu.atelier.ordres:
		if not o.has("staff") and not o.has("noir") and ["travail", "accueil", "arrivee"].has(o.get("etat", "")):
			return o
	return {}


static func faire_venir(car: Carriere, options: Dictionary) -> String:
	if car.employeur().id == "aucun":
		car.embaucher("patron")
	var a := car.jeu.atelier
	var o := a.faire_venir_client(true, options.merged({"rend": false}))
	if o.is_empty():
		return "Impossible de faire venir cette voiture."
	Interface.notifier("%s arrive : %s." % [a.nom_voiture(o), a.demande(o)], "bien")
	return ""


## Pièces neuves de l'ordre en cours (la panne comprise), sans les payer.
static func pieces(car: Carriere) -> String:
	var o := voiture(car)
	if o.is_empty():
		return "Aucune voiture en cours."
	var a := car.jeu.atelier
	var ids: Array = (o.ordre as Array).duplicate()
	if o.get("symp") is Dictionary and not ids.has(o.symp.c):
		ids.append(o.symp.c)
	var n := 0
	for id: String in ids:
		if not o.done.has(id) and a.inventaire.trouver("neuve", id) < 0 and not a.inventaire.plein():
			a.inventaire.ajouter({"k": "neuve", "id": id, "src": "achat", "paye": 0.0})
			n += 1
	Interface.notifier("%d pièce(s) neuve(s) ajoutée(s)." % n if n > 0 else "Rien à ajouter.", "info")
	return ""


## Gestes réels, ou tout par les boutons du panneau de la voiture (réglage gardé avec la partie) ; vaut pour les voitures suivantes.
static func regler_gestes(car: Carriere, reels: bool) -> void:
	if car.c.get("admin_menus", false) != (not reels):
		car.c.admin_menus = not reels
		car.jeu.atelier.gestes_detailles = reels


## Finit la voiture en cours, pièces comprises, sans la rendre ni diviser l'expérience (js/54 finish).
static func finir(car: Carriere) -> String:
	var o := voiture(car)
	if o.is_empty():
		return "Aucune voiture en cours."
	var auto: bool = o.has("auto")
	pieces(car)
	var r := car.jeu.atelier.travail_auto(o)
	if not auto:
		o.erase("auto")
	return r


static func aller(car: Carriere, zone: String) -> void:
	var jeu := car.jeu
	car.logis._quitter()
	car.usines._quitter()
	if jeu.mode == "volant":
		jeu.voiture_conduite.placer(jeu.voiture_conduite.global_position, jeu.voiture_conduite.physique.ry)   # à l'arrêt
		jeu.descendre()
	var z := Monde.zone(zone)
	var n: Vector2 = z.n
	var p: Vector2 = z.porte - n * 1.5
	jeu.pieton.placer(Vector3(p.x, jeu.ville.hauteur_sol(p.x, p.y), p.y), atan2(n.x, n.y))


# ═══════════ Fenêtre ═══════════

static func ouvrir(car: Carriere, onglet := 0) -> Panneau:
	if Partie.invite:
		Interface.notifier("Vous jouez chez l'autre joueur : le mode administrateur est réservé à l'hôte.", "attention")
		return null
	var oui := actif(car)
	var p := Panneau.creer("Mode administrateur", "Argent illimité, compétences au niveau 10, réputation 100, outils et diplômes." if oui else "Pour essayer librement : argent illimité et tous les niveaux au maximum.")
	var rouvrir := func() -> void:
		var i := p.onglet_courant()
		p.fermer()
		ouvrir(car, i)
	var faire := func(r: String) -> void:
		if r != "":
			Interface.notifier(r, "attention")
		appliquer(car)
		rouvrir.call()
	var a := car.jeu.atelier
	var o := p.onglet("Général")
	p.carte(o, "Actif" if oui else "Inactif", "", [], [["Désactiver" if oui else "Activer le mode administrateur", func() -> void:
		regler(car, not oui)
		rouvrir.call()]], Color(0.4, 0.85, 0.45) if oui else Color(0, 0, 0, 0))
	if oui:
		PanneauxPatron._carte_boutons(p, o, "Heure", "Jour %d, %s" % [Partie.jour, Partie.heure_texte()], [], [8, 12, 18, 22].map(func(h: int) -> Array: return ["%d h" % h, func() -> void:
			Partie.minute = h * 60.0
			faire.call("")]) + [["Jour suivant", func() -> void:
			Partie.jour += 1
			Partie.nouveau_jour.emit(Partie.jour)
			faire.call("")]])
		PanneauxPatron._carte_boutons(p, o, "Emploi", str(car.employeur().nom), [], EMPLOIS.map(func(e: Array) -> Array: return [e[1], func() -> void:
			car.embaucher(e[0])
			faire.call("")]))
		var v := voiture(car)
		PanneauxPatron._carte_boutons(p, o, "Voiture en cours", "%s : %s" % [a.nom_voiture(v), a.demande(v)] if not v.is_empty() else "Aucune.", [], [
			["Pièces neuves de l'ordre", func() -> void: faire.call(pieces(car)), not v.is_empty()],
			["Finir le travail", func() -> void: faire.call(finir(car)), not v.is_empty()],
			["Outils", func() -> void:
				p.fermer()
				PanneauxAtelier.etabli(a, a.zone_travail()).montrer_onglet("Outils")],
			["Renvoyer les voitures", func() -> void:
				for x: Dictionary in a.ordres.duplicate():
					if x.get("etat", "") != "depart" and not x.has("staff"):
						a._faire_partir(x)
				faire.call("")]])
		var menus: bool = car.c.get("admin_menus", false)
		PanneauxPatron._carte_boutons(p, o, "Gestes", "Pour les prochaines voitures.", [], [
			[("" if menus else "● ") + "Gestes réels", func() -> void:
				regler_gestes(car, true)
				faire.call("")],
			[("● " if menus else "") + "Tout par les boutons", func() -> void:
				regler_gestes(car, false)
				faire.call("")]])
		o = p.onglet("Travaux")
		PanneauxPatron._carte_boutons(p, o, "Faire venir une voiture", "", [], Catalogues.modeles_travaux().map(func(t: Array) -> Array:
			return [str(t[1]), func() -> void: faire.call(faire_venir(car, {"tpl": t[0]}))]))
		o = p.onglet("Pannes")
		PanneauxPatron._carte_boutons(p, o, "Faire venir une panne", "", [], Catalogues.symptomes().map(func(y: Dictionary) -> Array:
			return [str(y.txt).left(70), func() -> void: faire.call(faire_venir(car, {"symp": y.id}))]))
		o = p.onglet("Aller à")
		var regions := {}
		for z in Monde.zones():
			var r := str(z.region) if str(z.region) != "" else "centre"
			if not regions.has(r):
				regions[r] = []
			regions[r].append(z)
		for r: String in regions:
			PanneauxPatron._carte_boutons(p, o, r.capitalize(), "", [], (regions[r] as Array).map(func(z: Dictionary) -> Array:
				return [str(z.court), func() -> void:
					p.fermer()
					aller(car, z.id)]))
	p.choisir_onglet(onglet if oui else 0)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
