class_name CaractereVoitures
extends RefCounted
## Passe « caractère » (ajout Godot, au-delà de la version web) : retouches par modèle pour que les citadines et les
## compactes les plus courantes se reconnaissent au premier coup d'œil — dessin des optiques, calandre, toit de couleur
## contrastée, optiques sur deux étages, jonc chromé du vitrage, feux arrière. Toujours sans logo.
## Ces retouches s'appliquent après celles de carrosseries.json (fusion en profondeur pour lampe, calandre, prise).
##
## Clés propres à Godot :
##   toit_contraste : couleur du toit (« #rrggbb ») — Galet, Escale, 28 Cross
##   lampe.clair    : optique à fond chromé et paraboles, sans feu de jour (avant 2010) ; sinon fond noir et lentilles
##   jonc_vitrage   : "bas" (jonc chromé sous les vitres) ou "tour" (tout autour), même sur les populaires
##   ceinture_montante : le bas des vitres remonte vers l'arrière (m, au bout de la vitre)

const RETOUCHES := {
	# Thalie V : optiques fines et effilées qui pointent vers la calandre, jonc chromé sous les vitres
	"clio5": {"lampe": {"xi": 0.42, "xo": 0.985, "h": 0.068, "mont": 0.065, "tour": 0.28}, "jonc_vitrage": "bas"},
	# Noroît VII : optiques rectangulaires et horizontales, calandre fine dans leur prolongement
	"golf7": {"lampe": {"xi": 0.33, "h": 0.085, "mont": 0.0, "tour": 0.12}},
	# 38 II : optiques très fines et étirées sur l'aile, jonc chromé tout autour des vitres
	"p308": {"lampe": {"xi": 0.40, "xo": 0.985, "h": 0.058, "mont": 0.07, "tour": 0.27}, "jonc_vitrage": "tour"},
	# Galet II : optiques arrondies, toit blanc, feux arrière dans les ailes
	"c3": {"visage": "std", "airbump": false, "lampe": {"xi": 0.4, "xo": 0.95, "h": 0.105, "mont": 0.02, "tour": 0.12}, "toit_contraste": "#ececea", "queue": "enveloppe", "feuXi": 0.6},
	"captur2": {"toit_contraste": "#141518"},
	"p2008": {"toit_contraste": "#141518"},
	# 28 I : grandes optiques en amande qui remontent sur l'aile
	"p208": {"lampe": {"h": 0.09, "mont": 0.07, "tour": 0.3}},
	# Thalie IV : optiques hautes en amande, calandre noire large et basse
	"clio4": {"lampe": {"xi": 0.36, "h": 0.105, "mont": 0.04, "tour": 0.22}, "calandre": {"w": 0.5, "h": 0.06}},
	# Dunara II : optiques hautes et droites, grande calandre chromée
	"sandero": {"lampe": {"h": 0.12, "mont": 0.015, "tour": 0.1}, "calandre": {"w": 0.5, "h": 0.1, "barres": 4, "cadre": true}},
	# Morgane III : optiques en boomerang très remontées
	"megane3": {"lampe": {"h": 0.09, "mont": 0.06, "tour": 0.3}},
	"corsa6": {"lampe": {"h": 0.07, "mont": 0.05, "tour": 0.22}},
	# optiques à fond clair et paraboles : modèles des années 1990 et 2000 (et utilitaires)
	"p206": {"lampe": {"clair": true, "h": 0.11, "tour": 0.24}},
	"golf4": {"lampe": {"clair": true}},
	"kangoo2": {"lampe": {"clair": true}},
	"partner2": {"lampe": {"clair": true}},
	"twingo2": {"sourire": 0.0, "lampe": {"clair": true}},
}

const PROFONDES := ["lampe", "calandre", "prise"]


## Fusionne les retouches d'un modèle dans ses paramètres de forme.
static func appliquer(f: Dictionary, id: String) -> void:
	var g := GabaritsVoiture.de(id)
	if not g.is_empty():
		f.merge(g, true)
		f["toit_en_arc"] = true
	var r: Dictionary = RETOUCHES.get(id, {})
	for k: String in r:
		if PROFONDES.has(k) and f.get(k) is Dictionary:
			var d: Dictionary = (f[k] as Dictionary).duplicate()
			d.merge(r[k], true)
			f[k] = d
		else:
			f[k] = r[k]


## Toit de couleur contrastée : panneau posé sur le toit (entre le haut du pare-brise et le haut de la lunette).
static func toit(S: FormeCaisse) -> GeoVoiture:
	var za := S.zRf - 0.02
	var zb := S.zRr + 0.02
	var fn := func(s: float, t: float) -> Vector3:
		var z := lerpf(za, zb, s)
		var g := S.gz(z)
		# jusqu'au bord du toit : la partie extérieure suit l'arrondi d'arête (le toit contrasté se voit de côté)
		var x := (g.wt + 0.004) * (2.0 * t - 1.0)
		var y := S.dessus_y(g, x) + 0.005
		return Vector3(x, y, z)
	return GeoVoiture.nappe(24, 20, fn, Vector3.UP)
