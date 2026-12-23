class_name PanneauxClientsTuning
extends RefCounted
## Fenêtres des clients de la personnalisation (js/58 §8) : commande et poste de travail à étapes, cartographie au banc, voiture rendue.

const REGLAGES := ["Avance à l’allumage", "Richesse du mélange", "Pression / charge"]


static func poste(c: ClientsTuning, o: Dictionary) -> Panneau:
	if not c.commandes.has(o):
		return null
	var p := Panneau.creer("Commande de tuning", "%s · %s" % [o.client, o.nom], 820.0)
	var z := p.corps()
	var demander := c.jeu.atelier.mandataire      # chez un ami : l'hôte décide (AtelierADeux)
	p.texte(z, str(o.label))
	var lignes: Array = (o.items as Array).map(func(it: Dictionary) -> Array:
		return [ReglesTuning.nom_element(it), Partie.euros(ReglesTuning.devis(o.mdl, ReglesTuning.config_vide(), it).price)])
	lignes.append(["Devis (pièces et main-d’œuvre à %s/h)" % Partie.euros(o.taux), Partie.euros(o.devis)])
	p.carte(z, "Demande", "", lignes, [], Color("ffb800"))
	if o.status == "new":
		if not demander.is_valid():
			p.bouton_pied("Refuser", func() -> void:
				p.fermer()
				c.refuser(o))
		p.bouton_pied("Accepter la commande", func() -> void:
			p.fermer()
			if demander.is_valid():
				demander.call("t_accepter", o.id, "")
				return
			c.accepter(o)
			if c.en_manoeuvre(o):
				Interface.notifier("Un collègue rentre la %s de %s : rejoignez-la à son poste de travail." % [o.nom, o.client], "bien")
			else:
				poste(c, o), true)
	else:
		for i in (o.steps as Array).size():
			var s: Dictionary = o.steps[i]
			var fait := i < int(o.step)
			var sous := "%d min%s%s" % [int(s.mo), _piece(c, o, s) if s.has("piece") and not fait else "", " · cabine de peinture" if s.get("booth", false) else ""]
			p.carte(z, ("✓ " if fait else "%d. " % (i + 1)) + str(s.txt), sous, [], [], Color("4aa86a") if fait else (Color("ffb800") if i == int(o.step) else Color(0, 0, 0, 0)))
		if c.finie(o):
			p.bouton_pied("Rendre la voiture", func() -> void:
				p.fermer()
				if demander.is_valid():
					demander.call("t_rendre", o.id, "")
				else:
					rendue(c.rendre(o)), true)
		else:
			var i := int(o.step)
			p.bouton_pied("Faire : " + str(o.steps[i].txt), func() -> void:
				p.fermer()
				if demander.is_valid():
					demander.call("t_etape", o.id, str(i))
					return
				var r := c.etape(o, i)
				if not r.ok:
					Interface.notifier(r.msg, "attention")
				if r.get("banc", false):
					cartographie(c, o)
				elif r.ok:
					poste(c, o), true)
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	return p


static func _piece(c: ClientsTuning, o: Dictionary, s: Dictionary) -> String:
	if Partie.invite:
		return ""           # seul l'hôte connaît le stock de chaque lieu ; il dira ce qui manque
	var id: String = Catalogues.TUNE + str(s.piece)
	var st := c.jeu.atelier.stock
	if st.qte(o.zone, id) > 0:
		return " · pièce en stock"
	return " · pièce en commande, livraison à venir" if st.en_commande(o.zone, id) > 0 else " · pièce à commander"


# ═══════════ Cartographie ═══════════

## Réglages à trouver pour cette voiture (toujours les mêmes pour une même commande).
static func objectif(o: Dictionary) -> Array:
	var h := absi(hash(str(o.id) + str(o.mdl)))
	return [30 + h % 40, 30 + (h >> 3) % 40, 35 + (h >> 6) % 35]


static func note(o: Dictionary, valeurs: Array) -> float:
	var e := 0.0
	var but := objectif(o)
	for i in 3:
		e += absf(float(valeurs[i]) - float(but[i]))
	return clampf(1.0 - e / 3.0 / 50.0, 0.0, 1.0)


static func valider(o: Dictionary, meilleur: float) -> float:
	var q := clampf(0.5 + meilleur * 0.5, 0.4, 1.0)
	o.q[(o.q as Array).size() - 1] = q
	return q


## Petit jeu (js/58 benchGame) : trois réglages à trouver, trois essais au banc ; le meilleur compte.
static func cartographie(c: ClientsTuning, o: Dictionary) -> Panneau:
	var p := Panneau.creer("Cartographie sur le banc", str(o.nom), 760.0, 560.0)
	var z := p.corps()
	var jeu_ := {"essais": 3, "mieux": 0.0, "v": [50, 50, 50], "fini": false}
	p.texte(z, "Réglez l’avance, la richesse et la pression pour tirer le maximum du moteur.")
	for i in 3:
		var l := Label.new()
		var s := HSlider.new()
		s.name = "Reglage%d" % i
		s.min_value = 0
		s.max_value = 100
		s.step = 1
		s.value = 50
		s.custom_minimum_size.y = 34
		l.text = "%s : 50" % REGLAGES[i]
		s.value_changed.connect(func(v: float) -> void:
			jeu_.v[i] = int(v)
			l.text = "%s : %d" % [REGLAGES[i], int(v)])
		z.add_child(l)
		z.add_child(s)
	var dit := p.texte(z, "Il vous reste 3 essais.")
	p.bouton_pied("Lancer un essai au banc", func() -> void:
		if jeu_.essais <= 0:
			dit.text = "Plus d’essai : validez la cartographie (meilleur résultat : %d %%)." % roundi(70.0 + jeu_.mieux * 30.0)
			return
		var sc := note(o, jeu_.v)
		jeu_.mieux = maxf(jeu_.mieux, sc)
		jeu_.essais -= 1
		dit.text = "Essai : %d %% du potentiel. %s Il vous reste %d essai%s." % [roundi(70.0 + sc * 30.0), "Excellent !" if sc > 0.85 else ("Pas mal, affinez encore." if sc > 0.6 else "Le moteur crache : changez les réglages."),
			jeu_.essais, "s" if jeu_.essais > 1 else ""])
	p.bouton_pied("Valider la cartographie", func() -> void:
		var q := valider(o, jeu_.mieux)
		p.fermer()
		Interface.notifier("Cartographie validée : %d %% de réussite." % roundi(q * 100.0), "bien" if q > 0.8 else "info")
		poste(c, o), true)
	Interface.ouvrir(p)
	return p


# ═══════════ Voiture rendue ═══════════

static func rendue(r: Dictionary) -> Panneau:
	if r.is_empty():
		return null
	var p := Panneau.creer("Voiture rendue", "%s récupère sa %s" % [r.client, r.nom], 700.0, 560.0)
	var z := p.corps()
	p.carte(z, "Travail fait", "\n".join(r.items))
	var lignes := [["Note du client", "★".repeat(r.stars) + "☆".repeat(5 - int(r.stars))], ["Facture", Partie.euros(r.facture)]]
	if r.tip > 0.0:
		lignes.append(["Pourboire", Partie.euros(r.tip)])
	lignes.append(["Votre part (paie)" if r.emp else "Bénéfice du garage", Partie.euros(r.pay)])
	lignes.append(["Expérience « préparation »", "+%d" % int(r.xp)])
	p.carte(z, "Facture", "", lignes, [], Color("ffb800"))
	p.bouton_pied("Très bien", p.fermer, true)
	Interface.ouvrir(p)
	return p
