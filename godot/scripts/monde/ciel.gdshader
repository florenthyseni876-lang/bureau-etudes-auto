// Ciel de la ville : le ciel procédural du moteur (mêmes couleurs, mêmes courbes, même halo autour du soleil et de la lune) et des
// nuages légers, immobiles. Ils ne sont que du décor : le passage qui sert à éclairer la scène et aux reflets ne les voit pas.
shader_type sky;

uniform vec4 haut : source_color = vec4(0.385, 0.454, 0.55, 1.0);
uniform vec4 horizon : source_color = vec4(0.646, 0.656, 0.67, 1.0);
uniform vec4 sol : source_color = vec4(0.2, 0.169, 0.133, 1.0);
uniform float courbe_ciel = 5.0;
uniform float courbe_sol = 12.0;
uniform float halo_max = 0.9396926;       // cosinus de l'angle du halo
uniform float courbe_halo = 22.78;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec4 nuage_clair : source_color = vec4(1.0);
uniform vec4 nuage_ombre : source_color = vec4(0.7, 0.75, 0.82, 1.0);
uniform vec2 vers_soleil = vec2(0.0);     // sens (dans le plan des nuages) d'où vient la lumière

vec3 astre(vec3 ciel, vec3 dir, vec3 sens, vec3 lumiere, float taille) {
	float angle = dot(sens, dir);
	float bord = cos(taille);
	if (angle > bord) {
		return lumiere;
	}
	if (angle > halo_max) {
		return mix(ciel, lumiere, clamp(pow(1.0 - (bord - angle) / (bord - halo_max), courbe_halo), 0.0, 1.0));
	}
	return ciel;
}

// Épaisseur des nuages en un point du plan : de grandes nappes éparses, déchiquetées par un détail plus fin.
float epaisseur(vec2 p) {
	float nappe = texture(bruit, p * 0.13 + vec2(0.31, 0.62)).r;
	float detail = texture(bruit, p * vec2(0.55, 0.71)).r;
	return nappe * 0.72 + detail * 0.28;
}

void sky() {
	float y = clamp(EYEDIR.y, -1.0, 1.0);
	vec3 ciel = mix(haut.rgb, horizon.rgb, clamp(pow(1.0 - y, courbe_ciel), 0.0, 1.0));
	if (LIGHT0_ENABLED) {
		ciel = astre(ciel, EYEDIR, LIGHT0_DIRECTION, LIGHT0_COLOR * LIGHT0_ENERGY, LIGHT0_SIZE);
	}
	if (LIGHT1_ENABLED) {
		ciel = astre(ciel, EYEDIR, LIGHT1_DIRECTION, LIGHT1_COLOR * LIGHT1_ENERGY, LIGHT1_SIZE);
	}
	if (!AT_CUBEMAP_PASS && y > 0.03) {
		// plan courbé : sans cela, les nuages s'écrasent en traits à l'horizon
		vec2 p = EYEDIR.xz / (y + 0.16);
		float e = epaisseur(p);
		float dense = smoothstep(0.53, 0.74, e) * smoothstep(0.03, 0.2, y);
		if (dense > 0.0) {
			float dos = epaisseur(p + vers_soleil * 0.07);          // plus épais du côté du soleil : on en voit l'ombre
			float ombre = clamp((dos - e) * 5.0 + (e - 0.6) * 1.6 + 0.12, 0.0, 1.0);
			ciel = mix(ciel, mix(nuage_clair.rgb, nuage_ombre.rgb, ombre), dense * 0.82);
		}
	}
	vec3 bas = mix(sol.rgb, horizon.rgb, clamp(pow(1.0 + y, courbe_sol), 0.0, 1.0));
	COLOR = mix(bas, ciel, step(0.0, EYEDIR.y));
}
