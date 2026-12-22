// Eau du port : deux houles croisées et un clapotis dans la normale, reflet du ciel selon l'angle de vue.
shader_type spatial;

varying vec2 pm;

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

vec2 vague(vec2 p, vec2 d, float f, float v, float a) {
	return d * cos(dot(p, d) * f + TIME * v) * a;
}

void fragment() {
	float loin = 1.0 - smoothstep(60.0, 260.0, length(VERTEX));
	vec2 g = vague(pm, vec2(0.8, 0.6), 0.55, 1.1, 0.05) + vague(pm, vec2(-0.35, 0.94), 0.9, 1.5, 0.045);
	g += (vague(pm, vec2(0.95, -0.3), 2.7, 2.6, 0.05) + vague(pm, vec2(0.2, 0.98), 4.1, 3.3, 0.04)) * loin;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(g.x, 0.0, g.y, 0.0)).xyz);
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(vec3(0.018, 0.075, 0.105), vec3(0.09, 0.2, 0.27), rasant);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
