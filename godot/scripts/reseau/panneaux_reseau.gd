class_name PanneauxReseau
extends RefCounted
## Fenêtre « Jouer à deux » (js/56 : MWNET.menu) : ouvrir sa partie, rejoindre celle de l'autre, quitter ; messages courts.

const VERT_PROPOSITION := Color("3cd36a")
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
			for z: String in s.associes.societes:
				var g: Dictionary = s.associes.societes[z]
				p.carte(c, g.nom, "Votre part : %s %% · solde du compte %s%s" % [_pct(g.pct), Partie.euros(g.compte), "\n[ Une proposition attend une réponse ]" if not g.prop.is_empty() else ""], [], [["Compte du garage", func() -> void: garage(s, z)]], Interface.COULEUR_ACCENT)
			for e: Dictionary in s.paies.engages:
				if not e.get("fait", false):
					p.texte(c, "Apport de %s mis de côté : réponse attendue." % Partie.euros(e.x))
			if not s.hote():
				p.texte(c, "[b]Pour commencer :[/b] allez au garage où travaille %s et accueillez un client au comptoir. Les étapes à suivre s'affichent à droite de l'écran." % s.ami)
			p.texte(c, "Les clients et le stock sont ceux %s ; chacun touche la paie des voitures qu'il rend et garde son expérience. " % ("de votre garage" if s.hote() else "du garage de %s" % s.ami) + ("" if s.hote() else "Votre propre partie est à l'abri : vous la retrouverez en partant. ")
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
		lignes.append(["Adresse", "aucun réseau trouvé : vérifiez la connexion"])
	if s.code != "":
		lignes.append(["Code", " ".join(s.code.split(""))])
	p.carte(c, "Votre partie est ouverte", "Donnez ceci à l'autre joueur : menu, « Jouer à deux », « Rejoindre ».", lignes, [["Fermer la partie", s.quitter]], PresenceAmi.VERT)
	p.texte(c, "Vous pouvez fermer cette fenêtre et jouer en attendant.\nCes adresses marchent sur le même réseau (même box). Si Windows demande une autorisation, acceptez-la pour les réseaux privés.")


# ═══════════ Garage à deux ═══════════

## Invité, à la porte d'un garage : le compte commun s'il est associé, sinon la proposition d'achat.
static func garage(s: PartieADeux, zone: String) -> Panneau:
	var a := s.jeu.atelier
	if a.ordres_de(zone).any(func(o: Dictionary) -> bool: return o.has("depot") and o.get("etat", "") != "depart"):
		return PanneauxAtelier.comptoir(a, zone)          # des voitures y sont déposées : on vient aider
	if not s.associes.societes.has(zone):
		return proposer_achat(s, zone)
	var i: Dictionary = s.associes.societes[zone]
	var p := Panneau.creer("Compte du garage · " + str(i.nom), "Chez %s · vous avez %s" % [i.hote, Partie.euros(Partie.argent)])
	decisions(p, p.corps(), i, "g", func(k: String, x: float, pour: String, prop: int) -> void:
		s.associes.demander(zone, k, x, pour, prop)
		p.fermer(), s.prenom)
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


## Cartes communes aux deux associés. `moi` : "h" ou "g" ; `demander.call(k, x, pour, prop)` ; `i` : Associes.image.
static func decisions(p: Panneau, c: Container, i: Dictionary, moi: String, demander: Callable, associe: String) -> void:
	var e := func(x: float) -> String: return Partie.euros(x)
	var noms := {"h": str(i.hote), "g": associe}
	p.carte(c, "Société à deux", "", [["Parts", "%s %s %% · %s %s %%" % [noms.h, _pct(100.0 - float(i.pct)), noms.g, _pct(float(i.pct))]],
		["Solde du compte", e.call(float(i.compte))]] + ([["Prêt du garage restant", e.call(float(i.pret))]] if float(i.pret) > 0.0 else []))
	var attente: bool = not i.prop.is_empty()
	if attente:
		var n := int(i.prop.n)
		var a_moi: bool = i.prop.par == moi
		p.carte(c, "Proposition en attente", "%s propose %s.%s" % [noms[i.prop.par], i.prop.txt, "\nEn attente de l'accord de votre associé." if a_moi else ""], [],
			[["Retirer", func() -> void: demander.call("ref", 0.0, "", n)]] if a_moi else [["Accepter", func() -> void: demander.call("acc", 0.0, "", n)], ["Refuser", func() -> void: demander.call("ref", 0.0, "", n)]], VERT_PROPOSITION)
	var tx: Dictionary = Societe.TAX
	for q: String in ["h", "g"]:
		var brut := float(i["sal_" + q])
		var b := []
		for x: float in [0.0, 1000.0, 2000.0, 3000.0]:
			b.append([e.call(x).replace(",00", ""), func() -> void: demander.call("sal", x, q, 0), not attente and x != brut])
		p.carte(c, "Salaire mensuel de %s" % noms[q], "Reçoit %s · le garage paie %s, cotisations comprises (salaire brut %s)" % [e.call(Societe.r2(brut * (1.0 - float(tx.chSal)))), e.call(Societe.r2(brut * (1.0 + float(tx.chPat)))), e.call(brut)] if brut > 0.0 else "Pas de salaire.", [], b)
	var payable := floorf(float(i.dist.payable))
	p.carte(c, "Dividendes", "Le bénéfice de l'année comptable, une fois l'impôt payé, se partage selon les parts. L'État en retient encore 30 %.",
		[["Bénéfice de l'année comptable", e.call(float(i.dist.benefice))], ["Impôt à payer dessus", e.call(float(i.dist["is"]))], ["À partager entre vous", e.call(float(i.dist.dist))]],
		[["Proposer la moitié (%s)" % e.call(floorf(payable / 2.0)), func() -> void: demander.call("div", floorf(payable / 2.0), "", 0), not attente and payable >= 2.0],
		["Proposer tout (%s)" % e.call(payable), func() -> void: demander.call("div", payable, "", 0), not attente and payable >= 1.0]])
	if not i.ops.is_empty():
		var ops: Array = i.ops.duplicate()
		ops.reverse()
		p.carte(c, "Dernières opérations", "", ops.map(func(o: Dictionary) -> Array: return ["Jour %d · %s" % [int(o.jour), o.motif], ("+ " if float(o.dx) > 0.0 else "− ") + e.call(absf(float(o.dx)))]))


## « 60 », « 66,67 ».
static func _pct(x: float) -> String:
	return String.num(Societe.r2(x), 2).replace(".", ",")


static func proposer_achat(s: PartieADeux, id: String) -> Panneau:
	var b := Immobilier.bien(id)
	return _apport(s, id, "Acheter à deux · %s" % b.nom, "Vous proposez votre apport à %s, qui répond par le sien. Le garage est acheté par une société commune : les parts suivent les apports, le reste du prix est emprunté. Il est géré dans %s." % [s.ami, "votre partie" if s.hote() else "la partie de %s" % s.ami],
		"Proposer à %s" % s.ami, func(x: float) -> String: return s.associes.proposer(id, x), "Annuler", Callable(), float(b.prix))


## L'autre joueur propose un achat : on répond par son apport, ou non.
static func repondre_achat(s: PartieADeux, id: String, son_apport: float) -> Panneau:
	var b := Immobilier.bien(id)
	return _apport(s, id, "Proposition d'achat à deux", "%s propose d'acheter %s à deux, avec un apport de %s. Quel est le vôtre ? Le reste est emprunté, les parts suivent les apports." % [s.ami, b.nom, Partie.euros(son_apport)],
		"Accepter", func(x: float) -> String: return s.associes.repondre(id, x), "Refuser", func() -> void: s.associes.repondre(id, 0.0), float(b.prix) - son_apport)


static func _apport(s: PartieADeux, id: String, titre: String, texte: String, oui: String, faire: Callable, non: String, refuser: Callable, reste: float) -> Panneau:
	var b := Immobilier.bien(id)
	var p := Panneau.creer(titre, "Prix : %s · vous avez %s" % [Partie.euros(float(b.prix)), Partie.euros(Partie.argent)], 720.0, 460.0)
	var c := p.corps()
	p.texte(c, texte)
	p.texte(c, "À vous deux, il faut apporter au moins %s (20 %% du prix)." % Partie.euros(Immobilier.apport(b)))
	if s.hote():                        # l'achat se fait dans notre partie : autant le savoir avant de dire oui
		var car := s.jeu.get_meta("carriere") as Carriere
		if not car.immo.conditions_ok(b):
			p.texte(c, "[color=#fbb83f]Pas encore possible, il vous manque : %s.[/color]" % ", ".join(ReglesCarriere.manquants(b.get("req", {}), car.profil())))
	var somme := _saisie(p, c, "Votre apport (€)", str(int(clampf(minf(floorf(float(b.prix) / 2.0), reste), 1.0, maxf(1.0, floorf(Partie.argent))))), "", 9)
	var g := HFlowContainer.new()
	c.add_child(g)
	for part: Array in [["10 % du prix", 0.1], ["20 %", 0.2], ["30 %", 0.3], ["50 %", 0.5]]:
		var x := roundf(float(b.prix) * part[1])
		var bt := p._bouton(part[0], func() -> void: somme.text = str(int(x)))
		bt.disabled = x > Partie.argent or x > reste
		g.add_child(bt)
	for pas: int in [-1000, 1000]:      # à la manette, sans clavier
		g.add_child(p._bouton("%s 1 000 €" % ("−" if pas < 0 else "+"), func() -> void:
			somme.text = str(int(clampf(float(int(somme.text) + pas), 1.0, maxf(1.0, minf(floorf(Partie.argent), reste)))))))
	var aller := func() -> void:
		var r := "Écrivez une somme en euros." if not somme.text.strip_edges().is_valid_int() else str(faire.call(float(int(somme.text))))
		if r != "":
			Interface.notifier(r, "attention")
			return
		p.set_meta("repondu", true)
		p.fermer()
	p.bouton_pied(non, p.fermer)
	p.bouton_pied(oui, aller)
	p.ferme.connect(func() -> void:
		if refuser.is_valid() and not p.has_meta("repondu") and s.a_deux():
			refuser.call())
	Interface.ouvrir(p)
	# la fenêtre peut surgir en pleine partie : le curseur est dans la case, aucun appui involontaire n'engage d'argent
	(func() -> void:
		if is_instance_valid(somme):
			somme.grab_focus()).call_deferred()
	return p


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
