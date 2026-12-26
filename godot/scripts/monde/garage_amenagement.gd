class_name GarageAmenagement
extends RefCounted
## Aménagement intérieur d'un garage (js/45c : ponts, établi, étagère, comptoir, équipements ; js/45g : panneaux
## suspendus, mobilier propre à chaque garage). Les positions de l'établi, de l'étagère et du comptoir sont celles de
## la version web (Monde.zone : etabli, etagere, accueil) ; les objets qui gêneraient le passage des voitures vers les
## ponts (la version web les y téléporte) sont décalés hors des allées.
##
## Chaque meuble est construit dans son propre repère (+z = sa face avant) puis posé par Garage.poser(u, v, face).

var g: Garage
var st: Dictionary
var hx: float
var d: float
var h: float
var luxe: bool
var course: bool
var _rng := RandomNumberGenerator.new()


func _init(garage: Garage) -> void:
	g = garage
	st = garage.style
	hx = garage.hx
	d = garage.profondeur
	h = garage.hauteur
	luxe = bool(st.get("luxe", false))
	course = bool(st.get("course", false))
	_rng.seed = hash(garage.zone_id)


static func M(c: Color, rugosite: float = 0.7, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	return Outils3D.materiau(c, rugosite, metal, emission)


static func H(x: int) -> Color:
	return Monde.couleur(x)


func B(p: Node3D, taille: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	return Outils3D.boite(p, taille, pos, mat)


func C(p: Node3D, r: float, haut: float, pos: Vector3, mat: Material, seg: int = 12) -> MeshInstance3D:
	return Outils3D.cylindre(p, r, haut, pos, mat, seg)


## Cylindre couché le long de x (rouleau, réservoir, pneu vu de face).
func Cx(p: Node3D, r: float, long: float, pos: Vector3, mat: Material, seg: int = 14) -> MeshInstance3D:
	var c := C(p, r, long, pos, mat, seg)
	c.rotation.z = PI * 0.5
	return c


## Cylindre couché le long de z (face vers l'avant).
func Cz(p: Node3D, r: float, long: float, pos: Vector3, mat: Material, seg: int = 14) -> MeshInstance3D:
	var c := C(p, r, long, pos, mat, seg)
	c.rotation.x = PI * 0.5
	return c


func amenager() -> void:
	# coroutine : un garage de région se construit en plusieurs images (Garage._souffler)
	_ponts()
	if not await g._souffler():
		return
	_etabli()
	_etagere()
	if not await g._souffler():
		return
	_comptoir()
	if not await g._souffler():
		return
	_poste_commandes()
	if not await g._souffler():
		return
	_panneaux_suspendus()
	if not await g._souffler():
		return
	_compresseur()
	_pneus_machines()
	_servantes()
	if not await g._souffler():
		return
	_petit_materiel()
	_horloge()
	_affiches()
	match g.zone_id:
		"garage1":
			_garage_du_coin()
		"garage2":
			_ventoux()
		"garage3":
			_aurele()
		"garage4":
			_scuderia()
		"garage5":
			_rue_basse()
		"garage6":
			_delmas()
		"garage7":
			_esplanade()
		"tune1":
			_prepa_vallon()
		"tune2":
			_atelier_eclat()


# ═══════════ Ponts élévateurs (classe PontElevateur, animée) ═══════════

func _ponts() -> void:
	for i in g.zone.ponts.size():
		var p: Dictionary = g.zone.ponts[i]
		var pe := PontElevateur.new()
		pe.name = "Pont%d" % i
		pe.couleur = GarageStyles.c(st, "pont")
		pe.position = g.L(float(p.u), d * 0.42)
		g.add_child(pe)
		g.ponts.append(pe)
	g.pont = g.ponts[0]


# ═══════════ Établi, panneau d'outils, étagère murale ═══════════

func _etabli() -> void:
	var eu := -hx + 3.6
	var ev := d - 1.2
	var n := g.poser(eu, ev, "porte")
	var bois := M(H(0xb08a5a), 0.65)
	var acier := M(H(0x3a444e), 0.5, 0.6)
	B(n, Vector3(3.8, 0.08, 1.0), Vector3(0, 0.92, 0), bois)
	B(n, Vector3(3.6, 0.05, 0.5), Vector3(0, 0.26, 0.18), M(H(0x8a6a48), 0.7))
	for sx: float in [-1.75, 1.75]:
		for sz: float in [-0.4, 0.4]:
			B(n, Vector3(0.08, 0.88, 0.08), Vector3(sx, 0.44, sz), acier)
	B(n, Vector3(3.6, 0.3, 0.04), Vector3(0, 0.74, -0.4), M(H(0x55606a), 0.5, 0.5))
	# étau, caisse à outils rouge, tasse, chiffon, bidon
	B(n, Vector3(0.5, 0.2, 0.4), Vector3(-1.3, 1.06, -0.1), M(H(0x2f3338), 0.4, 0.7))
	Cx(n, 0.07, 0.3, Vector3(-1.3, 1.25, -0.1), M(H(0x888e94), 0.3, 0.9))
	B(n, Vector3(0.1, 0.12, 0.5), Vector3(-1.3, 1.5, -0.1), M(H(0x2f3338), 0.4, 0.7))
	B(n, Vector3(0.8, 0.5, 0.55), Vector3(1.2, 1.2, -0.05), M(H(0xc02020), 0.4, 0.3))
	B(n, Vector3(0.8, 0.04, 0.55), Vector3(1.2, 1.46, -0.05), M(H(0x8a1818), 0.4, 0.3))
	C(n, 0.05, 0.1, Vector3(0.4, 1.01, -0.2), M(H(0xd2d6da), 0.3))
	B(n, Vector3(0.5, 0.04, 0.35), Vector3(0.2, 0.98, 0.2), M(H(0xe6e0d0), 0.8))
	C(n, 0.09, 0.15, Vector3(-0.4, 1.04, -0.25), M(H(0x1f4a8a), 0.5))
	if st.get("desordre", false):
		B(n, Vector3(0.5, 0.4, 0.4), Vector3(-0.5, 0.46, 0.15), M(H(0xb89058), 0.9))
		B(n, Vector3(0.4, 0.3, 0.4), Vector3(0.5, 0.4, 0.2), M(H(0xb89058), 0.9))
	g.collision(eu, ev, 3.8, 1.05)
	# panneau perforé et outils accrochés, étagère murale et pots
	var pan := g.poser(eu, d - 0.3, "porte")
	B(pan, Vector3(3.6, 1.5, 0.03), Vector3(0, 2.0, 0), M(H(0xc8b48a), 0.85))
	var outil := M(H(0x2a2e34), 0.4, 0.7)
	var rouge := M(H(0xb02020), 0.5)
	for k in 14:
		var x := -1.6 + k * 0.245
		var haut := 0.22 + 0.12 * float(k % 3)
		var o := B(pan, Vector3(0.04, haut, 0.03), Vector3(x, 2.2 - haut * 0.5 + 0.2, 0.03), outil if k % 4 != 1 else rouge)
		o.rotation.z = 0.15 * float(k % 2) - 0.07
	for k in 6:
		Cz(pan, 0.035 + 0.01 * k, 0.03, Vector3(-1.4 + k * 0.18, 1.45, 0.03), outil, 10)
	B(pan, Vector3(3.8, 0.06, 0.4), Vector3(0, 3.0, 0.2), M(H(0x6a5034), 0.7))
	var couleurs: Array[int] = [0x1f4a8a, 0xc02020, 0xe8c020, 0x2a7a3a]
	for k in 5:
		C(pan, 0.1, 0.26, Vector3(-1.5 + k * 0.7, 3.16, 0.2), M(H(couleurs[k % 4]), 0.5), 8)
	g.etabli = Node3D.new()
	g.etabli.name = "PointEtabli"
	g.etabli.position = g.L(eu, ev - 0.3, 1.0)
	g.add_child(g.etabli)


func _etagere() -> void:
	var su := hx - 3.4
	var sv := d - 0.9
	var n := g.poser(su, sv, "porte")
	var montant := M(H(0x3a3a40) if luxe else H(0x2f5aa0), 0.5, 0.5)
	for sx: float in [-1.58, -0.53, 0.53, 1.58]:
		for sz: float in [-0.26, 0.26]:
			B(n, Vector3(0.06, 2.3, 0.06), Vector3(sx, 1.15, sz), montant)
	var tablette := M(H(0xb8bcc0), 0.5, 0.4)
	for r in 4:
		B(n, Vector3(3.2, 0.04, 0.6), Vector3(0, 0.1 + r * 0.68, 0), tablette)
	B(n, Vector3(3.2, 2.3, 0.02), Vector3(0, 1.15, -0.3), M(H(0x6a7076), 0.6))
	var carton := M(H(0xb08a5a), 0.9)
	var bidons: Array[int] = [0x1f4a8a, 0xc02020, 0xe8c020, 0xf0f0f0, 0x2a7a3a]
	for r in 3:
		var y := 0.14 + r * 0.68
		for k in 5:
			var bx := -1.35 + k * 0.66
			match (r + k) % 3:
				0:
					B(n, Vector3(0.54, 0.34, 0.42), Vector3(bx, y + 0.19, 0), carton)
					B(n, Vector3(0.3, 0.12, 0.005), Vector3(bx, y + 0.22, 0.211), M(H(0xf4f0e6), 0.8))
				1:
					for dx: float in [-0.1, 0.2]:
						B(n, Vector3(0.18, 0.36, 0.12), Vector3(bx + dx, y + 0.2, 0), M(H(bidons[(r + k + int(dx * 10)) % 5]), 0.45))
				_:
					for dx: float in [-0.15, 0.1, 0.35]:
						B(n, Vector3(0.2, 0.2, 0.2), Vector3(bx + dx, y + 0.12, 0), M(H([0xe86a1c, 0xe8e0d0, 0x2a7a3a][int(dx * 10 + 2) % 3]), 0.7))
	var pneu := M(H(0x1a1a1c), 0.9)
	for k in 3:
		Cz(n, 0.34, 0.2, Vector3(-1.1 + k * 0.7, 2.39, 0), pneu, 16)
	g.collision(su, sv, 3.2, 0.7, 2.4)
	g.etagere = Node3D.new()
	g.etagere.name = "PointEtagere"
	g.etagere.position = g.L(su, sv - 0.35, 1.1)
	g.add_child(g.etagere)


# ═══════════ Accueil : comptoir, écran, chaise, panneau ═══════════

func _comptoir() -> void:
	var au := hx - 3.2
	var av := 3.0
	var n := g.poser(au, av, "porte")
	var corps := GarageStyles.c(st, "pont") if int(st.pont) != 0x4f5c68 else H(0x50565e)
	B(n, Vector3(2.6, 1.0, 0.8), Vector3(0, 0.5, 0), M(corps, 0.5, 0.2))
	B(n, Vector3(2.8, 0.06, 0.95), Vector3(0, 1.03, -0.03), M(H(0x4a3424) if luxe else H(0xdcdcdc), 0.4))
	# chant clair et plinthe : le comptoir ne se lit plus comme un bloc sombre
	B(n, Vector3(2.62, 0.08, 0.82), Vector3(0, 0.05, 0), M(H(0x1d1f23), 0.7))
	B(n, Vector3(2.62, 0.05, 0.82), Vector3(0, 0.95, 0), M(_accent(), 0.5))
	PosteAccueil.comptoir(n, 1.06, _accent())
	# panneau « ACCUEIL » sur la face avant du comptoir
	var p := Enseigne.creer(n, "ACCUEIL", "", H(0x1a1c20), Color.WHITE, 1.5, 0.34, false, 40.0)
	p.position = Vector3(0, 0.62, 0.42)
	# fauteuil derrière le comptoir (côté intérieur)
	var f := M(H(0x2a2c30), 0.6)
	B(n, Vector3(0.5, 0.08, 0.5), Vector3(0, 0.5, -0.9), f)
	B(n, Vector3(0.5, 0.6, 0.08), Vector3(0, 0.85, -1.15), f)
	C(n, 0.04, 0.4, Vector3(0, 0.28, -0.9), M(H(0x55595e), 0.4, 0.7), 6)
	g.collision(au, av, 2.6, 0.8)
	g.comptoir = Node3D.new()
	g.comptoir.name = "PointComptoir"
	g.comptoir.position = g.L(au - 0.3, av, 1.15)
	g.add_child(g.comptoir)
	g.place_client = g.to_global(g.L(au - 0.3, av - 1.1))
	g.milieu_comptoir = g.to_global(g.L(au, av))


## Couleur de la maison : celle de l'enseigne, sauf si elle est presque noire.
func _accent() -> Color:
	var e: Dictionary = st.get("enseigne", {})
	var c := H(int(e.get("fond", 0x2a5db0)))
	return c if c.get_luminance() > 0.12 else H(int(e.get("encre", 0xe6c46a)))


## Bureau de commande des pièces (js/45g : pc) : contre le mur de droite, hors de l'allée du pont.
func _poste_commandes() -> void:
	var u := hx - 0.75
	var v := 5.8
	var n := g.poser(u, v, "u-")
	B(n, Vector3(1.6, 0.06, 0.8), Vector3(0, 0.76, 0), M(H(0x3a4a5c) if not luxe else H(0x3a2a20), 0.5))
	for sx: float in [-0.75, 0.75]:
		B(n, Vector3(0.06, 0.74, 0.7), Vector3(sx, 0.37, 0), M(H(0x30343a), 0.5, 0.5))
	var dessus := Node3D.new()
	dessus.position.y = 0.79
	n.add_child(dessus)
	PosteAccueil.ecran(dessus, Vector3(0.2, 0, -0.18), 0.0, _accent(), "COMMANDES DE PIÈCES")
	PosteAccueil.clavier(dessus, Vector3(0.2, 0, 0.14), 0.0)
	PosteAccueil.bloc_notes(dessus, Vector3(-0.42, 0, 0.1), 0.15)
	PosteAccueil.telephone(dessus, Vector3(-0.6, 0, -0.2), 0.2)
	var f := M(H(0x2a2c30), 0.6)
	B(n, Vector3(0.5, 0.08, 0.5), Vector3(0, 0.5, 0.95), f)
	B(n, Vector3(0.5, 0.6, 0.08), Vector3(0, 0.85, 1.2), f)
	g.collision(u, v, 0.9, 1.7)
	g.ordinateur = Node3D.new()
	g.ordinateur.name = "PointOrdinateur"
	g.ordinateur.position = g.L(u - 0.55, v - 0.2, 1.1)
	g.add_child(g.ordinateur)


# ═══════════ Panneaux suspendus aux poutres (js/45g : hang) ═══════════

func _panneaux_suspendus() -> void:
	var sy := minf(h - 1.6, 4.1)
	var nb_servantes := 3 if g.largeur > 30.0 else 2
	_suspendu("pieces", hx - 3.4, d - 2.4, sy, 4.4, "porte")
	_suspendu("etabli", -hx + 3.6, d - 2.4, sy, 4.4, "porte")
	_suspendu("outils", -hx + 1.25, d * 0.30 + (nb_servantes - 1) * 0.8, 3.6, 3.4, "u+")
	_suspendu("accueil", hx - 3.2, 3.0, 3.4, 3.2, "u-")
	_suspendu("pc", hx - 1.6, 5.8, 3.3, 2.6, "u-")


const CATEGORIES := {
	"pieces": [0xe8b81c, 0x161616, "PIÈCES", "Étagère"],
	"etabli": [0xe86a1c, 0xffffff, "ÉTABLI", "Pose des pièces"],
	"outils": [0xc02a2a, 0xffffff, "OUTILS", "Servante"],
	"accueil": [0x2a8a4a, 0xffffff, "ACCUEIL", "Clients"],
	"pc": [0x2a6ab0, 0xffffff, "COMMANDES", "Pièces en ligne"],
}


func _suspendu(cat: String, u: float, v: float, y: float, w: float, face: String) -> void:
	var c: Array = CATEGORIES[cat]
	var fond := H(0x15151b) if luxe else (H(0x161616) if course else H(c[0]))
	var encre := H(0xe6c46a) if luxe else (Color.WHITE if course else H(c[1]))
	var hh := w * 0.26
	var n := g.poser(u, v, face, y)
	var e := Enseigne.creer(n, c[2], c[3], fond, encre, w, hh, true, 60.0)
	e.position = Vector3(0, 0, 0.04)
	# bande de couleur de la catégorie sur le côté gauche (luxe et course gardent un repère de couleur)
	B(n, Vector3(hh * 0.2, hh, 0.02), Vector3(-w * 0.5 + hh * 0.1, 0, 0.055), M(H(c[0]), 0.5, 0.0, 0.3))
	var haut := y + hh * 0.5 + 0.04
	var long := h - 0.06 - haut
	if long > 0.1:
		for s: float in [-1.0, 1.0]:
			B(n, Vector3(0.03, long, 0.03), Vector3(s * (w * 0.5 - 0.25), hh * 0.5 + 0.04 + long * 0.5, 0), M(H(0x30343a), 0.5, 0.6))


# ═══════════ Équipements d'atelier ═══════════

func _compresseur() -> void:
	var bu := -g.largeur * 0.12
	var bv := d - 1.1
	var n := g.poser(bu, bv, "porte")
	var bleu := M(H(0x1f5aa8), 0.35, 0.4)
	var noir := M(H(0x30353a), 0.5, 0.5)
	Cx(n, 0.34, 1.3, Vector3(0, 0.82, 0), bleu, 18)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.2, 0.2]:
			B(n, Vector3(0.1, 0.5, 0.1), Vector3(sx, 0.28, sz), noir)
	B(n, Vector3(0.55, 0.34, 0.42), Vector3(0, 1.26, 0), M(H(0xd8d8da), 0.5, 0.3))
	C(n, 0.13, 0.4, Vector3(0.12, 1.5, 0), M(H(0x4a4e54), 0.4, 0.7))
	Cz(n, 0.08, 0.04, Vector3(-0.7, 1.0, 0.34), M(H(0xf0f0f0), 0.3))
	g.collision(bu, bv, 1.5, 0.8)
	# enrouleur d'air jaune au mur du fond et tuyau
	var r := g.poser(bu + 1.3, d - 0.3, "porte")
	Cz(r, 0.34, 0.14, Vector3(0, 1.7, 0), M(H(0xe8c020), 0.45, 0.2), 18)
	Cz(r, 0.1, 0.2, Vector3(0, 1.7, 0), noir, 10)
	B(r, Vector3(0.12, 0.7, 0.05), Vector3(0, 1.2, 0.05), noir)
	C(r, 0.02, 1.2, Vector3(0.1, 0.9, 0.15), M(H(0xe86a1c), 0.6), 6)


func _pneus_machines() -> void:
	# démonte-pneu
	var tu := g.largeur * 0.03
	var tv := d - 2.3
	var n := g.poser(tu, tv, "porte")
	var gris := M(H(0x55606a), 0.5, 0.4)
	B(n, Vector3(1.1, 0.16, 1.0), Vector3(0, 0.1, 0), gris)
	C(n, 0.1, 1.0, Vector3(0.3, 0.7, -0.3), M(H(0x3f464e), 0.4, 0.6), 10)
	C(n, 0.46, 0.12, Vector3(0, 0.78, 0.1), M(H(0x30353a), 0.5, 0.5), 18)
	C(n, 0.3, 0.14, Vector3(0, 0.79, 0.1), M(H(0xc8ccd0), 0.3, 0.9), 16)
	B(n, Vector3(0.12, 0.12, 0.9), Vector3(0.3, 1.26, -0.05), M(H(0x2e3338), 0.4, 0.6))
	C(n, 0.3, 0.2, Vector3(0, 0.95, 0.1), M(H(0x1a1a1c), 0.9), 16)
	g.collision(tu, tv, 1.2, 1.1)
	# équilibreuse
	var eu := tu + 2.7
	var e := g.poser(eu, d - 2.0, "porte")
	B(e, Vector3(0.8, 1.0, 0.7), Vector3(0, 0.5, -0.1), M(H(0xcfd3d6), 0.5, 0.2))
	B(e, Vector3(0.62, 0.28, 0.04), Vector3(0, 1.2, 0.26), M(H(0x14161a), 0.4))
	B(e, Vector3(0.5, 0.2, 0.01), Vector3(0, 1.2, 0.282), M(H(0x30d080), 0.3, 0.0, 0.8))
	Cx(e, 0.34, 0.24, Vector3(0.3, 0.8, 0.3), M(H(0x1a1a1c), 0.9), 16)
	Cx(e, 0.22, 0.26, Vector3(0.3, 0.8, 0.3), M(H(0xc0c4c8), 0.3, 0.9), 14)
	g.collision(eu, d - 2.0, 1.0, 0.9)


## Servantes à tiroirs le long du mur de gauche et panneaux d'outils (js/45c).
func _servantes() -> void:
	var nb := 3 if g.largeur > 30.0 else 2
	var corps := GarageStyles.c(st, "servante")
	for i in nb:
		var v := d * 0.30 + i * 1.6
		var n := g.poser(-hx + 0.65, v, "u+")
		B(n, Vector3(1.2, 0.9, 0.62), Vector3(0, 0.55, 0), M(corps, 0.35, 0.4))
		B(n, Vector3(1.26, 0.05, 0.66), Vector3(0, 1.02, 0), M(H(0x2a2a2e), 0.5))
		for k in 5:
			B(n, Vector3(1.1, 0.012, 0.01), Vector3(0, 0.25 + k * 0.15, 0.315), M(H(0xc8ccd0), 0.3, 0.9))
			B(n, Vector3(0.3, 0.025, 0.02), Vector3(0, 0.32 + k * 0.15, 0.32), M(H(0xc8ccd0), 0.3, 0.9))
		for sx: float in [-0.5, 0.5]:
			for sz: float in [-0.2, 0.2]:
				Cx(n, 0.06, 0.06, Vector3(sx, 0.06, sz), M(H(0x1a1a1c), 0.8), 8)
		g.collision(-hx + 0.65, v, 0.7, 1.3)
		var point := Node3D.new()                # hors des maillages fusionnés
		point.name = "PointServante%d" % i
		point.position = g.L(-hx + 0.65, v, 1.0)
		g.add_child(point)
		g.servantes.append(point)
	var pan := g.poser(-hx + 0.3, d * 0.30 + 0.8, "u+")
	_panneau_outils(pan, 3.2, 1.3)
	var pan2 := g.poser(hx - 0.3, d * 0.52, "u-")
	_panneau_outils(pan2, 2.6, 1.2)


func _panneau_outils(n: Node3D, w: float, hh: float) -> void:
	B(n, Vector3(w, hh, 0.03), Vector3(0, 2.0, 0), M(H(0x8a9096) if not luxe else H(0x3a2a20), 0.7, 0.3))
	var outil := M(H(0x2a2e34), 0.4, 0.7)
	var nb := int(w / 0.22)
	for k in nb:
		var haut := 0.2 + 0.1 * float(k % 4)
		var o := B(n, Vector3(0.035, haut, 0.03), Vector3(-w * 0.45 + k * 0.22, 2.25 - haut * 0.5, 0.03), outil if k % 5 != 2 else M(H(0xc02020), 0.5))
		o.rotation.z = 0.12 * float(k % 3 - 1)
	for k in 5:
		Cz(n, 0.05 + 0.012 * k, 0.03, Vector3(-w * 0.4 + k * 0.2, 1.6, 0.03), outil, 10)


## Cric rouleur, bac de vidange, piles de pneus, fûts, extincteurs.
func _petit_materiel() -> void:
	var rouge := M(H(0xc02020), 0.4, 0.3)
	var noir := M(H(0x1a1a1c), 0.85)
	var jante := M(H(0x8a8e94), 0.35, 0.8)
	var u0: float = g.portes_u[0]
	# cric rouleur à côté du premier pont, hors de l'allée
	var jk := g.poser(u0 - 3.2 if u0 - 3.2 > -hx + 1.5 else u0 + 3.2, d * 0.42 + 3.4, "u+")
	B(jk, Vector3(0.5, 0.16, 0.95), Vector3(0, 0.18, 0), rouge)
	B(jk, Vector3(0.2, 0.12, 0.3), Vector3(0, 0.3, 0.35), M(H(0xd0d4d8), 0.3, 0.8))
	var manche := B(jk, Vector3(0.05, 0.05, 1.3), Vector3(0, 0.6, -0.8), M(H(0x30343a), 0.4, 0.6))
	manche.rotation.x = -0.55
	# bac de vidange rangé (l'atelier le déplace) : on ne pose que l'emplacement
	g.rangement_bac = Node3D.new()
	g.rangement_bac.name = "RangementBac"
	g.rangement_bac.position = g.L(-hx + 1.4, d * 0.42 + 1.2)
	g.add_child(g.rangement_bac)
	# piles de pneus près de l'entrée (mur de gauche)
	for pile: Array in [[2.6, 5], [4.0, 3]]:
		var p := g.poser(-hx + 1.0, float(pile[0]), "u+")
		for k in int(pile[1]):
			C(p, 0.32, 0.2, Vector3(0, 0.1 + k * 0.2, 0), noir, 16)
			C(p, 0.2, 0.21, Vector3(0, 0.1 + k * 0.2, 0), jante, 12)
	g.collision(-hx + 1.0, 3.3, 1.0, 2.4)
	# fûts d'huile (mur de droite)
	var futs: Array[int] = [0x1f4a8a, 0x2a3a5a, 0x6a2a1a]
	for i in 3:
		var p := g.poser(hx - 1.0, d * 0.56 + i * 0.75, "u-")
		C(p, 0.29, 0.9, Vector3(0, 0.46, 0), M(H(futs[i]), 0.5, 0.3), 14)
		for y: float in [0.3, 0.62]:
			C(p, 0.3, 0.04, Vector3(0, y, 0), M(H(0x888c92), 0.4, 0.7), 14)
		C(p, 0.2, 0.03, Vector3(0, 0.93, 0), M(H(0x6a6e74), 0.4, 0.6), 12)
	g.collision(hx - 1.0, d * 0.56 + 0.75, 1.0, 2.4)
	# extincteurs avec leur plaque
	for e: Array in [[-1.0, 0.45, "porte"], [hx - 0.35, d * 0.5, "u-"]]:
		var u: float = e[0] if float(e[0]) != -1.0 else su_libre_porte()
		var p := g.poser(u, float(e[1]), e[2])
		C(p, 0.09, 0.46, Vector3(0, 1.0 - 0.6, 0), M(H(0xc01818), 0.35, 0.2), 12)
		C(p, 0.04, 0.12, Vector3(0, 1.3 - 0.6, 0), M(H(0x1a1a1c), 0.5), 8)
		B(p, Vector3(0.3, 0.3, 0.02), Vector3(0, 1.7, -0.06), M(H(0xc01818), 0.5))
		B(p, Vector3(0.22, 0.04, 0.025), Vector3(0, 1.7, -0.05), M(Color.WHITE, 0.5))
		B(p, Vector3(0.04, 0.22, 0.025), Vector3(0, 1.7, -0.05), M(Color.WHITE, 0.5))


## Abscisse d'un mur de façade libre pour l'extincteur (entre la porte de gauche et le coin).
func su_libre_porte() -> float:
	var u0: float = g.portes_u[0]
	return maxf(-hx + 0.8, u0 - Garage.LARGEUR_PORTE * 0.5 - 0.8)


## Horloge murale (au-dessus des portes, côté intérieur) : aiguilles à l'heure du jeu.
func _horloge() -> void:
	var u := 0.0
	for pu in g.portes_u:
		if absf(pu) < 2.5:
			u = (pu + g.portes_u[g.portes_u.size() - 1]) * 0.5 if g.portes_u.size() > 1 else pu + 3.0
	var y := minf(h - 0.7, 4.7)
	var n := g.poser(u, 0.32, "fond", y)
	Cz(n, 0.34, 0.06, Vector3.ZERO, M(H(0x1a1a1c), 0.4, 0.5), 24)
	Cz(n, 0.3, 0.07, Vector3(0, 0, 0.02), M(H(0xf4f4f0), 0.6), 24)
	for k in 12:
		var a := TAU * k / 12.0
		var t := B(n, Vector3(0.018, 0.05 if k % 3 == 0 else 0.025, 0.01), Vector3(sin(a) * 0.24, cos(a) * 0.24, 0.06), M(H(0x111111), 0.5))
		t.rotation.z = -a
	g.horloge_h = Node3D.new()
	g.horloge_h.position = Vector3(0, 0, 0.065)
	n.add_child(g.horloge_h)
	B(g.horloge_h, Vector3(0.025, 0.14, 0.008), Vector3(0, 0.055, 0), M(H(0x111111), 0.5))
	g.horloge_m = Node3D.new()
	g.horloge_m.position = Vector3(0, 0, 0.072)
	n.add_child(g.horloge_m)
	B(g.horloge_m, Vector3(0.015, 0.21, 0.008), Vector3(0, 0.09, 0), M(H(0x111111), 0.5))


## Affiches (aplats de couleur et titres en français, sans marque) sur les murs.
func _affiches() -> void:
	var liste := [
		[-hx + 0.32, d * 0.62, "u+", "ENTRETIEN\nRÉVISION", 0x2e6ab0],
		[-hx + 0.32, d * 0.62 + 1.0, "u+", "PNEUS\nÉTÉ · HIVER", 0xb8402a],
		[hx - 0.32, d * 0.28, "u-", "FREINAGE\nCONTRÔLE", 0x2a8a4a],
		[hx - 0.32, d * 0.52 + 1.8, "u-", "CLIMATISATION\nRECHARGE", 0x1f7f8f],
		[hx - 4.6, d - 0.33, "porte", "SÉCURITÉ\nPORT DES GANTS", 0xd8a020],
	]
	for a: Array in liste:
		var n := g.poser(float(a[0]), float(a[1]), a[2], 1.9)
		B(n, Vector3(0.62, 1.2, 0.02), Vector3.ZERO, M(H(a[4]), 0.8))
		B(n, Vector3(0.54, 0.5, 0.022), Vector3(0, -0.28, 0), M(H(0xf2eee2), 0.8))
		var t := Enseigne.texte(n, a[3], Color.WHITE, 0.055, 0.56, 25.0)
		t.position = Vector3(0, 0.3, 0.015)


# ═══════════ Garage du Coin : atelier de quartier (js/45c, js/45g : garage1) ═══════════

func _garage_du_coin() -> void:
	# coin d'attente près de l'entrée : trois chaises, table basse et revues, plante, machine à café
	var bleu := M(H(0x26528c), 0.6)
	var pied := M(H(0x8c9196), 0.35, 0.8)
	for k in 3:
		var c := g.poser(hx - 4.6 - k * 0.62, 0.62, "fond")
		B(c, Vector3(0.5, 0.06, 0.48), Vector3(0, 0.46, 0), bleu)
		B(c, Vector3(0.5, 0.5, 0.06), Vector3(0, 0.74, -0.22), bleu)
		for dx: float in [-0.21, 0.21]:
			B(c, Vector3(0.03, 0.44, 0.42), Vector3(dx, 0.22, 0), pied)
	var t := g.poser(hx - 5.2, 1.45, "fond")
	B(t, Vector3(0.9, 0.04, 0.5), Vector3(0, 0.42, 0), M(H(0x8c6642), 0.5))
	B(t, Vector3(0.8, 0.4, 0.4), Vector3(0, 0.2, 0), pied)
	for k in 3:
		var r := B(t, Vector3(0.21, 0.012, 0.29), Vector3(-0.2 + k * 0.18, 0.447 + k * 0.012, 0.02), M(H([0xd83226, 0x3380c0, 0xe6cc4c][k]), 0.7))
		r.rotation.y = 0.3 * (k - 1)
	g.collision(hx - 5.2, 1.0, 2.2, 1.4, 0.9)
	_plante(hx - 2.6, 0.6)
	var cafe := g.poser(hx - 0.55, 1.4, "u-")
	B(cafe, Vector3(0.6, 1.0, 0.5), Vector3(0, 0.5, 0), M(H(0x4c4c52), 0.5, 0.3))
	B(cafe, Vector3(0.5, 0.45, 0.45), Vector3(0, 1.25, 0), M(H(0x1f1f21), 0.4, 0.4))
	B(cafe, Vector3(0.28, 0.18, 0.02), Vector3(0, 1.3, 0.23), M(H(0xe68c33), 0.4, 0.0, 0.6))
	g.collision(hx - 0.55, 1.4, 0.6, 0.6)
	# tableau des tarifs au mur du fond (lisible : prix de la version web, js/45c)
	var tab := g.poser(hx - 0.3, 7.5, "u-", 2.2)
	B(tab, Vector3(1.8, 1.0, 0.03), Vector3.ZERO, M(H(0xf2e8c8), 0.8))
	B(tab, Vector3(1.8, 0.28, 0.035), Vector3(0, 0.36, 0), M(H(0xb01818), 0.7))
	var titre := Enseigne.texte(tab, "TARIFS", Color.WHITE, 0.14, 1.0, 30.0)
	titre.position = Vector3(0, 0.36, 0.02)
	var lignes := Enseigne.texte(tab, "Vidange ........... 90 €\nFreins ............ 140 €\nPneus ............... 60 €\nDiagnostic ....... 45 €", Color(0.13, 0.13, 0.13), 0.06, 1.6, 25.0)
	lignes.position = Vector3(0, -0.12, 0.02)
	lignes.line_spacing = 2.0
	# désordre sympathique : cartons, palette, seau, radio, gamelle du chat, chiffons
	var carton := M(H(0xb08a5a), 0.9)
	var cl := g.poser(-hx + 2.4, d - 2.6, "porte")
	B(cl, Vector3(0.6, 0.5, 0.5), Vector3(0, 0.25, 0), carton)
	B(cl, Vector3(0.5, 0.4, 0.5), Vector3(0.05, 0.7, 0), carton).rotation.y = 0.2
	var pal := g.poser(hx - 2.8, d - 3.5, "porte")
	B(pal, Vector3(1.2, 0.14, 0.9), Vector3(0, 0.07, 0), M(H(0x9a7a50), 0.8))
	for k in 4:
		B(pal, Vector3(0.24, 0.32, 0.12), Vector3(-0.4 + k * 0.27, 0.3, 0), M(H(0xe8c020), 0.45))
	var seau := g.poser(-hx + 1.0, d - 1.2, "porte")
	C(seau, 0.2, 0.3, Vector3(0, 0.15, 0), M(H(0xc8a020), 0.5), 12)
	C(seau, 0.015, 1.1, Vector3(0.18, 0.8, 0), M(H(0x8a6a4a), 0.7), 6)
	var radio := g.poser(-hx + 5.0, d - 1.2, "porte")
	B(radio, Vector3(0.5, 0.22, 0.2), Vector3(0, 1.07, 0), M(H(0x2a2c30), 0.5))
	C(radio, 0.012, 0.4, Vector3(0.2, 1.38, 0), M(H(0x888e94), 0.3, 0.9), 6)
	var bol := g.poser(-hx + 1.2, d * 0.75, "u+")
	C(bol, 0.16, 0.08, Vector3(0, 0.04, 0), M(H(0xd8d8d8), 0.5), 12)
	# dehors : pneus d'occasion, fût, banc, panneaux « PNEUS −30 % » et « OUVERT »
	var dehors := Node3D.new()
	dehors.name = "Dehors"
	g.add_child(dehors)
	var pile := Node3D.new()
	pile.position = g.L(hx + 0.25, -0.5)          # au coin du mur : devant la porte de l'accueil, elle barrait le passage
	dehors.add_child(pile)
	for k in 4:
		C(pile, 0.32, 0.2, Vector3(0, 0.1 + k * 0.2, 0), M(H(0x1a1a1c), 0.85), 16)
		C(pile, 0.2, 0.21, Vector3(0, 0.1 + k * 0.2, 0), M(H(0x8a8e94), 0.35, 0.8), 12)
	var fut := Node3D.new()
	fut.position = g.L(hx + 0.3, -1.3)
	dehors.add_child(fut)
	C(fut, 0.29, 0.9, Vector3(0, 0.45, 0), M(H(0x8a2a1a), 0.5, 0.3), 14)
	var panneau := Enseigne.creer(g, "PNEUS −30 %", "", H(0xf2d200), H(0x111111), 3.6, 0.9, false)
	panneau.position = g.L(-hx + 5.5, -0.34, 2.4)
	panneau.rotation.y = PI
	var ouvert := Enseigne.creer(g, "OUVERT", "", H(0x101418), H(0xff4a3a), 1.4, 0.55, true, 60.0)
	ouvert.position = g.L(g.porte_pietonne_u - 1.9, -0.33, 2.2)
	ouvert.rotation.y = PI
	var murs := g.get_node("Collisions")
	Outils3D.poteau(murs, 0.4, 1.0, g.L(hx + 0.25, -0.5, 0.5))
	Outils3D.poteau(murs, 0.35, 1.0, g.L(hx + 0.3, -1.3, 0.5))


func _plante(u: float, v: float, grande: bool = false) -> void:
	var p := g.poser(u, v, "fond")
	var s := 1.3 if grande else 1.0
	C(p, 0.22 * s, 0.42 * s, Vector3(0, 0.21 * s, 0), M(H(0xcfc8b8) if luxe else H(0xbf7350), 0.8), 14)
	var f := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.42 * s
	sm.height = 0.95 * s
	sm.radial_segments = 10
	sm.rings = 6
	f.mesh = sm
	f.material_override = M(H(0x2f6a2a), 0.9)
	f.position = Vector3(0, 0.9 * s, 0)
	p.add_child(f)
	g.collision(u, v, 0.5, 0.5, 1.0)


## Salon d'attente (js/45c : lounge) : deux canapés face à face, table basse, plante.
func _salon(u: float, v: float, couleur: Color, table: Color) -> void:
	var l := g.poser(u, v, "porte")
	var c := M(couleur, 0.75)
	for s: float in [-1.0, 1.0]:
		B(l, Vector3(1.9, 0.42, 0.8), Vector3(0, 0.28, s * 1.5), c)
		B(l, Vector3(1.9, 0.5, 0.2), Vector3(0, 0.62, s * 1.9), c)
	B(l, Vector3(1.0, 0.38, 0.7), Vector3(0, 0.2, 0), M(table, 0.4, 0.2))
	B(l, Vector3(0.5, 0.03, 0.35), Vector3(-0.1, 0.4, 0), M(H(0xe8e0d0), 0.8))
	C(l, 0.04, 0.1, Vector3(0.25, 0.44, 0.1), M(H(0xc02020), 0.5), 8)
	g.collision(u, v, 2.0, 4.2, 0.8)


## Voiture exposée sur un socle (js/45c : showcar) : la carrosserie du prototype, phares éteints, sans physique.
func _voiture_exposee(u: float, v: float, couleur: Color, socle: String) -> void:
	var p := g.poser(u, v, "porte")
	var y := 0.0
	match socle:
		"plateau":
			C(p, 2.45, 0.12, Vector3(0, 0.06, 0), M(H(0x1c1c20), 0.4, 0.5), 32)
			C(p, 2.2, 0.02, Vector3(0, 0.13, 0), M(H(0xc8a050), 0.3, 0.9), 32)
			y = 0.13
		"podium":
			B(p, Vector3(2.8, 0.2, 5.6), Vector3(0, 0.1, 0), M(H(0x1a1a1c), 0.5))
			B(p, Vector3(2.8, 0.03, 0.4), Vector3(0, 0.21, 2.6), M(H(0xc01818), 0.5))
			y = 0.2
		_:
			C(p, 2.4, 0.04, Vector3(0, 0.02, 0), M(H(0xcfd8e4), 0.3, 0.2), 32)
			y = 0.04
	var c := Carrosserie.new()
	c.name = "VoitureExposee"
	c.position = Vector3(0, y, 0)
	c.rotation.y = 0.5
	p.add_child(c)
	VoitureDifferee.habiller(c, Carrosserie.MODELE_PAR_DEFAUT, couleur, g.progressif)
	g.collision(u, v, 2.6, 5.0, 1.5)


func _ventoux() -> void:
	_voiture_exposee(-5.0, 6.8, H(0xc02a2a), "sol")
	_voiture_exposee(5.0, 6.8, H(0x2a4a8a), "sol")
	_salon(-hx + 3.2, 4.4, H(0x2a5db0), H(0xdfe4ea))
	_plante(-hx + 1.0, 0.8, true)
	_plante(5.0, 0.8)
	# grand bandeau au mur du fond
	var b := Enseigne.creer(g, "VENTOUX · LE PLAISIR DE ROULER", "Neuf · Occasion · Entretien", H(0x2a5db0), Color.WHITE, 10.0, 1.8, true, 80.0)
	b.position = g.L(0, d - 0.3, minf(3.9, h - 1.2))
	b.rotation.y = PI
	# banc de géométrie, râtelier de pneus
	_banc_geometrie(8.0 if absf(8.0 - float(g.portes_u[g.portes_u.size() - 1])) > 2.5 else 6.0, d - 8.0, H(0x2a5db0))
	_ratelier_pneus(-hx + 0.7, d * 0.7, "u+")
	# oriflammes de promotion au-dessus des voitures exposées
	for u: float in [-5.0, 5.0]:
		var f := g.poser(u, d * 0.2 + 0.3, "porte")
		B(f, Vector3(0.04, 1.0, 0.04), Vector3(0, h - 1.0, 0), M(H(0x30343a), 0.5))
		B(f, Vector3(1.5, 0.5, 0.03), Vector3(0, h - 1.7, 0), M(H(0x2a5db0), 0.5, 0.0, 0.3))
	# dehors : pylône « V » et mâts à drapeaux (js/45c)
	var dehors := Node3D.new()
	g.add_child(dehors)
	var pyl := Node3D.new()
	pyl.position = g.L(-hx - 2.6, -1.0)
	dehors.add_child(pyl)
	B(pyl, Vector3(1.0, 9.0, 0.5), Vector3(0, 4.5, 0), M(H(0x2a5db0), 0.5))
	B(pyl, Vector3(1.1, 0.2, 0.6), Vector3(0, 9.1, 0), M(H(0x1a3c78), 0.5))
	for k in 2:
		var lettre := Enseigne.texte(pyl, "V" if k == 0 else "VENTOUX", Color.WHITE, 0.6 if k == 0 else 0.13, 0.9, 140.0)
		lettre.position = Vector3(0, 7.6 if k == 0 else 6.7, (-0.26 if g.su > 0 else 0.26))
		lettre.rotation.y = PI if g.su > 0 else 0.0
	Outils3D.poteau(g.get_node("Collisions"), 0.6, 9.0, g.L(-hx - 2.6, -1.0, 4.5))
	for i in 4:
		var f := Node3D.new()
		f.position = g.L(-hx + 6.0 + i * 5.0, -1.3)
		dehors.add_child(f)
		C(f, 0.05, 7.0, Vector3(0, 3.5, 0), M(H(0xc8ccd0), 0.3, 0.8), 6)
		B(f, Vector3(1.4, 0.9, 0.02), Vector3(0.75, 6.5, 0), M(H(0x2a5db0), 0.6))


func _aurele() -> void:
	_voiture_exposee(-4.8, 6.8, H(0x15151a), "plateau")
	_voiture_exposee(4.8, 6.8, H(0xe6dcc0), "plateau")
	_salon(-hx + 3.0, 4.4, H(0x2a1c14), H(0x15151a))
	# tapis sous le salon
	var t := g.poser(-hx + 3.0, 4.4, "porte")
	B(t, Vector3(4.6, 0.012, 3.8), Vector3(0, 0.025, 0), M(H(0x6a1a1a), 0.9))
	B(t, Vector3(4.4, 0.014, 3.6), Vector3(0, 0.027, 0), M(H(0x3a0e0e), 0.9))
	# lustres au-dessus des voitures exposées
	for u: float in [-4.8, 4.8]:
		C(g.dedans(), 0.9, 0.05, g.L(u, 6.8, h - 0.3), M(H(0xffeccc), 0.3, 0.0, 3.0), 24)
		C(g.dedans(), 1.0, 0.04, g.L(u, 6.8, h - 0.26), M(H(0xc8a050), 0.25, 0.9), 24)
	# vitrine de maquettes au mur de droite
	var vt := g.poser(hx - 0.5, d * 0.3, "u-")
	B(vt, Vector3(2.2, 1.9, 0.5), Vector3(0, 0.95, 0), M(H(0x2a1c14), 0.5))
	B(vt, Vector3(2.0, 1.6, 0.4), Vector3(0, 1.0, 0.02), M(H(0x15151a), 0.4))
	for i in 3:
		B(vt, Vector3(1.9, 0.03, 0.46), Vector3(0, 0.5 + i * 0.5, 0.02), M(H(0xc8a050), 0.25, 0.9))
		for j in 3:
			var c := H([0xc01818, 0xe6dcc0, 0x2a4a8a][(i + j) % 3])
			B(vt, Vector3(0.34, 0.12, 0.2), Vector3(-0.7 + j * 0.7, 0.6 + i * 0.5, 0.05), M(c, 0.3, 0.5))
			B(vt, Vector3(0.18, 0.1, 0.16), Vector3(-0.72 + j * 0.7, 0.7 + i * 0.5, 0.05), M(c, 0.3, 0.5))
	g.collision(hx - 0.5, d * 0.3, 0.6, 2.3, 2.0)
	# bandeau du fond « depuis 1962 », plantes en pot, banc de géométrie
	var b := Enseigne.creer(g, "MAISON AURÈLE", "DEPUIS 1962", H(0x15151b), H(0xe6c46a), 9.0, 1.6, true, 80.0)
	b.position = g.L(0, d - 0.3, minf(4.0, h - 1.2))
	b.rotation.y = PI
	_plante(-hx + 1.0, 0.8, true)
	_plante(5.0, 0.8, true)
	_banc_geometrie(6.0, d - 8.0, H(0xc8a050))
	# dehors : lampadaires dorés de part et d'autre, jardinières, marquise noire liserée d'or
	var dehors := Node3D.new()
	g.add_child(dehors)
	for s: float in [-1.0, 1.0]:
		var l := Node3D.new()
		l.position = g.L(s * (hx - 1.2), -1.0)
		dehors.add_child(l)
		C(l, 0.12, 3.4, Vector3(0, 1.7, 0), M(H(0x15151a), 0.4, 0.6), 8)
		C(l, 0.24, 0.2, Vector3(0, 0.1, 0), M(H(0xc8a050), 0.25, 0.9), 10)
		var globe := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.3
		sm.height = 0.6
		globe.mesh = sm
		globe.material_override = M(H(0xfff0cc), 0.2, 0.0, 2.5)
		globe.position = Vector3(0, 3.6, 0)
		l.add_child(globe)
	for pu in g.portes_u:
		var m := Node3D.new()
		m.position = g.L(pu, -0.2)
		dehors.add_child(m)
		B(m, Vector3(Garage.LARGEUR_PORTE + 1.2, 0.14, 1.3), Vector3(0, Garage.PORTE_H + 0.55, -0.6 * (1.0 if g.su > 0 else -1.0)), M(H(0x15151a), 0.4))
		B(m, Vector3(Garage.LARGEUR_PORTE + 1.2, 0.06, 0.06), Vector3(0, Garage.PORTE_H + 0.42, -1.25 * (1.0 if g.su > 0 else -1.0)), M(H(0xc8a050), 0.25, 0.9))


## Banc de géométrie (js/45g : align) : deux rampes, plateaux tournants, portique de caméras, console.
func _banc_geometrie(u: float, v: float, accent: Color) -> void:
	var l := g.poser(u, v, "porte")
	var gris := M(H(0x3a3f46), 0.5, 0.4)
	for s: float in [-1.0, 1.0]:
		B(l, Vector3(0.62, 0.16, 5.4), Vector3(s * 0.88, 0.17, 0), gris)
		B(l, Vector3(0.62, 0.02, 5.4), Vector3(s * 0.88, 0.26, 0), M(H(0x6a7076), 0.4, 0.6))
		B(l, Vector3(0.06, 0.04, 5.4), Vector3(s * 1.18, 0.27, 0), M(accent, 0.5))
		C(l, 0.26, 0.03, Vector3(s * 0.88, 0.285, 1.6), M(H(0xc8ccd0), 0.3, 0.8), 16)
	var cadre := M(H(0x2a2e34), 0.5, 0.5)
	for s: float in [-1.75, 1.75]:
		B(l, Vector3(0.1, 1.5, 0.1), Vector3(s, 0.95, -2.9), cadre)
	B(l, Vector3(3.6, 0.1, 0.1), Vector3(0, 1.7, -2.9), cadre)
	B(l, Vector3(0.6, 1.0, 0.5), Vector3(2.4, 0.5, 0.8), M(H(0xcfd3d6), 0.5))
	B(l, Vector3(0.5, 0.3, 0.02), Vector3(2.4, 1.32, 0.56), M(H(0x6ad0f0), 0.3, 0.0, 0.8))
	g.collision(u + 2.4 * (-1.0), v + 0.8, 0.7, 0.6)


## Râtelier de pneus (js/45g : tyreRack).
func _ratelier_pneus(u: float, v: float, face: String) -> void:
	var l := g.poser(u, v, face)
	var bleu := M(H(0x2f5aa0), 0.5, 0.4)
	for sx: float in [-1.25, 1.25]:
		B(l, Vector3(0.06, 2.0, 0.5), Vector3(sx, 1.0, 0), bleu)
	for r in 3:
		B(l, Vector3(2.5, 0.04, 0.5), Vector3(0, 0.1 + r * 0.7, 0), M(H(0xb8bcc0), 0.5, 0.4))
		for i in 4:
			Cx(l, 0.31, 0.22, Vector3(-1.0 + i * 0.66, 0.46 + r * 0.7, 0), M(H(0x1a1a1c), 0.85), 16)
	g.collision(u, v, 0.6, 2.6, 2.0)


## Textures des murs extérieurs (enduit, brique, pierre), générées en code.
static var _textures := {}


static func texture_matiere(matiere: int) -> ImageTexture:
	if _textures.has(matiere):
		return _textures[matiere]
	var n := 128
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + matiere
	for y in n:
		for x in n:
			var v := 0.9 + rng.randf() * 0.08
			if matiere == Batiments.BRIQUE:
				# 4 rangs de briques (32 px) décalés, joints clairs
				var rang := y / 16
				var bx := (x + (16 if rang % 2 == 1 else 0)) % 32
				var joint := bx < 2 or y % 16 < 2
				v = 1.05 if joint else 0.62 + 0.12 * sin(float(rang * 7 + (x + (16 if rang % 2 == 1 else 0)) / 32 * 3)) + rng.randf() * 0.08
			elif matiere == Batiments.PIERRE:
				var rang := y / 32
				var bx := (x + rang * 37) % 64
				v = 0.72 if (bx < 1 or y % 32 < 1) else 0.92 + rng.randf() * 0.06
			img.set_pixel(x, y, Color(v, v * (0.92 if matiere == Batiments.BRIQUE else 1.0), v * (0.88 if matiere == Batiments.BRIQUE else 0.98)))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_textures[matiere] = t
	return t


# ═══════════ Scuderia Brivio (js/45c, js/45g : garage4) : course ═══════════

func _scuderia() -> void:
	var rouge := H(0xc01818)
	_voiture_exposee(-hx + 3.5, 6.0, rouge, "podium")
	# damier au sol devant le podium
	var ck := g.poser(-hx + 3.5, 2.2, "porte")
	for i in 7:
		for j in 2:
			B(ck, Vector3(0.4, 0.012, 0.4), Vector3(-1.2 + i * 0.4, 0.016, -0.2 + j * 0.4), M(H(0x111111) if (i + j) % 2 else H(0xf4f4f4), 0.5))
	# mur de pneus rouges et blancs (mur de gauche)
	for i in 8:
		var p := g.poser(-hx + 1.0, d * 0.55 + i * 0.62, "u+")
		for k in 3:
			C(p, 0.32, 0.28, Vector3(0, 0.14 + k * 0.28, 0), M(H(0x1a1a1c), 0.85), 16)
			C(p, 0.2, 0.29, Vector3(0, 0.14 + k * 0.28, 0), M(rouge if (i + k) % 2 else H(0xf4f4f4), 0.5), 12)
	g.collision(-hx + 1.0, d * 0.55 + 2.2, 1.0, 5.2)
	# poste de télémétrie : trois écrans, tabourets
	var tel := g.poser(0.0, 2.0, "fond")
	B(tel, Vector3(3.2, 0.06, 0.8), Vector3(0, 0.76, 0), M(H(0x1a1a1c), 0.4))
	for sx: float in [-1.5, 1.5]:
		B(tel, Vector3(0.06, 0.74, 0.7), Vector3(sx, 0.37, 0), M(H(0x30343a), 0.5, 0.5))
	for k in 3:
		B(tel, Vector3(0.9, 0.55, 0.04), Vector3((k - 1) * 0.95, 1.25, 0.2), M(H(0x0e1013), 0.4))
		B(tel, Vector3(0.82, 0.45, 0.01), Vector3((k - 1) * 0.95, 1.25, 0.177), M(H([0x1fbf5a, 0x2a8af0, 0xf0a020][k]), 0.3, 0.0, 1.0))
	for sx: float in [-0.9, 0.9]:
		C(tel, 0.2, 0.05, Vector3(sx, 0.62, -0.9), M(H(0x2a2c30), 0.5), 12)
		C(tel, 0.03, 0.5, Vector3(sx, 0.34, -0.9), M(H(0x55595e), 0.4, 0.7), 6)
	g.collision(0.0, 2.0, 3.3, 0.9)
	# bannières rouges et blanches au mur de droite, couvertures chauffantes empilées
	for v: float in [d * 0.62, d * 0.78]:
		var b := g.poser(hx - 0.3, v, "u-", 2.6)
		B(b, Vector3(1.2, 2.2, 0.03), Vector3.ZERO, M(rouge, 0.6))
		B(b, Vector3(0.25, 2.2, 0.035), Vector3.ZERO, M(H(0xf4f4f4), 0.6))
	var cw := g.poser(hx - 1.6, d * 0.85, "u-")
	for k in 3:
		B(cw, Vector3(1.0, 0.1, 1.0), Vector3(0, 0.05 + k * 0.1, 0), M(H(0x1a1a1a) if k % 2 else rouge, 0.7))
	_banc_geometrie(0.0, d - 8.0, rouge)
	var bande := Enseigne.creer(g, "SCUDERIA BRIVIO", "ON NE LÂCHE RIEN", rouge, Color.WHITE, 9.0, 1.7, true, 80.0)
	bande.position = g.L(-hx * 0.2, d - 0.3, minf(3.6, h - 1.2))
	bande.rotation.y = PI
	# dehors : mâts à drapeaux rouges, marquise noire liserée de rouge
	var dehors := Node3D.new()
	g.add_child(dehors)
	for i in 5:
		var f := Node3D.new()
		f.position = g.L(-hx + 3.0 + i * 5.5, -1.2)
		dehors.add_child(f)
		C(f, 0.05, 6.5, Vector3(0, 3.25, 0), M(H(0x222222), 0.4, 0.6), 6)
		B(f, Vector3(1.3, 0.85, 0.02), Vector3(0.7, 6.0, 0), M(rouge, 0.6))
	for pu in g.portes_u:
		var m := Node3D.new()
		m.position = g.L(pu, -0.2)
		dehors.add_child(m)
		var sens := 1.0 if g.su > 0 else -1.0
		B(m, Vector3(Garage.LARGEUR_PORTE + 1.4, 0.18, 1.2), Vector3(0, Garage.PORTE_H + 0.5, -0.5 * sens), M(H(0x1a1a1c), 0.5))
		B(m, Vector3(Garage.LARGEUR_PORTE + 1.4, 0.14, 0.12), Vector3(0, Garage.PORTE_H + 0.37, -1.1 * sens), M(rouge, 0.5))


# ═══════════ Atelier de la Rue Basse (garage5) : petit atelier de quartier ═══════════

func _rue_basse() -> void:
	# coin d'attente le long de la façade (hors des allées des ponts)
	var banc := g.poser(-hx + 2.7, 1.1, "fond")
	B(banc, Vector3(1.8, 0.1, 0.5), Vector3(0, 0.46, 0), M(H(0x5a3a22), 0.7))
	B(banc, Vector3(1.8, 0.5, 0.08), Vector3(0, 0.8, -0.22), M(H(0x5a3a22), 0.7))
	for sx: float in [-0.8, 0.8]:
		B(banc, Vector3(0.08, 0.44, 0.4), Vector3(sx, 0.22, 0), M(H(0x30343a), 0.5, 0.5))
	g.collision(-hx + 2.7, 1.1, 1.9, 0.6)
	_plante(-1.6, 0.8)
	# tableau des tarifs (js/45g : 80, 130, 55, 40 €) et étagère de bidons
	var tab := g.poser(hx - 0.3, 6.75, "u-", 2.2)
	B(tab, Vector3(1.8, 1.0, 0.03), Vector3.ZERO, M(H(0xf2ecd2), 0.8))
	B(tab, Vector3(1.8, 0.28, 0.035), Vector3(0, 0.36, 0), M(H(0x2f8a4a), 0.7))
	Enseigne.texte(tab, "TARIFS", Color.WHITE, 0.14, 1.0, 30.0).position = Vector3(0, 0.36, 0.02)
	var l := Enseigne.texte(tab, "Vidange ........... 80 €\nFreins ............ 130 €\nPneus ............... 55 €\nDiagnostic ....... 40 €", Color(0.13, 0.13, 0.13), 0.06, 1.6, 25.0)
	l.position = Vector3(0, -0.12, 0.02)
	_rayon_bidons(hx - 0.4, d * 0.75)


func _rayon_bidons(u: float, v: float) -> void:
	var sh := g.poser(u, v, "u-")
	for y: float in [1.2, 1.8]:
		B(sh, Vector3(2.0, 0.04, 0.4), Vector3(0, y, 0), M(H(0x6a5034), 0.7))
	for s: float in [-0.95, 0.95]:
		B(sh, Vector3(0.04, 1.8, 0.04), Vector3(s, 0.9, 0), M(H(0x3a444e), 0.5, 0.5))
	var c: Array[int] = [0xe8c020, 0x2a7a3a, 0xc02020, 0x1f4a8a, 0xf0f0f0]
	for i in 5:
		C(sh, 0.09, 0.26, Vector3(-0.8 + i * 0.4, 1.35, 0), M(H(c[i]), 0.45), 10)
		C(sh, 0.09, 0.26, Vector3(-0.8 + i * 0.4, 1.95, 0), M(H(c[(i + 2) % 5]), 0.45), 10)
	g.collision(u, v, 0.5, 2.1, 2.0)


# ═══════════ Garage Delmas et Fils (garage6) : garage familial ═══════════

func _delmas() -> void:
	# bureau d'« & Fils » entre les allées, classeur, banc, plante
	var b := g.poser(-4.2, 1.6, "fond")
	B(b, Vector3(1.6, 0.06, 0.8), Vector3(0, 0.76, 0), M(H(0x8a6a44), 0.6))
	for sx: float in [-0.75, 0.75]:
		B(b, Vector3(0.06, 0.74, 0.7), Vector3(sx, 0.37, 0), M(H(0x30343a), 0.5, 0.5))
	B(b, Vector3(0.5, 0.34, 0.04), Vector3(0.2, 1.1, 0.18), M(H(0x15171a), 0.4))
	B(b, Vector3(0.6, 1.3, 0.5), Vector3(-1.3, 0.65, 0), M(H(0x8a9096), 0.5, 0.4))
	g.collision(-4.6, 1.6, 2.5, 0.9)
	_plante(-2.4, 0.8)
	_banc_geometrie(4.2, d - 8.0, H(0xd8841a))
	_ratelier_pneus(hx - 0.7, d * 0.78 - 0.5, "u-")
	var photo := g.poser(-hx + 0.3, d * 0.78, "u+", 1.9)
	B(photo, Vector3(0.9, 0.7, 0.03), Vector3.ZERO, M(H(0x6a4a2a), 0.6))
	B(photo, Vector3(0.78, 0.58, 0.035), Vector3.ZERO, M(H(0xd8c8a0), 0.7))
	Enseigne.texte(photo, "DELMAS\n& FILS\n1974", H(0x3a2a1a), 0.07, 0.7, 20.0).position = Vector3(0, 0, 0.02)


# ═══════════ Grand Garage de l'Esplanade (garage7) : grand garage vitré ═══════════

func _esplanade() -> void:
	_salon(-12.5, 4.6, H(0x1a6a9a), H(0xdfe4ea))
	var tapis := g.poser(-12.5, 4.6, "porte")
	B(tapis, Vector3(4.4, 0.012, 5.2), Vector3(0, 0.016, 0), M(H(0xc8d4e0), 0.9))
	B(tapis, Vector3(4.2, 0.014, 5.0), Vector3(0, 0.018, 0), M(H(0xe8eef4), 0.9))
	_plante(-8.8, 3.4)
	_plante(-10.0, 7.6)
	var cafe := g.poser(-11.0, 1.0, "fond")
	B(cafe, Vector3(1.2, 1.0, 0.6), Vector3(0, 0.5, 0), M(H(0xdfe4ea), 0.5))
	B(cafe, Vector3(1.3, 0.05, 0.7), Vector3(0, 1.02, 0), M(H(0x1a6a9a), 0.4))
	B(cafe, Vector3(0.4, 0.35, 0.3), Vector3(0, 1.2, -0.1), M(H(0x2f3338), 0.4, 0.4))
	g.collision(-11.0, 1.0, 1.4, 0.8)
	var bienvenue := Enseigne.creer(g, "Bienvenue", "Café offert en salle d'attente", H(0x0e2a40), Color.WHITE, 2.0, 1.0, true, 40.0)
	bienvenue.position = g.L(-12.5, 0.32, 2.8)
	_banc_geometrie(0.0, d - 8.0, H(0x1a6a9a))
	_ratelier_pneus(-hx + 0.7, d * 0.72, "u+")
	_ratelier_pneus(-hx + 0.7, d * 0.72 + 3.2, "u+")


# ═══════════ Prépa Vallon (tune1) : sport et rallye, banc de puissance ═══════════

func _prepa_vallon() -> void:
	var jaune := H(0xe8a020)
	# banc de puissance : rouleaux dans une fosse, ventilateur, console (js/58 : banc)
	var bp := g.poser(0.0, d - 7.5, "porte")
	B(bp, Vector3(2.6, 0.02, 1.6), Vector3(0, 0.012, 1.2), M(H(0x1a1a1c), 0.6))
	for z: float in [0.9, 1.5]:
		Cx(bp, 0.16, 2.2, Vector3(0, 0.02, z), M(H(0x9aa0a6), 0.3, 0.9), 16)
	for s: float in [-1.0, 1.0]:
		B(bp, Vector3(0.12, 0.03, 1.6), Vector3(s * 1.35, 0.03, 1.2), M(jaune, 0.5))
	var ventilo := Node3D.new()
	ventilo.position = Vector3(0, 0, -1.8)
	bp.add_child(ventilo)
	B(ventilo, Vector3(1.4, 1.4, 0.5), Vector3(0, 0.9, 0), M(H(0x2a2c30), 0.5, 0.4))
	Cz(ventilo, 0.55, 0.52, Vector3(0, 0.9, 0), M(H(0x101012), 0.5), 24)
	B(bp, Vector3(0.6, 1.2, 0.4), Vector3(2.0, 0.6, 1.0), M(H(0x2a2c30), 0.5))
	B(bp, Vector3(0.5, 0.35, 0.02), Vector3(2.0, 1.3, 0.79), M(H(0x2ad070), 0.3, 0.0, 1.0))
	g.collision(0.0, d - 7.5 + 1.8, 1.5, 0.6)
	g.collision(2.0, d - 7.5 - 1.0, 0.7, 0.5)
	var p := Enseigne.creer(g, "BANC DE PUISSANCE", "ch · N·m · 0-100", H(0x15161a), jaune, 3.4, 0.8, true, 50.0)
	p.position = g.L(0.0, d - 7.5 - 1.8, 2.8)
	p.rotation.y = PI
	# râtelier de pneus de course, sièges baquets, arceau au mur, bandes jaunes
	_ratelier_pneus(hx - 0.7, d * 0.75, "u-")
	for i in 2:
		var sb := g.poser(-hx + 0.6, d * 0.6 + i * 0.9, "u+")
		B(sb, Vector3(0.55, 0.12, 0.5), Vector3(0, 0.45, 0), M(H(0x15161a), 0.6))
		B(sb, Vector3(0.55, 0.8, 0.12), Vector3(0, 0.85, -0.22), M(H(0x15161a), 0.6))
		B(sb, Vector3(0.1, 0.5, 0.02), Vector3(0, 1.0, -0.15), M(jaune, 0.5))
	var arceau := g.poser(-hx + 0.25, d * 0.82, "u+", 1.6)
	for s: float in [-0.7, 0.7]:
		Cx(arceau, 0.03, 0.05, Vector3(s, 0, 0), M(H(0x2a2c30), 0.3, 0.8), 6)
		B(arceau, Vector3(0.05, 1.4, 0.05), Vector3(s, 0, 0.05), M(H(0xc8ccd0), 0.3, 0.9))
	B(arceau, Vector3(1.45, 0.05, 0.05), Vector3(0, 0.7, 0.05), M(H(0xc8ccd0), 0.3, 0.9))
	for v: float in [d * 0.21, d * 0.42]:
		var b := g.poser(hx - 0.3, v, "u-", 2.8)
		B(b, Vector3(1.2, 1.8, 0.03), Vector3.ZERO, M(H(0x15161a), 0.6))
		B(b, Vector3(1.2, 0.3, 0.035), Vector3(0, -0.6, 0), M(jaune, 0.6))


# ═══════════ Atelier Éclat (tune2) : style et carrosserie, cabine de peinture ═══════════

func _atelier_eclat() -> void:
	var violet := H(0x8a2ad0)
	# cabine de peinture vitrée au fond, entre les allées ; ouverte vers les portes : les voitures y entrent en marche avant
	var cab := g.poser(0.0, d - 7.0, "fond")
	var cadre := M(H(0xdcdce4), 0.4, 0.5)
	var verre := StandardMaterial3D.new()
	verre.albedo_color = Color(0.85, 0.85, 0.95, 0.2)
	verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	verre.roughness = 0.05
	for s: float in [-1.0, 1.0]:
		B(cab, Vector3(0.1, 3.0, 5.0), Vector3(s * 2.8, 1.5, 0), cadre)
		B(cab, Vector3(0.03, 2.6, 4.8), Vector3(s * 2.78, 1.5, 0), verre).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B(cab, Vector3(5.7, 0.4, 5.0), Vector3(0, 3.1, 0), cadre)
	B(cab, Vector3(5.5, 0.05, 4.8), Vector3(0, 2.88, 0), M(H(0xf8f6ff), 0.3, 0.0, 2.0))
	B(cab, Vector3(5.6, 3.0, 0.1), Vector3(0, 1.5, 2.5), cadre)
	B(cab, Vector3(5.4, 0.02, 4.8), Vector3(0, 0.012, 0), M(H(0x9a9aa6), 0.5, 0.3))
	B(cab, Vector3(0.6, 2.2, 0.6), Vector3(3.3, 1.1, 1.8), M(H(0x6a6a74), 0.5, 0.4))
	for x: float in [-2.8, 2.8]:
		g.collision(x, d - 7.0, 0.2, 5.0, 3.0)
	g.collision(0.0, d - 7.0 + 2.5, 5.7, 0.2, 3.0)
	var en := Enseigne.creer(g, "CABINE DE PEINTURE", "Portes fermées pendant l'application", violet, Color.WHITE, 3.4, 0.7, true, 50.0)
	en.position = g.L(0.0, d - 7.0 - 2.65, 3.6)
	en.rotation.y = PI
	# mur de jantes (présentoir) et nuancier de teintes
	var mj := g.poser(hx - 0.3, d * 0.37, "u-", 0.0)
	B(mj, Vector3(3.2, 2.2, 0.04), Vector3(0, 1.6, 0), M(H(0x2a2a30), 0.6))
	for i in 4:
		for j in 2:
			var c := Cz(mj, 0.3, 0.06, Vector3(-1.2 + i * 0.8, 1.1 + j * 0.9, 0.06), M(H([0xc8ccd0, 0x1a1a1c, 0xd8b040, 0x8a2ad0][(i + j) % 4]), 0.25, 0.9), 20)
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var nuancier := g.poser(-hx + 0.3, d * 0.6, "u+", 1.8)
	for i in 12:
		B(nuancier, Vector3(0.18, 0.18, 0.02), Vector3(-1.1 + (i % 6) * 0.44, 0.25 - (i / 6) * 0.45, 0), M(Color.from_hsv(i / 12.0, 0.65, 0.85), 0.2, 0.3))
	_plante(-2.4, 0.8)
	_plante(2.4, 0.8)
