extends RefCounted
## Fiche de la compacte du joueur : générique, inspirée d'une Golf VII 1.4 essence turbo (sans logo).
## Même format que les fiches du catalogue web (Catalogues.voiture(id), js/44-meca-voitures.js), plus « braquage »
## (diamètre de braquage entre trottoirs, m : écart volontaire à la règle web, voir PhysiqueVoiture.creer).

const FICHE := {
	"id": "compacte", "mk": "", "mo": "Compacte", "nom_complet": "Compacte 1.4 turbo", "kind": "berline", "body": "hatch",
	"L": 4.255, "W": 1.799, "H": 1.452, "WB": 2.637,
	"mass": 1250.0, "drive": "fwd", "loc": "front", "gb": "man", "gears": 6,
	"tyre": "205/55 R16", "ev": false,
	"eng": {"nom": "1.4 TSI 125", "fuel": "essence", "asp": "turbo", "ch": 125.0, "nm": 200.0, "rpm": 6000.0, "ccm": 1395, "visc": "5W-30"},
	"huile_l": 4.0,
	"braquage": 10.9,
}
