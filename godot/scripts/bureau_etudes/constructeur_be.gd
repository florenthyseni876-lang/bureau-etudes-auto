class_name ConstructeurBE
extends EntrepriseBE
## Carrière de constructeur à part (js/21 newGame, saveGame ; js/22 showHome) : une entreprise fondée en 1900, 1920, 1950, 1980 ou
## 2000, jouée depuis le menu principal. Elle a son propre fichier : la partie du mécanicien n'est ni lue ni touchée.
##
## Enregistrée après chaque trimestre passé, à la fermeture de chaque écran et toutes les 30 s (EcranBE).

const FICHIER := "user://constructeur.json"
const DIFFICULTES := [["fac", "Facile", "Plus de capital, moins de concurrents"], ["nor", "Normale", "L'équilibre prévu"], ["dur", "Difficile", "Capital réduit, concurrence rude"]]

static var fichier := FICHIER      ## les tests le remplacent


static func existe() -> bool:
	return FileAccess.file_exists(fichier) or FileAccess.file_exists(fichier + ".bak")


## La partie enregistrée, ou null (absente, abîmée, ou d'une version plus récente du jeu).
static func reprendre() -> ConstructeurBE:
	var d := Sauvegarde.lire_fichier(fichier)
	var e := ConstructeurBE.new()
	if not d.get("G") is Dictionary:
		return null
	e.lire(d.G)
	if e.G.is_empty():
		return null
	e.calculer()
	return e


## Nouvelle entreprise : o = {y, diff, co}. L'ancienne est rangée à côté (« …_precedente.json », une seule gardée).
static func fonder_a_part(o: Dictionary) -> ConstructeurBE:
	if existe():
		var a := ProjectSettings.globalize_path(fichier)
		DirAccess.rename_absolute(a if FileAccess.file_exists(fichier) else a + ".bak", a.get_basename() + "_precedente.json")
		if FileAccess.file_exists(fichier + ".bak"):
			DirAccess.remove_absolute(a + ".bak")
	var e := ConstructeurBE.new()
	e.nouvelle(o)
	e.accorder()
	e.calculer()
	MarketingBE.etat(e)
	CompetitionBE.etat(e)
	e.enregistrer()
	return e


func a_part() -> bool:
	return true


func enregistrer() -> void:
	if not Sauvegarde.ecrire_fichier(fichier, JSON.stringify({"G": ecrire(), "date": Time.get_datetime_string_from_system(false, true)})):
		Interface.notifier("Sauvegarde impossible : disque plein ou dossier protégé.", "attention")


## « Automobiles Nouvelles · T1 1900 · trésorerie 600 000 F · faillite » (js/22 homeContSub).
func resume() -> String:
	return "%s · %s %d · trésorerie %s%s" % [G.co, TRIMESTRES[int(G.q)], int(G.y), argent(float(G.cash)), " · faillite" if G.over else ""]


# ═══════════ Menu principal ═══════════

static func ouvrir(car: Carriere, projet: ConstructeurBE) -> void:
	EcranMarque.ouvrir(car, 0, projet)


## Continuer ou recommencer ; sans partie enregistrée, directement la fondation.
static func menu(car: Carriere) -> Panneau:
	if not existe():
		return fondation(car)
	var garde := reprendre()
	var p := Panneau.creer("Carrière de constructeur", "Fondez votre marque et menez-la de l'époque de votre choix jusqu'à nos jours.", 720.0, 400.0)
	if garde:
		p.carte(p.corps(), "Continuer", garde.resume(), [], [["Continuer", func() -> void:
			p.fermer()
			ouvrir(car, garde)]], Interface.COULEUR_ACCENT)
	else:
		p.carte(p.corps(), "Partie illisible", "Le fichier est abîmé, ou vient d'une version plus récente du jeu. Il n'est pas effacé : une nouvelle carrière le range à côté.")
	p.carte(p.corps(), "Nouvelle carrière", "Choisissez l'année, la difficulté et le nom de l'entreprise.", [], [["Nouvelle carrière", func() -> void:
		p.fermer()
		fondation(car)]])
	p.bouton_pied("Fermer", p.fermer)
	Interface.ouvrir(p)
	return p


## Nom, année de fondation, difficulté (js/22 homeNew).
static func fondation(car: Carriere) -> Panneau:
	var p := Panneau.creer("Nouvelle carrière de constructeur", "", 860.0, 660.0)
	var choix := {"y": 1900, "diff": "nor"}
	var c := p.corps()
	if existe():
		var a := p.texte(c, "[color=#ffb84d]Une carrière est déjà enregistrée : elle sera remplacée. Une copie est gardée à côté.[/color]")
		a.custom_minimum_size.y = 24.0
	var titre_ := func(t: String) -> void:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", 19)
		c.add_child(l)
	var rangee := func(k: String, l: Array) -> void:
		var groupe := ButtonGroup.new()
		for x: Array in l:
			var b := p._bouton(x[1], func() -> void: choix[k] = x[0])
			b.toggle_mode = true
			b.button_group = groupe
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.set_pressed_no_signal(choix[k] == x[0])
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			c.add_child(b)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	c.add_child(h)
	var nl := Label.new()
	nl.text = "Nom de l'entreprise"
	nl.add_theme_font_size_override("font_size", 19)
	h.add_child(nl)
	var nom := LineEdit.new()
	nom.max_length = 32
	nom.placeholder_text = "Automobiles Nouvelles"
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nom)
	titre_.call("Année de fondation")
	var departs: Dictionary = table("START")
	rangee.call("y", departs.keys().map(func(y: String) -> Array: return [int(y), "%s · %s. %s" % [y, departs[y].n, departs[y].d]]))
	titre_.call("Difficulté")
	rangee.call("diff", DIFFICULTES.map(func(x: Array) -> Array: return [x[0], "%s. %s" % [x[1], x[2]]]))
	p.bouton_pied("Retour", p.fermer)
	p.bouton_pied("Fonder l'entreprise", func() -> void:
		var co := " ".join(nom.text.split(" ", false))
		var faire := func() -> void:
			var e := fonder_a_part({"y": choix.y, "diff": choix.diff, "co": co if co != "" else "Automobiles Nouvelles"})
			p.fermer()
			ouvrir(car, e)
		if not existe():
			faire.call()
			return
		var garde := reprendre()
		var q := Panneau.creer("Remplacer votre carrière ?", "", 620.0, 300.0)
		q.texte(q.corps(), "%s sera remplacée. Une copie est gardée à côté, jusqu'à la prochaine nouvelle carrière." % ("Votre carrière en cours (%s)" % garde.resume() if garde else "La carrière enregistrée, illisible,"))
		q.bouton_pied("Annuler", q.fermer, true)
		q.bouton_pied("Remplacer et fonder", func() -> void:
			q.fermer()
			faire.call())
		Interface.ouvrir(q))
	Interface.ouvrir(p)
	return p
