// Matériau des pièces fusionnées par Outils3D.fusionner : la couleur de chaque pièce est dans les couleurs de sommets
// (sRGB), rugosité dans UV2.x, métal et émission dans UV2.y (métal + 2 × quarts d'émission). Un seul appel de rendu pour des
// dizaines de matériaux unis différents. Grand mur extérieur à salir (Outils3D.mur_exterieur) : UV2.x + 2 × sa hauteur en décimètres.
shader_type spatial;

#include "res://scripts/monde/salissures.gdshaderinc"

uniform bool usure = true;        // qualité Basse : sans

instance uniform float eclairage = 1.0;      // hall fermé : en veilleuse (HallVitre.regler_heure)
uniform float nuit = 0.0;   // enseignes et fonds lumineux (émission faible) : trois fois plus vifs la nuit

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

varying flat vec2 v_matiere;     // métal, émission
varying flat vec3 v_mur;         // hauteur (0 : pas un mur), sens est-ouest, graine
varying vec3 v_monde;

void vertex() {
	float q = floor(UV2.y * 0.5 + 0.001);
	v_matiere = vec2(UV2.y - q * 2.0, q * 0.25);
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mur = vec3(0.0);
	if (UV2.x > 1.5) {
		vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
		bool est_ouest = abs(n.x) > abs(n.z);
		v_mur = vec3(abs(n.y) > 0.5 ? 0.0 : floor(UV2.x * 0.5) * 0.1, est_ouest ? 1.0 : 0.0, floor((est_ouest ? v_monde.x : v_monde.z) * 0.5 + 0.25));
	}
}

void fragment() {
	float emission = v_matiere.y;
	vec3 c = lineaire(COLOR.rgb);
	float rugosite = mod(UV2.x, 2.0);
	float metal = v_matiere.x;
	float s = v_mur.y > 0.5 ? v_monde.z : v_monde.x;
	vec2 pixel = fwidth(vec2(s, v_monde.y));
	if (usure && v_mur.x > 0.0) {
		c = user_salir(c, s, v_monde.y, v_mur.x, v_mur.z);
		c = user_equiper(c, s, v_monde.y, v_mur.x, max(pixel.x, pixel.y), v_mur.z, rugosite, metal);
	}
	ALBEDO = c;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	EMISSION = c * emission * (emission < 0.9 ? 1.0 + 2.2 * nuit : 1.0) * eclairage;
}
