// Matériau des pièces fusionnées par Outils3D.fusionner : la couleur de chaque pièce est dans les couleurs de sommets
// (sRGB), rugosité et métal dans UV2 ; l'intensité d'émission est commune au groupe. Un seul appel de rendu pour des
// dizaines de matériaux unis différents.
shader_type spatial;

uniform float emission = 0.0;

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void fragment() {
	vec3 c = lineaire(COLOR.rgb);
	ALBEDO = c;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	EMISSION = c * emission;
}
