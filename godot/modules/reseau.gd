extends ModuleDomaine
## Module « reseau » (lot 15) : jouer à deux (PartieADeux). Dort tant qu'on joue seul.

static var _deja_lance := false

var partie: PartieADeux


func _init() -> void:
	priorite = 96


func brancher() -> void:
	name = "ModuleReseau"
	partie = PartieADeux.new()
	partie.jeu = jeu
	jeu.add_child(partie)
	if TransportSteam.disponible():
		TransportSteam.service().connect("join_requested", _invitation)
		if jeu.reprendre_sauvegarde and not _deja_lance:
			_deja_lance = true              # une seule fois : pas de nouveau à chaque « Nouvelle partie »
			partie.suivre_invitation.call_deferred(TransportSteam.invitation_au_lancement(OS.get_cmdline_args()))
	elif TransportSteam.service():
		push_warning("Steam : jeu à deux par invitation indisponible (%s)" % " ; ".join(TransportSteam.manques(TransportSteam.service())))
	Sauvegarde.enregistrer_section("reseau", partie.paies.ecrire, partie.paies.lire)


## « Rejoindre la partie » dans la liste d'amis Steam.
func _invitation(salon: int, _ami: int) -> void:
	partie.suivre_invitation(TransportSteam.PREFIXE + str(salon))


func _exit_tree() -> void:
	var s := TransportSteam.service()
	if s and s.has_signal("join_requested") and s.is_connected("join_requested", _invitation):
		s.disconnect("join_requested", _invitation)
