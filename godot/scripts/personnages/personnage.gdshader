// Personnages (CorpsPersonnage) : tout le corps en une surface. UV = (matière, ombre peinte) ; COLOR = masques peints sur la peau
// (r lèvres, g joues et nez, b barbe, a cuir chevelu) ; UV2 = coordonnées du tissu. Les couleurs sont propres à chaque personne.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 couleurs[15];          // linéaires, voir CorpsPersonnage.Matiere
uniform float barbe = 0.0;          // 0 rasé de près … 1 barbe pleine
uniform float crane = 1.0;          // densité des cheveux peints sous la coiffure

varying flat int matiere;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { matiere = int(UV.x + 0.5); }

void fragment() {
	vec3 c = couleurs[matiere];
	float o = UV.y;
	float detail = 9.0 + VERTEX.z;       // > 0 à moins de 9 m : grain de peau, mèches, trame du tissu
	float rug = 0.86;
	float spec = 0.3;
	if (matiere == 0) {
		c = mix(c, c * vec3(1.12, 0.68, 0.62), COLOR.g * 0.55);
		c = mix(c, couleurs[11], COLOR.r * 0.8);
		float grain = detail > 0.0 ? 0.75 + 0.5 * bruit(UV2 * 900.0) : 1.0;
		c = mix(c, couleurs[1] * 0.6, clamp(COLOR.b * barbe * grain, 0.0, 0.86));
		c = mix(c, couleurs[1], clamp(COLOR.a * crane, 0.0, 0.95));
		c *= mix(vec3(0.62, 0.45, 0.4), vec3(1.0), o);      // les creux de la peau tirent vers le rouge
		rug = mix(0.52, 0.42, COLOR.r);
		spec = 0.4;
	} else {
		c *= o;
		if (matiere == 1) { rug = 0.5; spec = 0.35; c *= 0.82; if (detail > 0.0) c *= 0.8 + 0.4 * bruit(vec2(UV2.x * 260.0, UV2.y * 7.0)); }
		else if (matiere == 8) { rug = 0.12; spec = 0.6; }
		else if (matiere == 9 || matiere == 10) { rug = 0.08; spec = 0.7; }
		else if (matiere == 4 || matiere == 12) { rug = 0.45; spec = 0.45; }
		else if (matiere == 13) { rug = 0.3; METALLIC = 0.8; }
		else if (matiere == 6) { rug = 0.4; spec = 0.6; }
		else if (detail > 0.0) c *= 0.93 + 0.14 * bruit(UV2 * vec2(420.0, 420.0)) * (0.75 + 0.5 * bruit(UV2 * 24.0));
	}
	ALBEDO = c;
	ROUGHNESS = rug;
	SPECULAR = spec;
}
