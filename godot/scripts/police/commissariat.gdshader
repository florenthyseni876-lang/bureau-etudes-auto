// Commissariat : couleurs des sommets ; la nuit, les bureaux de garde restent allumés (vitres marquées par un alpha de 0,5) et
// l'entrée éclaire la façade et le parking. Aucune vraie lumière.
shader_type spatial;

uniform float nuit : hint_range(0.0, 1.0) = 0.0;
uniform vec3 entree;               // sous l'auvent, dans le monde

varying vec3 pos_monde;
varying float vitre;

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vitre = COLOR.a < 0.75 ? 1.0 : 0.0;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = vitre > 0.5 ? 0.25 : 0.85;
	if (nuit > 0.01) {
		vec3 v = entree - pos_monde;
		vec3 lueur = vec3(1.0, 0.86, 0.66) * (0.9 * exp(-dot(v, v) * 0.035) + 0.05 * exp(-max(pos_monde.y, 0.0) * 0.25));
		EMISSION = ALBEDO * lueur * nuit;
		if (vitre > 0.5) {
			// plafonnier au fond de la pièce : plus clair en haut
			float h = fract((pos_monde.y - 1.0) / 3.4);
			EMISSION = vec3(1.0, 0.88, 0.68) * mix(0.28, 0.75, h * 1.6) * nuit;
		}
	}
}
