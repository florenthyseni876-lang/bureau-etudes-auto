class_name TerrainReserve
extends RefCounted
## « Réserver le terrain » (nouveau par rapport au web, voulu par le joueur ; PARITE.md) : 5 000 € versés d'avance sur le terrain industriel,
## comptés dans les 48 000 € de la marque et rendus en entier si l'on renonce. Le chantier avance sous les yeux du joueur avec l'argent
## réuni : panneau à son nom, puis fondations à la moitié, charpente aux trois quarts. Une étape atteinte reste acquise.
## État dans c.terrain : {etape: 1 à 3} ; absent ou null : pas de réservation (parties d'avant comprises).

const PRIX := 5000.0
const ETAPES := [[1, 0.0, "le panneau porte le nom de votre marque"], [2, 0.5, "la clôture, les engins et les fondations"], [3, 0.75, "la charpente du hall et des bureaux"]]


static func reserve(car: Carriere) -> bool:
	return car.c.get("terrain") is Dictionary


static func acompte(car: Carriere) -> float:
	return PRIX if reserve(car) else 0.0


## À qui peut fonder ici : ingénieur ou propriétaire d'un garage, pas encore de marque.
static func possible(car: Carriere) -> bool:
	return car.marque.G.is_empty() and not reserve(car) and not Partie.invite and (car.c.emp == "ing" or not car.garages_possedes().is_empty())


## Part de l'apport déjà réunie, acompte compris.
static func part(car: Carriere) -> float:
	return (Partie.argent - car.du() + acompte(car)) / float((ReglesCarriere.donnees().fondation as Dictionary).capital)


static func reserver(car: Carriere, nom: String) -> bool:
	nom = nom.strip_edges().left(30)
	if nom == "" or not possible(car) or Partie.argent < PRIX:
		return false
	car.immo.s.brand = nom
	car.c.terrain = {"etape": 1}
	Partie.prelever(PRIX, "Terrain réservé")
	avancer(car)
	car.immo.maj_monde()
	return true


## Renoncer : tout est rendu, le terrain est de nouveau à vendre.
static func annuler(car: Carriere) -> bool:
	if not reserve(car) or Partie.invite:
		return false
	car.c.terrain = null
	Partie.argent += PRIX
	Partie.argent_change.emit(Partie.argent)
	Interface.notifier("Réservation annulée : %s vous sont rendus." % Partie.euros(PRIX), "bien")
	car.immo.maj_monde()
	return true


## L'argent a changé (Partie.argent_change) : le chantier passe peut-être à l'étape suivante ; il ne recule jamais.
static func avancer(car: Carriere) -> void:
	if not reserve(car) or Partie.invite or not car.marque.G.is_empty():
		return
	var p := part(car)
	var e := int(car.c.terrain.etape)
	var n := e
	for x: Array in ETAPES:
		if p >= float(x[1]):
			n = maxi(n, int(x[0]))
	if n == e:
		return
	car.c.terrain.etape = n
	Interface.notifier("Votre terrain avance : %s. Passez voir le chantier." % ETAPES[n - 1][2], "bien")
	car.immo.maj_monde()


## Ce que l'on voit sur le terrain : [nom, étape] ; ["", 0] sans réservation.
static func chantier(car: Carriere) -> Array:
	if not reserve(car) or not car.marque.G.is_empty():
		return ["", 0]
	var nom := str(car.immo.s.get("brand", ""))
	return [nom if nom != "" else "Automobiles Nouvelles", clampi(int(car.c.terrain.get("etape", 1)), 1, 3)]


## Ce que dit le panneau du terrain sur l'avancement.
static func texte(car: Carriere) -> String:
	var capital := float((ReglesCarriere.donnees().fondation as Dictionary).capital)
	var e := int(chantier(car)[1])
	var t := "Réuni : %s sur %s, acompte compris (%d %%)." % [Partie.euros(maxf(0.0, part(car) * capital)), Partie.euros(capital), clampi(int(part(car) * 100.0), 0, 100)]
	if e < 3:
		return t + "\nÀ %d %% : %s." % [int(float(ETAPES[e][1]) * 100.0), ETAPES[e][2]]
	return t + "\nLa charpente est debout : il ne reste plus qu'à fonder votre marque."
