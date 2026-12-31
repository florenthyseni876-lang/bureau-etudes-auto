// Murs extérieurs des garages : matière (enduit, brique, pierre) projetée selon les trois axes du monde, comme le faisait
// StandardMaterial3D, et la nuit la lueur des appliques et de la rue. Aucune vraie lumière.
shader_type spatial;

#include "res://scripts/monde/salissures.gdshaderinc"

uniform vec4 teinte : source_color = vec4(1.0);
uniform sampler2D matiere : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float echelle = 0.5;
uniform float nuit : hint_range(0.0, 1.0) = 0.0;
uniform vec4 lampes[8];            // appliques, dans le monde (xyz)
uniform int nb_lampes = 0;
uniform float haut = 5.0;          // hauteur des murs (m)
uniform vec2 devant = vec2(0.0);   // normale de la façade d'accueil : elle reste propre, sans grille ni descente
uniform bool usure = true;         // qualité Basse : sans

varying vec3 pos_monde;
varying vec3 poids;
varying vec2 vers;                 // normale du mur, vue de dessus

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vers = n.xz;
	n = abs(n);
	poids = n / dot(n, vec3(1.0));
}

void fragment() {
	vec3 p = pos_monde * echelle * vec3(1.0, -1.0, 1.0);
	vec3 c = texture(matiere, p.xy).rgb * poids.z + texture(matiere, p.xz).rgb * poids.y + texture(matiere, p.zy * vec2(-1.0, 1.0)).rgb * poids.x;
	c *= teinte.rgb;
	float rugosite = 0.9;
	float metal = 0.0;
	vec2 taille_pixel = fwidth(vec2(abs(poids.x) > 0.5 ? pos_monde.z : pos_monde.x, pos_monde.y));
	if (usure && poids.y < 0.5) {
		bool est_ouest = poids.x > 0.5;
		float s = est_ouest ? pos_monde.z : pos_monde.x;
		float graine = floor((est_ouest ? pos_monde.x : pos_monde.z) * 0.5 + 0.25) + (est_ouest ? 40.0 : 0.0);
		c = user_salir(c, s, pos_monde.y, haut, graine);
		if (dot(vers, devant) < 0.5 && dot(devant, devant) > 0.5) {
			c = user_equiper(c, s, pos_monde.y, haut, max(taille_pixel.x, taille_pixel.y), graine, rugosite, metal);
		}
	}
	ALBEDO = c;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	if (nuit > 0.01) {
		// pied de mur éclairé par la rue
		vec3 lueur = vec3(1.0, 0.74, 0.48) * 0.17 * exp(-max(pos_monde.y, 0.0) * 0.22);
		// chaque applique éclaire surtout vers le bas, en éventail
		for (int i = 0; i < nb_lampes; i++) {
			vec3 v = lampes[i].xyz - pos_monde;
			float bas = max(v.y, 0.0);
			float large = 1.0 + 0.55 * bas;
			lueur += vec3(1.0, 0.86, 0.66) * 1.5 * exp(-dot(v.xz, v.xz) / (large * large)) * exp(-bas * 0.3) * smoothstep(-0.7, 0.25, v.y);
		}
		EMISSION = ALBEDO * lueur * nuit;
	}
}
