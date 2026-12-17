// Façades des immeubles : couleur par bâtiment (couleur de sommet), fenêtres et vitrines dessinées en procédural.
// Tous les immeubles partagent ce matériau et un seul maillage : un seul appel de rendu pour la ville.
// COLOR.rgb = couleur de l'enduit, COLOR.a = hauteur du bâtiment / 100 (les fenêtres s'arrêtent sous le toit).
shader_type spatial;

uniform float nuit : hint_range(0.0, 1.0) = 0.0;   // 0 = plein jour, 1 = nuit noire (fenêtres allumées)

varying vec3 pos_monde;
varying vec3 normale_monde;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normale_monde = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 enduit = COLOR.rgb;
	// hauteur arrondie au décimètre : l'interpolation des sommets laisse de minuscules écarts que le hachage
	// amplifierait en « neige » de pixels (fenêtres qui scintillent)
	float hauteur = floor(COLOR.a * 1000.0 + 0.5) / 10.0;
	float h = pos_monde.y;
	bool cote = abs(normale_monde.y) < 0.5;
	// coordonnée horizontale le long de la façade
	float s = abs(normale_monde.x) > 0.5 ? pos_monde.z : pos_monde.x;
	vec3 albedo = enduit;
	float rugosite = 0.92;
	float metal = 0.0;
	vec3 emission = vec3(0.0);
	if (!cote) {
		// toit : gravier sombre
		albedo = vec3(0.22, 0.22, 0.24) + 0.04 * hash(floor(pos_monde.xz * 3.0));
	} else if (h > hauteur - 0.7) {
		// acrotère
		albedo = enduit * 0.82;
	} else if (h < 3.4) {
		// rez-de-chaussée : soubassement, vitrines et portes
		float m = fract(s / 6.0);
		bool vitrine = h > 0.45 && h < 2.75 && m > 0.08 && m < 0.66;
		float id = hash(floor(vec2(s / 6.0, hauteur)));
		if (h < 0.45) {
			albedo = enduit * 0.55;
		} else if (vitrine) {
			albedo = vec3(0.05, 0.07, 0.09);
			rugosite = 0.08;
			metal = 0.6;
			emission = vec3(1.0, 0.82, 0.55) * 0.55 * nuit * step(0.35, id);
		} else if (h > 2.75 && h < 3.25 && m > 0.05 && m < 0.69) {
			// bandeau d'enseigne (couleur unie, sans texte)
			albedo = mix(vec3(0.55, 0.16, 0.12), vec3(0.12, 0.3, 0.45), step(0.5, id));
		} else {
			albedo = enduit * 0.9;
		}
	} else {
		// étages : fenêtres régulières, appuis, volets
		vec2 cellule = vec2(s / 2.7, (h - 3.4) / 3.0);
		vec2 f = fract(cellule);
		bool fenetre = f.x > 0.28 && f.x < 0.72 && f.y > 0.22 && f.y < 0.82;
		bool appui = f.x > 0.25 && f.x < 0.75 && f.y > 0.17 && f.y < 0.22;
		bool volet = (f.x > 0.17 && f.x < 0.27 || f.x > 0.73 && f.x < 0.83) && f.y > 0.22 && f.y < 0.82;
		float id = hash(floor(cellule) + vec2(hauteur * 7.0, 0.0));
		if (fenetre) {
			albedo = vec3(0.06, 0.08, 0.11);
			rugosite = 0.05;
			metal = 0.7;
			emission = vec3(1.0, 0.78, 0.5) * 0.7 * nuit * step(0.55, id);
		} else if (appui) {
			albedo = vec3(0.85, 0.84, 0.8);
		} else if (volet && hash(vec2(hauteur, floor(s / 2.7))) > 0.5) {
			albedo = mix(vec3(0.35, 0.45, 0.32), vec3(0.42, 0.5, 0.6), step(0.5, hash(vec2(hauteur, 3.0))));
		}
	}
	ALBEDO = albedo;
	ROUGHNESS = rugosite;
	METALLIC = metal;
	EMISSION = emission;
}
