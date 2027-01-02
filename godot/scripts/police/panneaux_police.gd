class_name PanneauxPolice
extends RefCounted
## Panneaux de la police (js/62 : ouvrirDialogue, avisHtml) : contrôle (le joueur répond au policier) et avis de contravention.


static func _points(n: int) -> String:
	return "%d point%s" % [n, "s" if n > 1 else ""]


## À deux, chez l'hôte : l'amende et les points sont ceux de cette partie-là (Partie.prelever ne prend rien à un invité, et son dossier à lui
## revient quand il rentre). "" quand on joue dans sa partie.
static func chez_ami(jeu: Jeu) -> String:
	return "[color=#7fe08a]%s[/color]" % phrase_ami(jeu) if Partie.invite else ""


static func phrase_ami(jeu: Jeu) -> String:
	if not Partie.invite:
		return ""
	var nom := jeu.atelier.nom_ami if jeu.atelier.nom_ami != "" else "votre ami"
	return "Cette amende et ces points restent dans la partie %s : rien n'est pris dans la vôtre, ni argent, ni point." % OutilsBE.de(nom)


static func controle(a: AffairePolice) -> Panneau:
	var p := Panneau.creer("Contrôle de police", "", 760.0, 520.0)
	p.fermeture_echap = false
	var intro := "« Bonjour, contrôle de police. Vous avez commis une infraction. Voici ce que j'ai constaté : »"
	if a.niveau > 1:
		intro = "« Vous avez refusé de vous arrêter. Permis de conduire et carte grise (papiers de la voiture), s'il vous plaît. »"
	elif a.motif != "":
		intro = "« Bonjour, contrôle de police. Votre véhicule n'est pas conforme, voici ce que j'ai constaté : »"
	p.texte(p.corps(), "[i]%s[/i]" % intro)
	var t := a.total()
	for l: Dictionary in t.lignes:
		p.ligne(p.corps(), "• " + l.texte, Partie.euros(l.montant) + (", " + _points(l.points) if l.points else ""))
	if a.frais:
		p.ligne(p.corps(), "• Frais de procédure (poursuite)", Partie.euros(BaremePolice.FRAIS_POURSUITE))
	p.texte(p.corps(), "Total : [b]%s[/b] · %s du permis (vous en avez %d sur %d)." % [Partie.euros(t.montant), _points(t.points), a.police.dossier.points, BaremePolice.POINTS_MAX])
	if chez_ami(a.police.jeu) != "":
		p.texte(p.corps(), chez_ami(a.police.jeu))
	# ce que chaque réponse peut changer, dit avant de choisir (AffairePolice.repondre)
	for r: Array in [["cooperer", "Coopérer : « Vous avez raison, je paie. »"],
			["contester", "Contester : « Je n'étais pas en infraction. »\n" + ("Vous avez fui : ce sera refusé, et l'amende montera de 30 %." if a.niveau > 1 else "Si c'est accepté, plus d'amende ; si c'est refusé, elle monte de 30 %.")],
			["excuser", "S'excuser : « Pardon, je n'ai pas fait attention. »\n" + ("Vous avez fui : cela ne changera rien." if a.niveau > 1 else "L'amende baisse de 10 à 20 %.")]]:
		var b := p._bouton(r[1], a.repondre.bind(r[0]))
		if r[0] == "cooperer":
			b.set_meta("principal", true)
		p.corps().add_child(b)
	return p


static func avis(d: Dictionary, phrase: String, conseils: Array, solde: int, chez := "") -> Panneau:
	var p := Panneau.creer("Avis de contravention", "", 760.0, 460.0)
	p.texte(p.corps(), "[i]%s[/i]" % phrase)
	carte_avis(p, p.corps(), d)
	p.texte(p.corps(), "Solde du permis : [b]%d/%d[/b]" % [solde, BaremePolice.POINTS_MAX])
	if chez != "":
		p.texte(p.corps(), chez)
	if not conseils.is_empty():
		p.texte(p.corps(), "[b]À faire[/b] : %s Un contrôle technique à jour réduit l'amende de moitié." % " ".join(conseils))
	p.bouton_pied("Prendre l'avis", p.fermer, true)
	return p


## Onglet « Amendes » du carnet (js/62 : ouvrirAmendes).
static func amendes(p: Panneau, d: DossierPolice) -> void:
	var o := p.onglet("Amendes")
	p.texte(o, "Permis à points : [b]%d/%d[/b]" % [d.points, BaremePolice.POINTS_MAX])
	if d.points <= 0:
		p.texte(o, "[b]Permis invalidé[/b] : plus aucun point. Chaque contrôle sera plus lourd. Un point revient après sept jours sans infraction.")
	elif d.points < BaremePolice.POINTS_MAX:
		p.texte(o, "Un point revient après sept jours sans infraction.")
	if not d.dettes.is_empty():
		var du := 0.0
		for x: Dictionary in d.dettes:
			du += x.montant
		p.texte(o, "[color=#fbb83f]%d amende%s à recevoir par courrier : %s.[/color]" % [d.dettes.size(), "s" if d.dettes.size() > 1 else "", Partie.euros(du)])
	if d.avis.is_empty():
		p.texte(o, "Aucun avis de contravention.")
	for a: Dictionary in d.avis:
		carte_avis(p, o, a)


static func carte_avis(p: Panneau, dans: Container, d: Dictionary) -> void:
	var lignes := []
	for m: String in d.motifs:
		lignes.append(["• " + m, ""])
	lignes.append(["Montant", Partie.euros(d.montant)])
	lignes.append(["Retrait", _points(int(d.points))])
	p.carte(dans, "%s · %s" % [d.no, d.statut], "Jour %d, %s · %s" % [int(d.jour), d.heure, d.lieu], lignes, [],
		Color(0.95, 0.6, 0.2) if d.montant > 0.0 else Color(0.4, 0.85, 0.45))
