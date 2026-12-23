// Immeubles de la piste d'essai : cubes mis à l'échelle, étages et fenêtres dessinés en mètres.
shader_type spatial;

uniform float nuit = 0.0;

varying vec3 q;
varying vec3 n;
varying float graine;

float hash(vec2 v) { return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec3 e = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	q = (VERTEX + 0.5) * e;
	n = NORMAL;
	graine = e.x + e.y;
}

void fragment() {
	vec3 c = COLOR.rgb;
	ROUGHNESS = 0.85;
	if (abs(n.y) < 0.5) {
		float s = abs(n.x) > 0.5 ? q.z : q.x;
		vec2 v = vec2(s / 2.6, q.y / 3.1);
		vec2 f = fract(v);
		vec2 d = fwidth(v);
		vec2 i = floor(v);
		float vitre = smoothstep(0.26 - d.x, 0.26 + d.x, f.x) * (1.0 - smoothstep(0.74 - d.x, 0.74 + d.x, f.x)) * smoothstep(0.3 - d.y, 0.3 + d.y, f.y) * (1.0 - smoothstep(0.82 - d.y, 0.82 + d.y, f.y));
		vitre = mix(vitre, 0.25, smoothstep(0.4, 1.0, max(d.x, d.y)));
		c = mix(c, vec3(0.06, 0.08, 0.11), vitre);
		ROUGHNESS = mix(0.85, 0.12, vitre);
		EMISSION = vec3(1.0, 0.72, 0.38) * vitre * nuit * step(0.62, hash(i + graine)) * 1.4;
		c *= mix(1.0, 0.86, smoothstep(0.94, 0.97, f.y));
	}
	ALBEDO = c;
}
