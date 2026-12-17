extends RefCounted
## Fiche de la compacte du joueur : générique, inspirée d'une Golf VII 1.4 essence turbo (sans logo).
## Mêmes champs que les fiches MWCARS de la version web (js/44-meca-voitures.js).

const FICHE := {
	"nom": "Compacte 1.4 turbo",
	"L": 4.255, "W": 1.799, "H": 1.452, "WB": 2.637,
	"mass": 1250.0,
	"ch": 125.0, "nm": 200.0, "rpm": 6000.0,
	"fuel": "essence", "turbo": true, "ccm": 1395,
	"gb": "man", "gears": 6,
	"kind": "berline", "drive": "fwd",
	"tyre": "205/55 R16",
	"braquage": 10.9,   # diamètre de braquage entre trottoirs (m), valeur constructeur d'une compacte de ce gabarit
	"huile_l": 4.0,
}
