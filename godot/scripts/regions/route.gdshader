// Chaussées et trottoirs des régions (rubans fabriqués par RouteMaillage) : COLOR.rgb = teinte ; COLOR.a = matière :
// 1 enrobé d'une route (UV = abscisse, écart à l'axe) ; 0,75 enrobé sans voies (cours, carrefours : UV = position) ;
// 0,45 sentier usé dans l'herbe de la ville (UV = abscisse, écart à l'axe ; ruban de 2 m) ; 0,25 trottoir en dalles et sa bordure ; 0,05 catadioptre ; 0 matière unie (marquages, herbe du terre-plein, béton).
// Grain et nuances en projection monde : les morceaux voisins se raccordent sans couture.
shader_type spatial;

#include "res://scripts/monde/enrobe.gdshaderinc"

uniform bool usure = true;        // qualité Basse : sans

uniform float retro = 0.0;        // nuit, joueur au volant : marquages et catadioptres renvoient la lumière de ses phares

varying vec3 pos_monde;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

#include "res://scripts/monde/pelouse.gdshaderinc"

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = pos_monde.xz;
	vec2 fp = fwidth(p);
	float pas = max(fp.x, fp.y);
	float grain = bruit(p * 6.0) * 0.5 + bruit(p * 23.0) * 0.5;
	vec3 c = COLOR.rgb;
	float r = 0.85;
	float brillant = 0.45;
	if (COLOR.a > 0.5) {
		c *= (0.9 + 0.12 * grain) * (0.92 + 0.12 * bruit(p * 0.15));
		r = 0.92;
		if (usure) {
			bool route = COLOR.a > 0.9;
			if (route) {
				c *= roulement(UV.y);
			}
			c = user_enrobe(c, UV.x, UV.y, route ? 2.0 : floor(UV.y / 9.0) + 60.0, 0.0, pas, r);
		}
	} else if (COLOR.a > 0.35) {
		// terre tassée au milieu, herbe foulée, puis exactement la pelouse voisine au bord du ruban
		float bord = abs(UV.y) + 0.55 * (bruit(p * 1.3) - 0.5) + 0.25 * (bruit(p * 5.0) - 0.5);
		vec3 herbe = pelouse(p, grain);
		float reste = smoothstep(1.0, 0.8, abs(UV.y));
		c = mix(herbe, herbe * vec3(1.15, 0.95, 0.9), smoothstep(0.95, 0.45, bord) * reste);
		c = mix(c, COLOR.rgb * (0.8 + 0.35 * grain) * (0.85 + 0.3 * bruit(p * 0.7)), smoothstep(0.55, 0.2, bord) * reste * (0.55 + 0.4 * bruit(p * 0.4 + 9.0)));
		r = 0.95;
		brillant = 0.2;
	} else if (COLOR.a > 0.1) {
		// dalles d'un mètre sur 85 cm posées à joints décalés ; bordure (à 3,75 m de l'axe) en éléments d'un mètre
		float t = abs(UV.y);
		bool bordure = t < 3.76;
		float rang = bordure ? 0.0 : floor((t - 3.55) / 0.85);
		float l = UV.x + rang * 0.5;
		vec2 dans = vec2(fract(l), bordure ? 0.5 : fract((t - 3.55) / 0.85) * 0.85);
		float joint = max(trait(min(dans.x, 1.0 - dans.x), 0.009, pas), bordure ? 0.0 : trait(min(dans.y, 0.85 - dans.y), 0.009, pas));
		c *= 0.93 + 0.12 * mix(0.5, hasard(vec2(floor(l), rang + 7.0 * sign(UV.y))), smoothstep(0.5, 0.15, pas));
		c *= (0.9 + 0.12 * grain) * (0.86 + 0.24 * bruit(p * 0.31));
		c *= 1.0 - 0.45 * joint;
		r = 0.88;
	} else {
		c *= 0.92 + 0.08 * grain;
		r = 0.7;
	}
	if (retro > 0.0 && COLOR.a < 0.1) {
		// devant soi seulement, jusqu'à 200 m
		float loin = -VERTEX.z;
		float cone = smoothstep(0.75, 0.3, abs(VERTEX.x) / max(loin, 1.0)) * smoothstep(200.0, 110.0, loin) * smoothstep(5.0, 16.0, loin);
		float blanc = smoothstep(0.55, 0.75, min(COLOR.r, min(COLOR.g, COLOR.b)));
		EMISSION = retro * cone * (COLOR.a > 0.02 ? COLOR.rgb * 2.2 : c * blanc * 0.3);
	}
	ALBEDO = c;
	ROUGHNESS = r;
	SPECULAR = brillant;
}
