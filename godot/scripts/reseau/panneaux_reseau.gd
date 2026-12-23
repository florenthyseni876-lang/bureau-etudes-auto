class_name PanneauxReseau
extends RefCounted
## Fenêtre « Jouer à deux » (js/56 : MWNET.menu) : ouvrir sa partie, rejoindre celle de l'autre, quitter ; messages courts.

const PHRASES := ["J'arrive !", "Rejoins-moi au garage.", "Attends-moi.", "Merci !", "On va dormir ?"]


static func ouvrir(s: PartieADeux) -> Panneau:
	var p := Panneau.creer("Jouer à deux", "Chacun sur son ordinateur, dans la même ville", 720.0, 640.0)
	p.bouton_pied("Fermer", p.fermer)
	_remplir(p, s)
	var suivre := func() -> void: _remplir(p, s)
	s.change.connect(suivre)
	p.tree_exiting.connect(func() -> void:
		if is_instance_valid(s) and s.change.is_connected(suivre):
			s.change.disconnect(suivre))
	Interface.ouvrir(p)
	return p


static func _remplir(p: Panneau, s: PartieADeux) -> void:
	p.vider()
	var c := p.corps()
	if s.message != "":
		p.texte(c, "[color=#fbb83f]%s[/color]" % s.message)
	match s.etat:
		"seul":
			_choix(p, c, s)
		"ouverture", "appel":
			p.texte(c, "Ouverture de la partie…" if s.etat == "ouverture" else "Appel de l'autre joueur…")
			p.carte(c, "En cours", "", [], [["Annuler", s.quitter]])
		"attente":
			_attente(p, c, s)
		"a_deux":
			p.carte(c, "Vous jouez avec %s" % s.ami, "Dans votre partie." if s.hote() else "Dans sa partie.", [], [["Écrire un message", func() -> void: ecrire(s)], ["Quitter la partie à deux", s.quitter]], PresenceAmi.VERT)
			p.texte(c, "Les clients et le stock sont ceux du garage de l'hôte ; chacun touche la paie des voitures qu'il rend et garde son expérience. " + ("" if s.hote() else "Votre propre partie est à l'abri : vous la retrouverez en partant. ")
				+ "Le menu et les fenêtres n'arrêtent plus le temps.")
	(func() -> void:
		for b in p.boutons():
			if is_instance_valid(p) and c.is_ancestor_of(b):
				b.grab_focus()              # « Ouvrir ma partie », « Annuler »… avant « Fermer »
				return).call_deferred()


static func _choix(p: Panneau, c: VBoxContainer, s: PartieADeux) -> void:
	var prenom := _saisie(p, c, "Votre prénom", Reglages.prenom, "Prénom", 14)
	var retenir := func() -> void: Reglages.modifier("prenom", MessagesReseau.nom_propre(prenom.text) if prenom.text.strip_edges() != "" else "")
	if TransportSteam.disponible():
		p.carte(c, "Inviter un ami Steam", "Il accepte l'invitation, rien à saisir.", [], [["Inviter un ami", func() -> void:
			retenir.call()
			s.heberger(prenom.text, true)]])
	p.carte(c, "Ouvrir ma partie", "L'autre joueur vous rejoint. Vous recevez une adresse et un code à lui donner.", [], [["Ouvrir ma partie", func() -> void:
		retenir.call()
		s.heberger(prenom.text)]])
	p.carte(c, "Rejoindre une partie", "Demandez l'adresse et le code à l'autre joueur, qui doit d'abord ouvrir sa partie.")
	var adresse := _saisie(p, c, "Adresse", Reglages.derniere_adresse, "192.168.1.20", 60)
	var code := _saisie(p, c, "Code", "", "4 lettres", PartieADeux.LONGUEUR_CODE)
	var aller := func() -> void:
		if TransportENet.decouper(adresse.text).is_empty() or code.text.strip_edges().length() != PartieADeux.LONGUEUR_CODE:
			Interface.notifier("Il faut l'adresse et les %d lettres du code." % PartieADeux.LONGUEUR_CODE, "attention")
			return
		retenir.call()
		Reglages.modifier("derniere_adresse", adresse.text.strip_edges())
		s.rejoindre(adresse.text, code.text, prenom.text)
	code.text_changed.connect(func(t: String) -> void:
		code.text = t.to_upper()
		code.caret_column = t.length())
	code.text_submitted.connect(func(_t: String) -> void: aller.call())
	var b := p._bouton("Rejoindre", aller)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	c.add_child(b)
	p.texte(c, "[color=#ffffff99]Seul votre prénom est envoyé à l'autre joueur.[/color]")


static func _attente(p: Panneau, c: VBoxContainer, s: PartieADeux) -> void:
	if s.transport.peut_inviter():
		p.carte(c, "Votre partie est ouverte", "Choisissez un ami dans la liste de Steam : il entre dès qu'il accepte.", [], [["Inviter un ami", s.transport.inviter], ["Fermer la partie", s.quitter]], PresenceAmi.VERT)
		p.texte(c, "Vous pouvez fermer cette fenêtre et jouer en attendant.")
		return
	var lignes := []
	var l := s.adresses()
	for i in mini(l.size(), 4):
		lignes.append(["Adresse" if i == 0 else "ou", l[i]])
	if l.is_empty():
		lignes.append(["Adresse", "aucun réseau trouvé"])
	if s.code != "":
		lignes.append(["Code", " ".join(s.code.split(""))])
	p.carte(c, "Votre partie est ouverte", "Donnez ceci à l'autre joueur : menu, « Jouer à deux », « Rejoindre ».", lignes, [["Fermer la partie", s.quitter]], PresenceAmi.VERT)
	p.texte(c, "Vous pouvez fermer cette fenêtre et jouer en attendant.\nCes adresses marchent sur le même réseau (même box). Si Windows demande une autorisation, acceptez-la pour les réseaux privés.")


## Message court (js/56 chatPanel) ; des phrases toutes prêtes pour la manette.
static func ecrire(s: PartieADeux) -> Panneau:
	var p := Panneau.creer("Message à %s" % s.ami, "80 lettres au plus, affiché en haut de son écran", 620.0, 330.0)
	var envoyer := func(t: String) -> void:
		if s.dire(t):
			p.fermer()
	var e := _saisie(p, p.corps(), "Votre message", "", "", 80)
	e.text_submitted.connect(envoyer)
	var g := HFlowContainer.new()
	p.corps().add_child(g)
	for t: String in PHRASES:
		g.add_child(p._bouton(t, envoyer.bind(t)))
	p.bouton_pied("Fermer", p.fermer)
	p.bouton_pied("Envoyer", func() -> void: envoyer.call(e.text))
	Interface.ouvrir(p)
	if not Reglages.manette_active:
		(func() -> void:
			if is_instance_valid(e):
				e.grab_focus()).call_deferred()
	return p


static func _saisie(_p: Panneau, c: VBoxContainer, libelle: String, valeur: String, exemple: String, longueur: int) -> LineEdit:
	var h := HBoxContainer.new()
	var t := Label.new()
	t.text = libelle
	t.custom_minimum_size = Vector2(150, 0)
	h.add_child(t)
	var e := LineEdit.new()
	e.name = "Saisie"
	e.text = valeur
	e.placeholder_text = exemple
	e.max_length = longueur
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.custom_minimum_size = Vector2(0, 38)
	h.add_child(e)
	c.add_child(h)
	return e
