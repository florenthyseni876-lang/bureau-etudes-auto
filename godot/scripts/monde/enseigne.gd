class_name Enseigne
extends RefCounted
## Enseignes et panneaux lisibles (js/40 : signTex, js/45c : signDraw, js/45g : hang) : caisson coloré, liseré, texte en
## Label3D (net à toutes les distances, sans texture à dessiner). Aucune marque : le nom du lieu et un sous-titre.

## Panneau plat contre un mur ou suspendu : fond, liseré, titre et sous-titre. Le nœud renvoyé regarde vers +z local
## (le texte se lit depuis +z). `lumineux` : le fond s'éclaire un peu la nuit (matériau émissif partagé).
static func creer(parent: Node3D, titre: String, sous_titre: String, fond: Color, encre: Color, largeur: float, hauteur: float, lumineux: bool = true, distance: float = 140.0) -> Node3D:
	var racine := Node3D.new()
	racine.name = "Enseigne"
	parent.add_child(racine)
	var caisson := Outils3D.boite(racine, Vector3(largeur + 0.08, hauteur + 0.08, 0.16), Vector3(0, 0, -0.08), Outils3D.materiau(Color(0.12, 0.13, 0.15), 0.6, 0.3))
	caisson.visibility_range_end = distance
	var face := Outils3D.boite(racine, Vector3(largeur, hauteur, 0.02), Vector3(0, 0, 0.01), Outils3D.materiau(fond, 0.5, 0.0, 0.35 if lumineux else 0.0))
	face.visibility_range_end = distance
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# liseré de la couleur du texte (quatre fines baguettes)
	var mat_lisere := Outils3D.materiau(encre, 0.5, 0.0, 0.3 if lumineux else 0.0)
	var e := hauteur * 0.035
	var m := hauteur * 0.08
	for s: float in [-1.0, 1.0]:
		var b := Outils3D.boite(racine, Vector3(largeur - 2.0 * m, e, 0.01), Vector3(0, s * (hauteur * 0.5 - m), 0.025), mat_lisere)
		b.visibility_range_end = minf(distance, 75.0)   # trop fin de loin : il scintille
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var c := Outils3D.boite(racine, Vector3(e, hauteur - 2.0 * m, 0.01), Vector3(s * (largeur * 0.5 - m), 0, 0.025), mat_lisere)
		c.visibility_range_end = minf(distance, 75.0)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var haut_titre := hauteur * (0.46 if sous_titre != "" else 0.56)
	if lumineux:
		encre = Color(encre.r * 1.5, encre.g * 1.5, encre.b * 1.5)   # lettres lumineuses : lisibles de loin la nuit
	var t := texte(racine, titre, encre, haut_titre, largeur * 0.86, distance)
	t.position = Vector3(0, hauteur * (0.1 if sous_titre != "" else 0.0), 0.03)
	if sous_titre != "":
		var st := texte(racine, sous_titre, encre, hauteur * 0.17, largeur * 0.86, distance * 0.6)
		st.position = Vector3(0, -hauteur * 0.26, 0.03)
	return racine


## Texte 3D d'une hauteur de capitale donnée (m), réduit si besoin pour tenir dans `largeur_max`.
static func texte(parent: Node3D, t: String, couleur: Color, haut: float, largeur_max: float = 0.0, distance: float = 80.0) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = 64
	l.outline_size = 0
	l.modulate = couleur
	l.shaded = false
	l.double_sided = false
	l.no_depth_test = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# une police de 64 px a des capitales d'environ 46 px : pixel_size = hauteur voulue / 46
	l.pixel_size = haut / 46.0
	if largeur_max > 0.0:
		var police := l.get_font() if l.get_font() else ThemeDB.fallback_font
		var largeur := police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * l.pixel_size
		if largeur > largeur_max:
			l.pixel_size *= largeur_max / largeur
	l.visibility_range_end = distance
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(l)
	return l
