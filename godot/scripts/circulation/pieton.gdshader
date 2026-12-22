// Passants (MultiMesh, un seul appel de dessin) : couleurs, options et animation de chaque piéton (MaillagePieton).
// Sommet : UV = (rôle de couleur, option), UV2 = (membre, part sous le genou ou le coude).
// Couleur d'instance (indices de palette) : r = peau + 8 × cheveux, g = haut + 16 × bas, b = chaussures + 8 × sac + 64 ×
// casquette, a = carrure. INSTANCE_CUSTOM : x phase de la foulée (rad), y amplitude, z pose (1 = discute),
// w = coiffure + 4 × sac porté + 16 × manches longues + 32 × jupe. Toutes ces valeurs restent < 2 048 : exactes même
// quand le rendu Compatibilité les range sur 16 bits.
shader_type spatial;
render_mode cull_disabled;

uniform vec3 palette[64];   // couleurs linéaires, à la suite : peaux, cheveux, casquettes, hauts, bas, chaussures, sacs
// première couleur de chaque liste (tailles des listes de Circulation : 7, 11, 5, 14, 9, 5, 5)
const int debut[6] = {0, 7, 18, 23, 37, 46};
const int debut_sacs = 51;

const vec3 HANCHE = vec3(0.088, 0.9, 0.0);
const float GENOU = 0.48;
const vec3 EPAULE = vec3(0.205, 1.405, 0.0);
const float COUDE = 1.13;

varying vec3 v_couleur;
varying float v_rugosite;

// rotation autour de l'axe x (angle > 0 : le bas du membre part vers l'arrière)
vec3 tourner(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z);
}

void vertex() {
	int role = int(UV.x + 0.5);
	int option = int(UV.y + 0.5);
	int membre = int(UV2.x + 0.5);
	int ic = int(COLOR.r + 0.5);
	int ih = int(COLOR.g + 0.5);
	int ib = int(COLOR.b + 0.5);
	int w = int(INSTANCE_CUSTOM.w + 0.5);
	int coiffure = w % 4;
	int sac = (w / 4) % 4;
	bool manches = (w / 16) % 2 == 1;
	bool jupe = (w / 32) % 2 == 1;

	vec3 peau = palette[debut[0] + ic % 8];
	vec3 bas = palette[debut[4] + ih / 16];
	vec3 haut = palette[debut[3] + ih % 16];
	v_rugosite = 0.88;
	if (role == 0) { v_couleur = peau; v_rugosite = 0.6; }
	else if (role == 1) { v_couleur = palette[debut[1] + ic / 8]; v_rugosite = 0.55; }
	else if (role == 2) v_couleur = palette[debut[2] + ib / 64];
	else if (role == 3) v_couleur = haut;
	else if (role == 4) v_couleur = jupe ? (membre > 0 ? peau : haut) : bas;
	else if (role == 5) { v_couleur = palette[debut[5] + ib % 8]; v_rugosite = 0.5; }
	else if (role == 6) { v_couleur = palette[debut_sacs + (ib / 8) % 8]; v_rugosite = 0.6; }
	else if (role == 7) v_couleur = manches ? haut : peau;
	else { v_couleur = vec3(0.012); v_rugosite = 0.15; }

	bool montre = option == 0 || (option == 1 && coiffure != 1) || (option == 2 && coiffure == 1)
		|| (option == 3 && coiffure == 2) || (option == 4 && sac == 1) || (option == 5 && sac == 2) || (option == 6 && jupe);

	float ph = INSTANCE_CUSTOM.x;
	float amp = INSTANCE_CUSTOM.y;
	bool discute = INSTANCE_CUSTOM.z > 0.5;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (membre > 0) {
		float cote = (membre == 1 || membre == 3) ? -1.0 : 1.0;
		float avance = -cote * sin(ph) * amp;        // jambe gauche et bras droit ensemble
		float vers_avant = -cote * cos(ph);          // > 0 : la jambe revient vers l'avant, genou plié
		float a1;
		float a2;
		vec3 pivot;
		float joint;
		if (membre <= 2) {
			pivot = vec3(cote * HANCHE.x, HANCHE.yz);
			joint = GENOU;
			a1 = -avance;
			a2 = amp * (0.18 + 1.35 * max(0.0, vers_avant));
		} else {
			pivot = vec3(cote * EPAULE.x, EPAULE.yz);
			joint = COUDE;
			a1 = avance * 0.75;
			a2 = -(0.14 + amp * (0.55 + 0.5 * max(0.0, -avance / max(amp, 0.01))));
			if (sac == 2 && membre == 4) { a1 *= 0.35; a2 = -0.05; }
			if (discute) {
				a1 = membre == 4 ? -0.45 + 0.16 * sin(ph * 2.0) : -0.12;
				a2 = membre == 4 ? -1.25 + 0.35 * sin(ph * 3.0) : -0.55;
			}
		}
		// bas du membre autour du genou ou du coude (pli adouci par UV2.y), puis tout le membre autour de sa racine
		vec3 g = vec3(pivot.x, joint, pivot.z);
		p = tourner(p - g, a2 * UV2.y) + g;
		n = tourner(n, a2 * UV2.y);
		p = tourner(p - pivot, a1) + pivot;
		n = tourner(n, a1);
	} else if (option == 6) {
		// la jupe suit un peu la foulée
		p.z += (0.98 - p.y) * 0.35 * amp * sin(ph) * sign(p.x) * smoothstep(0.0, 0.1, abs(p.x));
	} else if (p.y > 0.95) {
		// buste légèrement penché en marchant, épaules à l'opposé des hanches
		float lacet = 0.16 * amp * sin(ph) * smoothstep(0.95, 1.4, p.y) * (1.0 - smoothstep(1.46, 1.54, p.y));
		p = vec3(p.x * cos(lacet) + p.z * sin(lacet), p.y, p.z * cos(lacet) - p.x * sin(lacet));
	}
	p.x *= mix(COLOR.a, 1.0, smoothstep(1.46, 1.52, p.y));
	VERTEX = montre ? p : vec3(0.0, 1.0, 0.0);
	NORMAL = n;
}

void fragment() {
	ALBEDO = v_couleur;
	ROUGHNESS = v_rugosite;
	SPECULAR = 0.35;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
