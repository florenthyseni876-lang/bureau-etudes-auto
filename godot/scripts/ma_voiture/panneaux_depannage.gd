class_name PanneauxDepannage
extends RefCounted
## Dialogue avec l'automobiliste en panne (js/63 : dialogue) : l'aider ou non, examiner, puis choisir quoi faire.

const EXAMENS := {"ecoute": "Essayer de démarrer, écouter", "capot": "Regarder sous le capot", "tour": "Faire le tour de la voiture", "valise": "Brancher la valise"}


static func dialogue(d: Depannage, message: String = "") -> Panneau:
	if d.actif.is_empty():
		return null
	if not d.ordre().is_empty():
		var t := Panneau.creer("Dépannage : " + str(d.actif.nom), "Travail en cours", 700.0, 380.0)
		var raison := d.jeu.atelier.pret_a_rendre(d.ordre())
		t.texte(t.corps(), "« Ça avance ? »\n\n%s" % ("Le travail est fini : « Rendre la voiture » à la portière." if raison == "" else raison))
		if d.triangle_possible():
			t.bouton_pied("Poser mon triangle", func() -> void:
				d.poser_triangle()
				t.fermer()
				dialogue(d))
		t.bouton_pied("Renoncer (sans pénalité)", func() -> void:
			t.fermer()
			d.abandonner())
		t.bouton_pied("Je continue", t.fermer, true)
		Interface.ouvrir(t)
		return t
	var a := d.actif
	var pn := d.panne()
	if a.etat == "attend":
		var p := Panneau.creer("Automobiliste en panne", str(a.nom), 700.0, 420.0)
		p.texte(p.corps(), "« %s »\n\n[color=#c8ccd2]Rien ne vous oblige à vous arrêter.[/color]" % pn.txt)
		p.bouton_pied("Désolé, je ne peux pas", func() -> void:
			p.fermer()
			d.refuser())
		p.bouton_pied("Je m’en occupe", func() -> void:
			a.etat = "aide"
			p.fermer()
			dialogue(d), true)
		Interface.ouvrir(p)
		return p
	var p := Panneau.creer("Dépannage : " + str(a.nom), "%s %s" % [a.marque, a.modele], 780.0)
	var c := p.corps()
	var refaire := func(t: String) -> void:
		p.fermer()
		dialogue(d, t)
	p.texte(c, "« %s »" % pn.txt)
	if message != "":
		p.texte(c, "[color=#ffd466]%s[/color]" % message)
	for k: String in a.indices:
		p.carte(c, EXAMENS[k], d.indice(k), [], [], Color("4aa86a"))
	var examens := []
	for k: String in EXAMENS:
		if (a.indices as Array).has(k) or (k == "valise" and not d.jeu.atelier.inventaire.a_outil("valise")):
			continue
		examens.append([EXAMENS[k], func() -> void:
			d.examiner(k)
			refaire.call("")])
	if not examens.is_empty():
		p.carte(c, "Diagnostic", "Trouvez la cause avant de réparer.", [], examens)
	var suite := [["Appeler une dépanneuse pour lui", func() -> void:
		p.fermer()
		d.depanneuse()]]
	if d.triangle_possible():
		suite.push_back(["Poser mon triangle", func() -> void:
			d.poser_triangle()
			refaire.call("« Ah, merci, je me sens plus en sécurité. »")])
	if not (pn.garage as Array).is_empty():
		suite.push_front(["Remorquer à mon garage", func() -> void:
			var non := d.remorquer()
			if non != "" and not d.actif.is_empty():
				refaire.call(non)
			else:
				p.fermer()])
	var nom: String = "Réparer (diagnostiquez d’abord)"
	if d.diagnostique():
		nom = {"job": "Réparer sur place", "remorque": "Trop grave pour la route"}.get(pn.mode, "")
		if pn.mode == "procedure":
			nom = str(ProcedureGuidee.PROCS[pn.proc].nom)
	p.carte(c, "Que faire ?", "", [], [[nom, func() -> void:
		if pn.mode == "procedure":
			p.fermer()
		var non := d.reparer()
		if non != "":
			refaire.call(non)
		elif pn.mode == "job":
			p.fermer(), d.diagnostique()]] + suite, Color("ffb800"))
	p.bouton_pied("Le laisser se débrouiller", func() -> void:
		p.fermer()
		d.refuser())
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p
