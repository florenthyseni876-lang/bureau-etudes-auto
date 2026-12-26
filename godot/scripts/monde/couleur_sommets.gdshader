// Matériau des pièces fusionnées par Outils3D.fusionner : la couleur de chaque pièce est dans les couleurs de sommets
// (sRGB), rugosité dans UV2.x, métal et émission dans UV2.y (métal + 2 × quarts d'émission). Un seul appel de rendu pour des
// dizaines de matériaux unis différents.
shader_type spatial;

uniform float nuit = 0.0;   // enseignes et fonds lumineux (émission faible) : trois fois plus vifs la nuit

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

varying flat vec2 v_matiere;     // métal, émission

void vertex() {
	float q = floor(UV2.y * 0.5 + 0.001);
	v_matiere = vec2(UV2.y - q * 2.0, q * 0.25);
}

void fragment() {
	float emission = v_matiere.y;
	vec3 c = lineaire(COLOR.rgb);
	ALBEDO = c;
	ROUGHNESS = UV2.x;
	METALLIC = v_matiere.x;
	EMISSION = c * emission * (emission < 0.9 ? 1.0 + 2.2 * nuit : 1.0);
}
