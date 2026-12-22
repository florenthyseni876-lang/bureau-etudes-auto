// Meubles et cloisons des intérieurs : une seule matière, la couleur est dans les sommets et le genre dans leur alpha.
// 0 peint, 1 bois veiné, 2 métal, 3 tissu, 4 lumineux, 5 mur enduit. Repère : celui du logement.
shader_type spatial;

uniform float eclat = 1.6;        // force des parties lumineuses
varying vec3 pos;
varying vec3 nor;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	pos = VERTEX;
	nor = NORMAL;
}

void fragment() {
	int genre = int(floor(COLOR.a * 10.0 + 0.5));
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	vec3 n = abs(nor);
	vec2 uv = n.y > 0.5 ? pos.xz : (n.x > 0.5 ? pos.zy : pos.xy);
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
	if (genre == 1) {
		float veine = bruit(vec2(uv.x * 3.0, uv.y * 42.0)) * 0.6 + bruit(vec2(uv.x * 9.0, uv.y * 130.0)) * 0.4;
		c *= mix(0.72, 1.16, veine);
		ROUGHNESS = 0.42 + 0.2 * veine;
	} else if (genre == 2) {
		METALLIC = 0.45;   // sous la ville, tout métal refléterait un ciel bleu
		ROUGHNESS = 0.38;
	} else if (genre == 3) {
		float maille = 0.5 + 0.5 * sin(uv.x * 900.0) * sin(uv.y * 900.0);
		float loin = smoothstep(0.4, 1.6, max(fwidth(uv.x), fwidth(uv.y)) * 900.0);   // la trame s'efface avant de scintiller
		c *= mix(0.9 + 0.16 * maille, 1.0, loin) * (0.92 + 0.16 * bruit(uv * 14.0));
		ROUGHNESS = 0.95;
		SPECULAR = 0.15;
	} else if (genre == 4) {
		EMISSION = c * eclat;
	} else if (genre == 5) {
		c *= 0.97 + 0.05 * bruit(uv * 55.0);
		ROUGHNESS = 0.92;
		SPECULAR = 0.2;
	}
	ALBEDO = c;
}
