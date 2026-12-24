class_name PanneauxPlateforme
extends RefCounted
## Panneaux « Succès » et « Crédits » (lot 14), ouverts depuis le menu principal et le menu Échap.


static func succes(jeu: Jeu) -> Panneau:
	var s := jeu.get_node("Succes") as Succes
	var l := s.liste()
	var faits := l.filter(func(x: Dictionary) -> bool: return x.acquis).size()
	var p := Panneau.creer("Succès", "%d sur %d" % [faits, l.size()], 760.0)
	if s.partie_d_essai():
		p.texte(p.corps(), "[color=#fbb83f]Le mode administrateur a servi dans cette partie : elle ne donne plus de succès. Une nouvelle partie en donne.[/color]")
	# les obtenus d'abord
	for acquis: bool in [true, false]:
		for x: Dictionary in l:
			if x.acquis != acquis:
				continue
			var lignes := []
			if acquis:
				lignes.append(["Obtenu", "%s/%s/%s" % [x.date.substr(8, 2), x.date.substr(5, 2), x.date.substr(0, 4)]])
			elif x.objectif > 0:
				lignes.append(["Progression", "%d / %d" % [x.valeur, x.objectif]])
			p.carte(p.corps(), x.nom, x.texte, lignes, [], Interface.COULEUR_ACCENT if acquis else Color(1, 1, 1, 0.15))
	p.bouton_pied("Fermer", p.fermer, true)
	return p


static func credits() -> Panneau:
	var p := Panneau.creer("Crédits", MenuPrincipal.TITRE + " · " + MenuPrincipal.SOUS_TITRE, 820.0)
	var o := p.onglet("Le jeu")
	p.texte(o, "[b]%s[/b]\nVille, voitures, personnages, sons et textes créés pour le jeu : tout est généré par le jeu lui-même, sans image ni enregistrement extérieur." % MenuPrincipal.TITRE)
	p.texte(o, "[b]Voitures[/b]\nLes noms de modèles réels servent seulement à les désigner. Le jeu n'est affilié à aucun constructeur ; les marques citées appartiennent à leurs propriétaires. Garages, concessions et personnages sont fictifs.")
	p.texte(o, "[b]Moteur[/b]\nGodot Engine %s, logiciel libre sous licence MIT." % Engine.get_version_info().string)
	# la licence MIT de Godot demande que son texte accompagne le jeu
	var m := p.onglet("Licence de Godot")
	p.texte(m, Engine.get_license_text().replace("[", "[lb]"))
	var f := p.onglet("Police des symboles")
	p.texte(f, FileAccess.get_file_as_string("res://ressources/noyau/symboles_licence.txt").replace("[", "[lb]"))
	var t := p.onglet("Composants libres")
	p.texte(t, "Godot utilise les composants libres suivants :")
	for c: Dictionary in Engine.get_copyright_info():
		var auteurs: Array[String] = []
		for partie: Dictionary in c.parts:
			auteurs.append("%s (%s)" % [", ".join(partie.copyright), partie.license])
		p.ligne(t, str(c.name), "")
		p.texte(t, "[color=#ffffff99]%s[/color]" % " ; ".join(auteurs).replace("[", "[lb]"))
	p.bouton_pied("Fermer", p.fermer, true)
	return p
