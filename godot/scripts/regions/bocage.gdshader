// Haies hautes et lisières de bois (Bocage) : feuillage massif, sombre au pied, à la crête déchiquetée. Un maillage par quartier de campagne.
// COLOR = teinte (sRGB), alpha 0 : matière unie (chemin de terre, ballot, pylône) ; UV = (abscisse en mètres, hauteur relative : 1 au sommet du massif, au-delà les cimes qui dépassent).
shader_type spatial;
render_mode cull_disabled;

#include "res://scripts/monde/grain_sol.gdshaderinc"

varying vec3 v_monde;
varying vec3 v_face;

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	v_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_face = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = lineaire(COLOR.rgb);
	bool feuillage = COLOR.a > 0.5;
	vec2 p = vec2(UV.x, v_monde.y);
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	// la crête : des cimes inégales, puis les feuilles du bord
	float cime = gs_bruit(vec2(UV.x * 0.55, 3.0)) * 0.6 + gs_bruit(vec2(UV.x * 1.9, 8.0)) * 0.4;
	float bord = UV.y + (gs_bruit(p * 7.0) - 0.5) * 0.16 * (1.0 - smoothstep(0.05, 0.25, pixel));
	if (feuillage) {
		// tout près, ou vu du dedans : le massif s'efface comme les feuilles posées dessus (arbre.gdshader)
		float d = length(VERTEX);
		float dedans = step(dot(v_face, CAMERA_POSITION_WORLD - v_monde), 0.0) * (1.0 - smoothstep(6.0, 12.0, d));
		if (smoothstep(1.0, 2.6, d) * (1.0 - dedans) < fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 0.98 + 0.01) {
			discard;
		}
	}
	// de près, le massif reste sous les feuilles que Verdure pose dessus : sa crête ne se voit pas
	if (feuillage && bord > (0.86 + 0.46 * cime) * mix(0.62, 1.0, smoothstep(12.0, 45.0, length(VERTEX)))) {
		discard;
	}
	float fin = 1.0 - smoothstep(0.02, 0.07, pixel);
	float moyen = 1.0 - smoothstep(0.08, 0.3, pixel);
	float feuille = mix(0.5, gs_bruit(p * vec2(17.0, 19.0)), fin);
	float touffe = mix(0.5, gs_bruit(p * 4.6 + 7.0), moyen);
	float masse = gs_bruit(p * vec2(0.5, 0.75) + 3.0);
	float creux = smoothstep(0.2, 0.62, feuille * 0.45 + touffe * 0.35 + masse * 0.3);
	float clair = mix(0.34, 1.0, creux) * mix(0.72, 1.2, masse);
	clair *= mix(0.42, 1.0, smoothstep(0.0, 0.5, UV.y)) * (0.88 + 0.2 * smoothstep(0.6, 1.1, UV.y));
	// d'un arbuste à l'autre, le vert change un peu
	vec3 verdure = c * mix(vec3(0.82, 0.9, 0.95), vec3(1.22, 1.08, 0.8), gs_bruit(vec2(UV.x * 0.16, 21.0)));
	ALBEDO = feuillage ? verdure * clair : c * mix(0.82, 1.12, gs_bruit(v_monde.xz * 2.3 + v_monde.y * 3.0));
	vec3 n = normalize(v_face + (feuillage ? vec3(touffe - 0.5, masse * 0.5, feuille - 0.5) * 1.1 : vec3(0.0)));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	BACKLIGHT = feuillage ? verdure * 0.14 : vec3(0.0);
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
