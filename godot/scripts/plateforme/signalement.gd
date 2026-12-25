class_name Signalement
extends RefCounted
## « Signaler un problème » (menu principal, pause) : dit la version, ouvre le dossier du joueur et prépare une copie à joindre à un message
## (journal, partie, réglages, machine). RIEN N'EST ENVOYÉ : le jeu écrit un fichier, le joueur en fait ce qu'il veut.
## La copie ne contient ni nom d'utilisateur, ni dossier personnel, ni prénom, ni adresse de partie à deux.
##
## Arrêt brutal : un fichier témoin existe tant que le jeu tourne et disparaît quand il se ferme bien. S'il est encore là au
## lancement, la séance d'avant s'est arrêtée brutalement : le menu principal le dit une fois.

const DOSSIER := "user://signalements"
const TEMOIN := "user://seance_en_cours.txt"
const PARTIES := ["user://sauvegarde.json", "user://sauvegarde.json.bak", "user://constructeur.json", "user://bureau_libre.json"]
const JOURNAUX_GARDES := 2             ## celui de cette séance et celui d'avant
const DEBUT_JOURNAL := 20000           ## octets : le début dit la version et la carte…
const FIN_JOURNAL := 400000            ## … la fin dit ce qui vient de se passer
const COPIES_GARDEES := 5

static var temoin := TEMOIN            ## les tests ont le leur
static var dossier := DOSSIER
static var arret := ""                 ## version et date de la séance interrompue ; vidé dès que le joueur a été prévenu
static var ouvrir_dossier := true      ## faux dans les tests : aucun gestionnaire de fichiers
static var _suivie := false


# ═══════════ Arrêt brutal ═══════════

## Appelé par le jeu quand il est la scène lancée (ni test, ni capture).
static func suivre(jeu: Jeu) -> void:
	if not _suivie:
		_suivie = true
		debut_de_seance()
	jeu.tree_exiting.connect(func() -> void:
		if Fermeture.en_cours:                      # et non une scène rechargée pour une nouvelle partie
			fin_de_seance())


static func debut_de_seance() -> void:
	arret = FileAccess.get_file_as_string(temoin).strip_edges() if FileAccess.file_exists(temoin) else ""
	var f := FileAccess.open(temoin, FileAccess.WRITE)
	if f:
		f.store_string("%s, le %s" % [VersionJeu.texte(), Time.get_datetime_string_from_system(false, true)])


static func fin_de_seance() -> void:
	if FileAccess.file_exists(temoin):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temoin))


## Au menu principal : une seule fois après un arrêt brutal.
static func proposer_apres_arret() -> void:
	if arret == "":
		return
	var quand := arret
	arret = ""
	var p := Panneau.creer("Le jeu s'est arrêté brutalement", "La dernière fois", 680.0, 320.0)
	p.texte(p.corps(), "Votre partie est enregistrée toutes les 30 secondes : vous pouvez continuer.\n\nVoulez-vous préparer une copie du journal et de la partie, pour nous aider à trouver la cause ? Rien n'est envoyé : vous choisissez à qui la donner.")
	p.bouton_pied("Préparer la copie…", func() -> void:
		p.fermer()
		Interface.ouvrir(panneau(quand)))
	p.bouton_pied("Non, merci", p.fermer, true)
	Interface.ouvrir(p)


# ═══════════ Panneau ═══════════

static func panneau(seance_arretee := "") -> Panneau:
	var p := Panneau.creer("Signaler un problème", "Version " + VersionJeu.texte(), 760.0, 460.0)
	p.texte(p.corps(), "Racontez ce que vous faisiez et ce qui s'est passé, et joignez la copie à votre message.\n\n[b]La copie contient[/b] le journal du jeu, votre partie, vos réglages, le nom de votre carte graphique et celui de votre système.\n[b]Elle ne contient pas[/b] votre nom d'utilisateur, vos dossiers, ni les prénoms et adresses de la partie à deux.\n\nRien n'est envoyé : le jeu prépare un fichier, vous en faites ce que vous voulez.")
	var etat := p.texte(p.corps(), "")
	etat.set_meta("etat", true)
	p.bouton_pied("Préparer la copie", func() -> void:
		var chemin := preparer(seance_arretee)
		if chemin == "":
			etat.text = "[color=#ffb199]La copie n'a pas pu être écrite : disque plein ou dossier protégé.[/color]"
			return
		etat.text = "[b]Copie prête :[/b] %s, dans le dossier « signalements »." % chemin.get_file()
		_montrer(chemin), true)
	p.bouton_pied("Ouvrir le dossier du jeu", func() -> void: _montrer("user://"))
	p.bouton_pied("Fermer", p.fermer)
	return p


static func _montrer(chemin: String) -> void:
	if ouvrir_dossier and OS.shell_show_in_file_manager(ProjectSettings.globalize_path(chemin), true) != OK:
		Interface.notifier("Le dossier ne s'ouvre pas ici. Cherchez le dossier « BureauEtudesAuto » de vos données.", "attention")


# ═══════════ Copie ═══════════

## Écrit la copie et rend son chemin, "" si c'est impossible.
static func preparer(seance_arretee := "") -> String:
	Sauvegarde.terminer_ecriture()
	DirAccess.make_dir_recursive_absolute(dossier)
	_ranger()
	var chemin := "%s/Probleme_%s_%s.zip" % [dossier, VersionJeu.numero(), Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")]
	var contenu := fichiers(seance_arretee)
	var z := ZIPPacker.new()
	if z.open(chemin) != OK:
		return ""
	var bon := true
	for nom: String in contenu:
		bon = z.start_file(nom) == OK and z.write_file((contenu[nom] as String).to_utf8_buffer()) == OK and bon
		z.close_file()
	bon = z.close() == OK and bon
	if not bon:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))
	return chemin if bon else ""


## Nom → texte, déjà débarrassé de ce qui est personnel.
static func fichiers(seance_arretee := "") -> Dictionary:
	var r := {}
	var l := ["%s %s" % [VersionJeu.nom(), VersionJeu.texte()], "Copie préparée le " + Time.get_datetime_string_from_system(false, true)]
	if seance_arretee != "":
		l.append("Arrêt brutal de la séance : " + seance_arretee)
	l.append("Godot " + str(Engine.get_version_info().string))
	l.append_array(EssaiFluidite.machine())
	r["resume.txt"] = sans_chemins("\n".join(l)) + "\n"
	for j in journaux():
		r["journal/" + j.get_file()] = nettoyer(_extrait(j))
	for f: String in PARTIES:
		if FileAccess.file_exists(f):
			r["partie/" + f.get_file()] = _sans_prenoms(sans_chemins(FileAccess.get_file_as_string(f)))
	var cfg := ConfigFile.new()
	if cfg.load(Reglages.FICHIER) == OK:
		if cfg.has_section("reseau"):                # prénom, adresse de l'autre joueur, identifiant
			cfg.erase_section("reseau")
		r["reglages.cfg"] = sans_chemins(cfg.encode_to_text())
	return r


## Les derniers journaux, du plus récent au plus ancien : après un arrêt brutal, le sien est l'avant-dernier.
static func journaux() -> Array[String]:
	var d := str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log")).get_base_dir()
	var l: Array[String] = []
	if DirAccess.dir_exists_absolute(d):
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".log"):
				l.append(d + "/" + f)
	l.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
	return l.slice(0, JOURNAUX_GARDES)


static func _extrait(chemin: String) -> String:
	var f := FileAccess.open(chemin, FileAccess.READ)
	if f == null:
		return "Journal illisible (%s)." % error_string(FileAccess.get_open_error())
	if f.get_length() <= DEBUT_JOURNAL + FIN_JOURNAL:
		return f.get_buffer(f.get_length()).get_string_from_utf8()
	var debut := f.get_buffer(DEBUT_JOURNAL).get_string_from_ascii()
	f.seek(f.get_length() - FIN_JOURNAL)
	var fin := f.get_buffer(FIN_JOURNAL)
	while not fin.is_empty() and fin[0] & 0xC0 == 0x80:       # pas de coupure au milieu d'une lettre accentuée
		fin = fin.slice(1)
	return debut + "\n\n[… milieu du journal retiré …]\n\n" + fin.get_string_from_utf8()


static func _ranger() -> void:
	var l := Array(DirAccess.get_files_at(dossier)).filter(func(f: String) -> bool: return f.begins_with("Probleme_") and f.ends_with(".zip"))
	l.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(dossier + "/" + a) < FileAccess.get_modified_time(dossier + "/" + b))
	for f: String in l.slice(0, maxi(0, l.size() - COPIES_GARDEES + 1)):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dossier + "/" + f))


# ═══════════ Ce qui est personnel ═══════════

## Journal : dossiers, nom d'utilisateur, nom de l'ordinateur, prénoms, adresses.
static func nettoyer(t: String, noms: Array = noms_machine()) -> String:
	t = sans_chemins(t)
	for n: String in noms:
		t = _mot("(?i)", n).sub(t, "<joueur>", true)
	t = _sans_prenoms(t)
	return RegEx.create_from_string("(?<![\\d.])((25[0-5]|2[0-4]\\d|1?\\d?\\d)\\.){3}(25[0-5]|2[0-4]\\d|1?\\d?\\d)(?![\\d.])").sub(t, "<adresse>", true)


## Le dossier personnel, tel quel et tel que Windows, macOS ou Linux l'écrivent (barres simples, doublées ou droites).
static func sans_chemins(t: String) -> String:
	for v: String in ["USERPROFILE", "HOME"]:
		var d := OS.get_environment(v).replace("\\", "/").trim_suffix("/")
		if d.length() > 3:
			t = RegEx.create_from_string("(?i)" + "[\\\\/]+".join(Array(d.split("/")).map(_exact))).sub(t, "<dossier personnel>", true)
	return RegEx.create_from_string("(?i)([a-z]:[\\\\/]+(?:Users|Documents and Settings)|(?<![\\w.])/(?:home|Users))[\\\\/]+[^\\\\/\"'\\r\\n:*?<>|]+").sub(t, "$1/<joueur>", true)


static func noms_machine() -> Array:
	var l := []
	for v: String in ["USERNAME", "USER", "LOGNAME", "COMPUTERNAME", "HOSTNAME"]:
		var n := OS.get_environment(v)
		if n.length() >= 3 and not n.to_lower() in l and not n.to_lower() in ["root", "user", "deck"]:       # « deck » : le même pour tous les Steam Deck
			l.append(n.to_lower())
	return l


## Prénoms de la partie à deux, sans toucher aux clés de la partie enregistrée.
static func _sans_prenoms(t: String) -> String:
	for n: String in [Reglages.prenom] + Reglages.prenoms_connus:
		if n.length() >= 3 and n != "Joueur":
			t = _mot("", n, "(?!\"\\s*:)").sub(t, "<prénom>", true)
	return t


static func _mot(options: String, n: String, suite := "") -> RegEx:
	return RegEx.create_from_string(options + "(?<![\\p{L}\\d_])" + _exact(n) + "(?![\\p{L}\\d_])" + suite)


static func _exact(n: String) -> String:
	return RegEx.create_from_string("[^\\p{L}\\d_]").sub(n, "\\$0", true)
