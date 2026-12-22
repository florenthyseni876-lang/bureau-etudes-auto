// Conteneur maritime (MultiMesh, une couleur par instance) : tôle nervurée, cornières, portes à barres de verrouillage,
// salissures. Tout est calculé : la géométrie est une simple boîte de 12,1 × 2,55 × 2,42 m, long axe selon x.
shader_type spatial;

varying vec3 lp;
varying vec3 ln;
varying float graine;

vec3 lineaire(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	graine = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.137, 0.713, 0.291)));
}

void fragment() {
	vec3 c = lineaire(COLOR.rgb);
	float bout = step(0.5, abs(ln.x));
	float dessus = step(0.5, abs(ln.y));
	float cadre = max(step(5.93, abs(lp.x)) * (1.0 - bout), max(step(1.17, abs(lp.y)) * (1.0 - dessus), step(1.1, abs(lp.z)) * max(bout, dessus)));
	// nervures (pas de 28 cm), estompées au loin pour ne pas scintiller
	float u = lp.x / 0.28;
	float net = 1.0 - smoothstep(0.25, 0.7, fwidth(u));
	float onde = sin(u * 6.2832) * (1.0 - bout) * (1.0 - cadre) * net;
	c *= 1.0 + 0.16 * onde;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz * cos(u * 6.2832) * 0.35 * (1.0 - bout) * (1.0 - cadre) * net);
	c *= mix(1.0, 0.78, cadre);
	// portes à une extrémité : joint central et quatre barres
	float porte = bout * step(0.0, ln.x);
	float barres = step(abs(abs(abs(lp.z) - 0.62) - 0.28), 0.03) + step(abs(lp.z), 0.02);
	c = mix(c, mix(c * 0.8, vec3(0.32, 0.33, 0.35), clamp(barres, 0.0, 1.0)), porte);
	// usure : teinte variable, coulures vers le bas
	c *= 0.82 + 0.3 * graine;
	c = mix(c, vec3(0.16, 0.1, 0.07), 0.22 * smoothstep(0.2, -1.25, lp.y) * (0.5 + 0.5 * sin(lp.x * 2.1 + graine * 40.0)) * (1.0 - dessus));
	ALBEDO = c;
	ROUGHNESS = 0.62;
	METALLIC = 0.15;
}
