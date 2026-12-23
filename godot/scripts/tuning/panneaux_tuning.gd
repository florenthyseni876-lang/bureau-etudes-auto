class_name PanneauxTuning
extends RefCounted
## Fenêtres de la personnalisation (js/58 §6 et §7) : accueil des ateliers, menu avec aperçu 3D en direct, banc de puissance,
## fiche de la voiture (carnet). Tout passe par Tuning ; rien n'est gardé ici.

const VERT := "#3ccf6a"
const ORANGE := "#ff8a4a"
const TAILLES := [14, 15, 16, 17, 18, 19, 20]


# ═══════════ Accueil d'un atelier ═══════════

static func accueil(t: Tuning, zone: String) -> void:
	var cp := t.capacites(zone)
	var p := Panneau.creer(str(Monde.zone(zone).get("nom", "Atelier")), "Taux horaire %s" % Partie.euros(cp.taux))
	var c := p.corps()
	p.texte(c, "Le préparateur sport et rallye : reprogrammation, échappements, turbo, freins, suspension. Le banc de puissance est au fond de l’atelier." if zone == "tune1"
		else "L’atelier de style et de carrosserie : cabine de peinture, films, jantes, kits et ailerons.")
	var id: String = Tuning.EMPLOIS.find_key(zone)
	var rouvrir := func() -> void:
		p.fermer()
		accueil(t, zone)
	if t.zone_travail() == zone:
		p.carte(c, "Vous travaillez ici", "Les clients arrivent de 8 h à 19 h et se garent dans la cour : allez leur parler, puis suivez les étapes au poste de travail.", [], [["Démissionner", func() -> void:
			t.carriere.demissionner()
			rouvrir.call()]], Color("4aa86a"))
	elif not cp.owner:
		var req: Dictionary = ReglesCarriere.emploi(id).get("req", {})
		var ok := ReglesCarriere.tout_ok(req, t.carriere.profil())
		var garde := " Vous gardez votre garage : on peut être patron et travailler ici." if not t.carriere.garages_possedes().is_empty() else ""
		p.carte(c, "Se faire embaucher : " + str(ReglesCarriere.emploi(id).nom).to_lower(), "La moitié de la main-d’œuvre et les pourboires sont pour vous. Cet emploi remplace votre emploi actuel.%s\n%s" % [garde, PanneauxCarriere._conditions_simples(t.carriere, req)], [],
			[["Se faire embaucher", func() -> void:
				t.embaucher(zone)
				Interface.notifier("Vous êtes embauché : %s. Les clients vont arriver." % ReglesCarriere.emploi(id).lieu, "bien")
				rouvrir.call(), ok]])
	for o: Dictionary in t.clients.de_zone(zone):
		if o.status != "arrive":
			p.carte(c, "%s · %s" % [o.client, o.nom], str(o.label), [], [["Voir la commande", func() -> void:
				p.fermer()
				PanneauxClientsTuning.poste(t.clients, o)]], Color("ffb800"))
	carte_atelier(t, p, c, zone)
	if not Immobilier.bien(zone).is_empty():
		p.carte(c, "Le bâtiment", "", [], [["Mon bâtiment" if cp.owner else "Acheter l’atelier", func() -> void:
			p.fermer()
			PanneauxImmo.fiche(t.carriere, zone)]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)


## Carte « Personnalisation » d'un atelier ou d'un garage à soi (aussi au comptoir de l'atelier).
static func carte_atelier(t: Tuning, p: Panneau, dans: Container, zone: String) -> void:
	var cp := t.capacites(zone)
	if not cp.any and not cp.owner:
		return
	var boutons := []
	if cp.any:
		boutons.append(["Modifier ma voiture", func() -> void:
			var non := t.absente(zone)
			if non != "":
				Interface.notifier(non, "attention")
				return
			p.fermer()
			menu(t, zone)])
	if cp.any and not t.panne().is_empty():
		boutons.append(["Réparer : %s (%s)" % [str(Tuning.PANNES[t.panne().id].nom).to_lower(), Partie.euros(t.prix_reparation(zone))], func() -> void:
			var non := t.reparer(zone)
			Interface.notifier(non if non != "" else "Votre voiture est réparée.", "attention" if non != "" else "bien")
			if non == "":
				p.fermer()])
	if cp.any and t.usure() >= 1.0:
		boutons.append(["Révision du moteur préparé (%s)" % Partie.euros(t.prix_revision(zone)), func() -> void:
			var non := t.reviser(zone)
			Interface.notifier(non if non != "" else "Révision faite : usure remise à zéro.", "attention" if non != "" else "bien")
			if non == "":
				p.fermer()])
	if cp.bench:
		boutons.append(["Banc de puissance", func() -> void: banc(t)])
	if cp.owner:
		for k: String in ["banc", "cabine"]:
			if not cp["bench" if k == "banc" else "booth"]:
				var e: Dictionary = Catalogues.tuning().equipements[k]
				boutons.append(["Installer : %s (%s)" % [str(e.nom).to_lower(), Partie.euros(e.prix)], func() -> void:
					var non := t.equiper(zone, k)
					Interface.notifier(non if non != "" else "%s : installation terminée." % e.nom, "attention" if non != "" else "bien")
					if non == "":
						p.fermer(), Partie.argent >= float(e.prix)])
	p.carte(dans, "Personnalisation", str(t.carriere.voiture_joueur().get("nom", t.jeu.voiture.nom_affiche)), [["État", etat_court(t)]], boutons, Color("ffb800"))


static func etat_court(t: Tuning) -> String:
	var n: int = t.cfg().p.size() + int(t.cfg().paint != null) + int(t.cfg().wrap != null) + int(t.cfg().wheels != null)
	return "d’origine" if n == 0 else "%d modification%s" % [n, "s" if n > 1 else ""]


# ═══════════ Menu avec aperçu ═══════════

## Ouvre le menu ; renvoie le panneau (son `get_meta("menu")` : MenuTuning, pour les tests).
static func menu(t: Tuning, zone: String) -> Panneau:
	var m := MenuTuning.new()
	return m.ouvrir(t, zone)


# ═══════════ Banc de puissance ═══════════

static func banc(t: Tuning, cfg: Dictionary = {}) -> Panneau:
	var apres := cfg if not cfg.is_empty() else t.cfg()
	var vide := ReglesTuning.config_vide()
	var a := ReglesTuning.courbes(t.modele(), vide)
	var b := ReglesTuning.courbes(t.modele(), apres)
	var s0 := ReglesTuning.bilan(t.modele(), vide)
	var s1 := ReglesTuning.bilan(t.modele(), apres)
	var p := Panneau.creer("Banc de puissance", str(Catalogues.voiture(t.modele()).get("nom_complet", "")), 760.0)
	p.corps().add_child(CourbesBanc.creer(a, b))
	p.texte(p.corps(), "[color=#c8ccd2]Trait plein : votre voiture. Pointillés : d’origine.[/color]")
	p.carte(p.corps(), "Résultats", "", [
		["Puissance maxi", "%d ch → %d ch (%d tr/min)" % [a.pic_ch, b.pic_ch, b.pic_ch_rpm]],
		["Couple maxi", "%d N·m → %d N·m (%d tr/min)" % [a.pic_nm, b.pic_nm, b.pic_nm_rpm]],
		["0 à 100 km/h", "%s s → %s s" % [virgule(s0.t100, 1), virgule(s1.t100, 1)]],
		["Poids", "%d kg → %d kg" % [s0.mass, s1.mass]],
		["Niveau sonore", "%d dB → %d dB" % [s0.db, s1.db]]])
	p.bouton_pied("Fermer", p.fermer, true)
	Interface.ouvrir(p)
	return p


static func virgule(x: float, n: int) -> String:
	return (("%." + str(n) + "f") % x).replace(".", ",")


# ═══════════ Fiche de la voiture ═══════════

static func lignes_montees(cfg: Dictionary) -> Array:
	var l := []
	for sl: String in ReglesTuning.ORDRE_PERF + ReglesTuning.ORDRE_STYLE:
		if cfg.p.has(sl):
			l.append([sl, str(ReglesTuning.piece(cfg.p[sl]).nom)])
	for k: String in ["paint", "wrap", "wheels"]:
		if cfg[k] != null:
			l.append([k, ReglesTuning.nom_element((cfg[k] as Dictionary).merged({"k": k}))])
	return l


static func fiche(t: Tuning, p: Panneau, dans: Container) -> void:
	var st := t.bilan()
	p.carte(dans, str(t.carriere.voiture_joueur().get("nom", t.jeu.voiture.nom_affiche)), "", [
		["Puissance et couple", "%d ch · %d N·m" % [st.ch, st.nm]], ["Poids", "%d kg" % st.mass],
		["0 à 100 km/h", "%s s" % virgule(st.t100, 1)], ["Vitesse maxi", "%d km/h" % st.vmax],
		["Fiabilité", "%d %%%s" % [roundi(t.fiabilite()), " · en panne : " + str(Tuning.PANNES[t.panne().id].nom).to_lower() if not t.panne().is_empty() else ""]], ["Contrôle technique", "valable encore %d jours" % t.jours_ct() if t.jours_ct() > 0 else "non passé"],
		["Conformité", "en règle" if st.legal.is_empty() else "%d point%s à corriger" % [st.legal.size(), "s" if st.legal.size() > 1 else ""]]])
	for x: Dictionary in st.legal:
		p.texte(dans, "[color=%s]%s[/color]\n%s" % [ORANGE, x.txt, x.fix])
	var l := lignes_montees(t.cfg())
	p.carte(dans, "Pièces montées", "" if not l.is_empty() else "Votre voiture est d’origine.", l.map(func(x: Array) -> Array: return [nom_emplacement(x[0]), x[1]]))
	p.carte(dans, "Ateliers de personnalisation", "Prépa Vallon pour le sport, l’Atelier Éclat pour le style, Rue des Ateliers.", [], Tuning.TAUX.keys().map(func(z: String) -> Array:
		return ["Aller à " + str(Monde.zone(z).court), func() -> void:
			p.fermer()
			Carte.instance.guider_vers(z)]))


static func nom_emplacement(sl: String) -> String:
	return {"paint": "Peinture", "wrap": "Film", "wheels": "Jantes"}.get(sl, Catalogues.tuning().emplacements.get(sl, sl))
