class_name Devantures
extends RefCounted
## Devantures des commerces au pied des immeubles : boiserie peinte (piliers, bandeau, corniche), vitrine et porte dont
## l'intérieur est dessiné par facade.gdshader (style 6), store de toile rayé, nom peint et enseigne en drapeau.
## Tout va dans le maillage des façades du quartier : aucun appel de rendu de plus. Noms génériques, aucune marque.

const VITRINE := 6
const HAUT_VITRINE := 2.95
const LARGEUR_VOULUE := 7.0

## [nom, peinture de la boiserie, lettres, store (−1 : sans)]
const COMMERCES := [
	["BOULANGERIE", 0x7a3f1d, 0xf6e3b4, 0xc9762b], ["CAFÉ DES SPORTS", 0x7c1c1c, 0xf7ecd2, 0x9c2424],
	["PHARMACIE", 0xe9efe9, 0x17803c, -1], ["FLEURISTE", 0x3f6b4a, 0xf4f1e2, 0x5f9a66],
	["LIBRAIRIE", 0x1f3c5c, 0xf0dfae, -1], ["COIFFURE", 0x2a2c31, 0xf2f2f2, -1],
	["ÉPICERIE", 0x2f6a3a, 0xffe9a8, 0x2f7a44], ["FROMAGERIE", 0xd8b04a, 0x4a2f14, 0xe0c05a],
	["BOUCHERIE", 0x9c1f1f, 0xffffff, 0xb02a2a], ["OPTIQUE", 0xdfe3e6, 0x1e4c7a, -1],
	["PRESSING", 0x2d7f9c, 0xffffff, -1], ["TABAC · PRESSE", 0xa8231b, 0xffffff, 0x8c1c16],
	["PIZZERIA", 0x2e5a3c, 0xf6ead0, 0xb02c26], ["QUINCAILLERIE", 0x5b4a36, 0xf5dfa6, -1],
	["CHAUSSURES", 0x4a3350, 0xf2e6d8, -1], ["IMMOBILIER", 0x22445c, 0xf3c14a, -1],
	["CORDONNERIE", 0x6a4326, 0xf1dcae, -1], ["PRIMEUR", 0x55792c, 0xfff2c4, 0x7aa23c],
	["ASSURANCES", 0x3a4c86, 0xffffff, -1], ["LE PETIT BISTROT", 0x1c4a44, 0xf0d692, 0x1f5a52],
	["JOUETS", 0xc9562a, 0xfff3d2, 0xe08a3a], ["TRAITEUR", 0x33302c, 0xe6c98a, 0x6b2f3a],
	["SALON DE THÉ", 0x8aa8a0, 0x33302c, 0xe6ddc8], ["PAPETERIE", 0x2c4f86, 0xffe07a, -1],
	# port
	["LA CRIÉE", 0x1f5f7a, 0xf4f4ea, 0x2f7f9c], ["ACCASTILLAGE", 0x1b2f4d, 0xf2d27a, -1], ["BAR DES DOCKERS", 0x7a3220, 0xf6e6c0, 0xa84a2c],
	["CORDAGES ET VOILES", 0xd9d2bf, 0x1f3c5c, -1], ["LE GRAND LARGE", 0x17466a, 0xffffff, 0x2a6a9a], ["TOUT POUR LA PÊCHE", 0x2f6a5a, 0xffe9a8, 0x3f8a72],
	# montagne et corniche
	["LOCATION DE SKIS", 0xb5342a, 0xffffff, -1], ["AUBERGE DU COL", 0x5e3c22, 0xf4dfae, 0x8a3a2a], ["MATÉRIEL DE MONTAGNE", 0x3a5a44, 0xf4ecd2, -1],
	["SOUVENIRS", 0x7a5230, 0xfff0c8, 0xb8763a], ["GLACIER", 0xe8d8d4, 0xb23a5a, 0xe08aa0], ["LE MISTRAL", 0x2a5a9a, 0xffffff, 0x3f78c0],
	["POISSONNERIE", 0x2d7f9c, 0xffffff, 0x3a93b0],
	# banlieue sous les pins
	["JARDINERIE", 0x3c6b2e, 0xf6f2dc, 0x5f9a46], ["BOIS ET CHAUFFAGE", 0x6e4a2a, 0xf6dfae, -1], ["LAVERIE", 0x3a86b0, 0xffffff, -1],
	["CYCLES", 0xc8501e, 0xffffff, -1], ["CAFÉ DES PINS", 0x2c5a3a, 0xf4e6bc, 0x3f7a4c],
	# villages
	["CAFÉ DE LA PLACE", 0x7c2a1c, 0xf7ecd2, 0xa03a28], ["CRÊPERIE", 0x3a5f86, 0xfff2cc, 0x4f7cab], ["PRODUITS DE LA FERME", 0x5a6b2c, 0xfff2c4, 0x7c9040],
	["MIEL ET CONFITURES", 0xb07a22, 0xfff6da, 0xd09a3a], ["GRAINETERIE", 0x6a5a34, 0xf4e6b4, -1], ["FERRONNERIE", 0x2e3034, 0xe0a24a, -1],
]
## Les commerces de chaque sorte de lieu ; la ville prend les 24 premiers.
const LIEUX := {
	"port": ["LA CRIÉE", "BAR DES DOCKERS", "ACCASTILLAGE", "LE GRAND LARGE", "TOUT POUR LA PÊCHE", "CORDAGES ET VOILES", "TABAC · PRESSE", "QUINCAILLERIE"],
	"montagne": ["AUBERGE DU COL", "LOCATION DE SKIS", "FROMAGERIE", "MATÉRIEL DE MONTAGNE", "SOUVENIRS"],
	"corniche": ["LE MISTRAL", "GLACIER", "POISSONNERIE", "SOUVENIRS", "ACCASTILLAGE", "CRÊPERIE", "BOULANGERIE"],
	"pins": ["CAFÉ DES PINS", "BOULANGERIE", "JARDINERIE", "PHARMACIE", "PIZZERIA", "CYCLES", "COIFFURE", "LAVERIE", "BOIS ET CHAUFFAGE", "FLEURISTE"],
	"village": ["CAFÉ DE LA PLACE", "BOULANGERIE", "PRODUITS DE LA FERME", "ÉPICERIE", "CRÊPERIE", "BOUCHERIE", "MIEL ET CONFITURES", "FERRONNERIE", "GRAINETERIE"],
}
const NB_VILLE := 24
## Commerces qui sortent des tables sur le trottoir (terrasses : TerrassesVille).
const CAFES := ["CAFÉ DES SPORTS", "LE PETIT BISTROT", "PIZZERIA", "SALON DE THÉ", "BAR DES DOCKERS", "LE GRAND LARGE", "AUBERGE DU COL", "GLACIER",
	"LE MISTRAL", "CAFÉ DES PINS", "CAFÉ DE LA PLACE", "CRÊPERIE"]

var bat: Batiments                     ## seulement pendant poser() : Batiments nous garde, l'inverse ferait une boucle jamais libérée
var poses: Array[Dictionary] = []      ## commerces nommés : {nom, pos (pied de la vitrine), n (vers la rue), l (largeur), porte (abscisse vers la droite)}
var _suivant := {}                     ## lieu → rang du prochain commerce dans LIEUX


## Partage la façade sur rue en commerces de 5 à 10 m. `lieu` : « ville » ou une clé de LIEUX ; vide : vitrines sans nom (lieux
## du jeu, qui ont leur enseigne).
## f : pied du milieu de la façade ; n : normale vers la rue ; long : longueur de la façade.
func poser(b: Batiments, f: Vector3, n: Vector3, long: float, lieu: String, peinture: Color, rng: RandomNumberGenerator) -> void:
	bat = b
	var nb := clampi(roundi((long - 0.6) / LARGEUR_VOULUE), 1, 4)
	var l := (long - 0.6) / nb
	var droite := Vector3.UP.cross(n)
	for i in nb:
		var pied := f + droite * ((i + 0.5) * l - long * 0.5 + 0.3)
		_commerce(pied, n, droite, l, _choisir(lieu, pied, rng) if lieu != "" else -1, peinture, rng)
	bat = null


## Rang d'un commerce du lieu : au hasard en ville, dans l'ordre ailleurs (les plus parlants d'abord) ; jamais deux pareils à
## moins de 30 m, sauf s'il n'y a plus de choix.
func _choisir(lieu: String, p: Vector3, rng: RandomNumberGenerator) -> int:
	var k := rng.randi() % NB_VILLE
	if LIEUX.has(lieu):
		var noms: Array = LIEUX[lieu]
		var debut: int = _suivant.get(lieu, 0)
		_suivant[lieu] = debut + 1
		for i in noms.size():
			if not _deja_pres(noms[(debut + i) % noms.size()], p):
				return _rang(noms[(debut + i) % noms.size()])
		return _rang(noms[debut % noms.size()])
	for i in NB_VILLE:
		if not _deja_pres(COMMERCES[k][0], p):
			break
		k = (k + 7) % NB_VILLE            # 7 et 24 premiers entre eux : tous sont essayés
	return k


static func _rang(nom: String) -> int:
	for i in COMMERCES.size():
		if COMMERCES[i][0] == nom:
			return i
	return 0


## Un commerce du même nom à moins de 30 m ?
func _deja_pres(nom: String, p: Vector3) -> bool:
	for c in poses:
		if c.nom == nom and (c.pos as Vector3).distance_squared_to(p) < 900.0:
			return true
	return false


func _commerce(p: Vector3, n: Vector3, droite: Vector3, l: float, k: int, peinture: Color, rng: RandomNumberGenerator) -> void:
	var bois := peinture
	if k >= 0:
		bois = Monde.couleur(COMMERCES[k][1]).srgb_to_linear()
	var t := droite.abs()
	var graine := rng.randi_range(0, 9)
	var lv := l - 0.5
	# vitrine et porte
	var a := p - droite * lv * 0.5 + n * 0.09
	var b := p + droite * lv * 0.5 + n * 0.09
	var haut := Vector3(0, HAUT_VITRINE, 0)
	var st := bat._st(bat._murs, p.x, p.z)
	var cafe := k >= 0 and String(COMMERCES[k][0]) in CAFES
	var code := Vector2(VITRINE * 10 + (1 if cafe else 0) + maxi(k, 0) * 100 + graine * 10000, lv)
	var coins := [[a, Vector2(0, 0)], [b, Vector2(lv, 0)], [b + haut, Vector2(lv, HAUT_VITRINE)], [a + haut, Vector2(0, HAUT_VITRINE)]]
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(bois)
		st.set_normal(n)
		st.set_uv(coins[i][1])
		st.set_uv2(code)
		st.add_vertex(coins[i][0])
	# piliers, bandeau, corniche
	for s: float in [-1.0, 1.0]:
		var c := p + droite * s * (l * 0.5 - 0.14)
		bat.uni(c + n * 0.09 + Vector3(0, 1.5, 0), t * 0.26 + Vector3(0, 3.0, 0) + n.abs() * 0.18, bois)
		bat.uni(c + n * 0.11 + Vector3(0, 0.3, 0), t * 0.32 + Vector3(0, 0.6, 0) + n.abs() * 0.22, bois * 0.7)
	bat.uni(p + n * 0.1 + Vector3(0, 3.3, 0), t * (l - 0.04) + Vector3(0, 0.66, 0) + n.abs() * 0.2, bois)
	bat.uni(p + n * 0.17 + Vector3(0, 3.67, 0), t * l + Vector3(0, 0.09, 0) + n.abs() * 0.34, bois * 0.8)
	if k < 0:
		return
	var info: Array = COMMERCES[k]
	var encre := Monde.couleur(info[2]).srgb_to_linear()
	_nom(String(info[0]), p + n * 0.21 + Vector3(0, 3.3, 0), n, droite, l * 0.86, encre, bois)
	if int(info[3]) >= 0 and rng.randf() < 0.85:
		_store(p, n, droite, lv, Monde.couleur(info[3]).srgb_to_linear())
	# enseigne en drapeau (croix verte allumée pour la pharmacie)
	var d := p + droite * (l * 0.5 - 0.14) * (1.0 if graine % 2 == 0 else -1.0) + n * 0.62 + Vector3(0, 4.25, 0)
	if String(info[0]) == "PHARMACIE":
		var vert := Color(0.02, 0.62, 0.16)
		bat.uni(d, t * 0.1 + Vector3(0, 0.8, 0) + n.abs() * 0.26, vert, true)
		bat.uni(d, t * 0.1 + Vector3(0, 0.26, 0) + n.abs() * 0.8, vert, true)
	elif graine % 3 != 0:
		bat.uni(d, t * 0.07 + Vector3(0, 0.62, 0) + n.abs() * 0.62, bois)
		bat.uni(d, t * 0.09 + Vector3(0, 0.36, 0) + n.abs() * 0.36, encre, true)
		bat.uni(d + Vector3(0, 0.36, 0) - n * 0.14, t * 0.04 + Vector3(0, 0.05, 0) + n.abs() * 0.9, Color(0.02, 0.02, 0.025))
	poses.append({"nom": info[0], "pos": p, "n": n, "l": l, "porte": [0.75 - lv * 0.5, lv * 0.5 - 0.75, 0.0][graine % 3]})


## Store de toile : pente rayée et lambrequin, visible dessus et dessous.
func _store(p: Vector3, n: Vector3, droite: Vector3, l: float, teinte: Color) -> void:
	var nb := maxi(4, roundi(l / 0.45))
	var pas := l / nb
	var clair := Color(0.78, 0.75, 0.68)
	for i in nb:
		var g := p + droite * (i * pas - l * 0.5)
		var d := g + droite * pas
		var c := teinte if i % 2 == 0 else clair
		var haut := n * 0.2 + Vector3(0, 2.98, 0)
		var bord := n * 1.25 + Vector3(0, 2.5, 0)
		var bas := n * 1.25 + Vector3(0, 2.3, 0)
		_quad(g + bord, d + bord, d + haut, g + haut, c)
		_quad(d + bord, g + bord, g + haut, d + haut, c * 0.7)
		_quad(g + bas, d + bas, d + bord, g + bord, c)
		_quad(d + bas, g + bas, g + bord, d + bord, c * 0.7)


## Quadrilatère uni, vu du côté où a, b, c, d tournent dans le sens inverse des aiguilles d'une montre.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, teinte: Color) -> void:
	var st := bat._st(bat._murs, a.x, a.z)
	var n := (b - a).cross(d - a).normalized()
	var coul := teinte
	coul.a = 1.0
	for q: Vector3 in [a, c, b, a, d, c]:
		st.set_color(coul)
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.set_uv2(Vector2(Batiments.UNI * 10, 1.0))
		st.add_vertex(q)


## Nom du commerce, en lettres de 34 cm au plus, réduit pour tenir dans `large` : un rectangle qui montre son nom dans la planche.
## De vraies lettres découpées perdaient leurs traits fins (le I) dès 20 m : plus minces qu'un pixel.
func _nom(nom: String, centre: Vector3, n: Vector3, droite: Vector3, large: float, encre: Color, bois: Color) -> void:
	var place: Rect2 = planche().noms[nom]
	var e := minf(0.34, large / ((place.size.x - 2.0 * MARGE) / CAPITALE)) / CAPITALE      # mètres par pixel de la planche
	var dx := droite * place.size.x * 0.5 * e
	var dy := Vector3.UP * place.size.y * 0.5 * e
	# couleur du bandeau autour des lettres, sur 24 bits : la même que celle, sur 8 bits par teinte, des sommets voisins
	var fond := float((roundi(clampf(bois.r, 0, 1) * 255.0) << 16) | (roundi(clampf(bois.g, 0, 1) * 255.0) << 8) | roundi(clampf(bois.b, 0, 1) * 255.0))
	var uv := Rect2(place.position / Vector2(PLANCHE), place.size / Vector2(PLANCHE))
	var coins := [[centre - dx - dy, Vector2(uv.position.x, uv.end.y)], [centre + dx - dy, uv.end], [centre + dx + dy, Vector2(uv.end.x, uv.position.y)], [centre - dx + dy, uv.position]]
	var st := bat._st(bat._murs, centre.x, centre.z)
	encre.a = 1.0
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_color(encre)
		st.set_normal(n)
		st.set_uv(coins[i][1])
		st.set_uv2(Vector2(NOM * 10, fond))
		st.add_vertex(coins[i][0])


const NOM := 7                         ## style de facade.gdshader : nom lu dans la planche
const PLANCHE := Vector2i(2048, 1280)
const CORPS := 64
const CAPITALE := 46.0                 ## hauteur d'une capitale (pixels de la planche)
const MARGE := 8                       ## autour de chaque nom : ses versions réduites ne débordent pas sur le voisin

static var _planche := {}


## Tous les noms tracés une fois dans une image et ses versions réduites : {texture, noms : nom → Rect2 en pixels}.
static func planche() -> Dictionary:
	if not _planche.is_empty():
		return _planche
	var ts := TextServerManager.get_primary_interface()
	var image := Image.create(PLANCHE.x, PLANCHE.y, false, Image.FORMAT_LA8)
	image.fill(Color(0, 0, 0, 1))
	var noms := {}
	var pages := {}
	var coin := Vector2i.ZERO
	for c: Array in COMMERCES:
		var ligne := TextLine.new()
		ligne.add_string(c[0], ThemeDB.fallback_font, CORPS)
		var taille := Vector2i(ligne.get_size().ceil()) + Vector2i.ONE * 2 * MARGE
		if coin.x + taille.x > PLANCHE.x:
			coin = Vector2i(0, coin.y + taille.y)
		noms[c[0]] = Rect2(coin, taille)
		var plume := Vector2(coin) + Vector2(MARGE, MARGE + ligne.get_line_ascent())
		for g: Dictionary in ts.shaped_text_get_glyphs(ligne.get_rid()):
			var police: RID = g.font_rid
			if not police.is_valid():
				continue
			var corps := Vector2i(int(g.font_size), 0)
			ts.font_render_glyph(police, corps, g.index)
			var page := ts.font_get_glyph_texture_idx(police, corps, g.index)
			if page >= 0:
				var cle := [police, page]
				if not pages.has(cle):
					pages[cle] = ts.font_get_texture_image(police, corps, page)
				var source := Rect2i(ts.font_get_glyph_uv_rect(police, corps, g.index))
				image.blend_rect(pages[cle], source, Vector2i((plume + ts.font_get_glyph_offset(police, corps, g.index) + (g.offset as Vector2)).round()))
			plume.x += float(g.advance)
		coin.x += taille.x
	image.convert(Image.FORMAT_L8)
	image.generate_mipmaps()
	_planche = {"texture": ImageTexture.create_from_image(image), "noms": noms, "bas": coin.y}
	return _planche
