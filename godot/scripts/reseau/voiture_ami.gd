class_name VoitureAmi
extends Voiture
## Voiture de l'autre joueur : sa conduite est calculée chez lui, ici on la suit (position, vitesse, braquage, régime). Même
## carrosserie, mêmes sons et mêmes phares qu'une voiture normale ; c'est un obstacle pour nous et pour la circulation.

var cible := {}                     ## état lissé (SuiviAmi)


func _physics_process(delta: float) -> void:
	if cible.is_empty():
		return
	var p := physique
	var u_avant := p.u
	var ry_avant := p.ry
	p.x = cible.vx
	p.z = cible.vz
	p.ry = cible.vc
	p.u = cible.vu
	p.w = 0.0
	p.r = 0.0
	p.steer = cible.vb
	p.volant = clampf(p.steer / 0.6, -1.0, 1.0)
	p.gmp.rpm = cible.vr
	var k := minf(1.0, delta * 8.0)
	p.ax = lerpf(p.ax, clampf((p.u - u_avant) / delta, -12.0, 12.0), k)
	p.ay = lerpf(p.ay, clampf(wrapf(p.ry - ry_avant, -PI, PI) / delta * p.u, -12.0, 12.0), k)
	position.x = p.x
	position.z = p.z
	rotation.y = p.ry
	hauteur_imposee = NAN if cible.vh < 0.0 else float(cible.vh)
	commande_externe = {"gaz": cible.vg} if cible.vo else {}
	_suivre_sol(delta)
	pleins_phares = phares_allumes and cible.vo and cible.pp
	if cible.vo or absf(p.u) > 0.05 or absf(u_avant) > 0.05 or absf(p.ax) > 0.05:
		_animer(commande_externe, delta)
		son.klaxon = cible.vo and cible.kl
	else:
		son.actif = false
		son.klaxon = false
